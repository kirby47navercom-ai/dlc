extends RefCounted
## Only the primary and .bak are committed. A leftover .tmp is never a checkpoint.
const VERSION := 2
const JOURNAL_FORMAT := "dlc.journal"
# Even a restored town normally takes a few KiB. Do not allocate an arbitrary
# file in the menu, or let a bad length replace a possibly newer generation.
const MAX_FILE_BYTES := 4 * 1024 * 1024
enum Status { EMPTY, READY, BACKUP, DAMAGED, BLOCKED }
const SUFFIXES := [".tmp", ".bak.tmp", ".bak", ""]

# Reuse the user directory handle, never the result of a file check. Calling
# dir_exists_absolute for every missing generation reopens this same folder.
static var _user_dir: DirAccess

var restored_from_backup := false
var save_blocked := false
var invalid_path := ""


## A menu may retain one decoded card and the bytes of its version-checked
## backup. Never skip either file read. A backup alone needs a full decode.
class Preview:
    const MAX_BYTES := 128 * 1024
    var checked := {}
    var version_checked := PackedByteArray()
    var revision := {}


## Remember the validated primary and its predecessor per slot. The next
## write can compare disk contents, but has no cached state it could load.
class Rotation:
    var _previous := {}
    var primary_checked := {}

    func remember_generation(bytes: PackedByteArray) -> void:
        # Only after a fresh disk read and full validation. The next
        # write must reread both files and match the bytes before reuse.
        primary_checked = {"bytes":bytes} if bytes.size() <= Preview.MAX_BYTES else {}

    func for_backup(primary: Dictionary) -> Dictionary:
        var older := _previous
        _previous = {}
        if not primary.is_empty() and primary.bytes.size() <= Preview.MAX_BYTES:
            _previous = {"bytes": primary.bytes}
        return primary if older.is_empty() else older


## The manual destination only lives for the current save command.
## The autosave must succeed before we touch this second file.
class ManualSave:
    var path: String
    var rotation: Rotation
    var written := false
    var changed := false
    var verify: Callable
    var read_back: Callable
    var cards := {}

    func matches(include_auto: bool) -> bool:
        changed = verify.is_valid() and not verify.call(include_auto)
        return not changed

    func _init(destination: String, history: Rotation) -> void:
        path = destination
        rotation = history


## One immutable save per owner. The worker never touches the scene, the
## player's live dictionaries, or a UI signal. Join before using the slot again.
class Pending:
    var snapshot: Dictionary
    var _id := -1
    var manual: ManualSave
    var committed := false

    func start(slot: RefCounted, path: String, data: Dictionary, validate: Callable,
            rotation: Rotation = null, copy: ManualSave = null, protect_damaged := false) -> void:
        snapshot = data.duplicate(true)
        manual = copy
        _id = WorkerThreadPool.add_task(_write.bind(slot, path, validate, rotation, protect_damaged),
                false, "Save checkpoint")

    func _write(slot: RefCounted, path: String, validate: Callable, rotation: Rotation, protect_damaged: bool) -> void:
        committed = slot.save(path, snapshot, validate, protect_damaged, rotation, manual)
        if committed and manual and manual.written and manual.read_back.is_valid():
            manual.cards = manual.read_back.call()

    func ready() -> bool:
        return _id < 0 or WorkerThreadPool.is_task_completed(_id)

    func finish() -> bool:
        if _id >= 0:
            WorkerThreadPool.wait_for_task_completion(_id)
            _id = -1
        return committed


## Antivirus, search indexing and sync tools open a file right after it is
## written. Wait briefly, like the engine's own safe save, before giving up.
static func _persist(step: Callable) -> bool:
    var main := OS.get_thread_caller_id() == OS.get_main_thread_id()
    var limit := Time.get_ticks_msec() + (300 if main else 1000)
    while not step.call():
        if Time.get_ticks_msec() >= limit:
            return false
        OS.delay_msec(5)
    return true


static func _opened(path: String, mode: FileAccess.ModeFlags) -> FileAccess:
    var held: Array[FileAccess] = [null]
    _persist(func() -> bool:
        held[0] = FileAccess.open(path, mode)
        return held[0] != null or FileAccess.get_open_error() == ERR_FILE_NOT_FOUND)
    return held[0]


static func _directory(path: String) -> bool:
    # The cached directory handle belongs to the main thread.
    if path.begins_with("user://") and OS.get_thread_caller_id() == OS.get_main_thread_id():
        if not _user_dir:
            _user_dir = DirAccess.open("user://")
        if _user_dir:
            return _user_dir.dir_exists(path)
    return DirAccess.dir_exists_absolute(path)


static func clear(path: String, include_city := false) -> bool:
    # Check both slots before removing anything. Invalid archives are not candidates.
    var targets := PackedStringArray()
    var slots := [path, path + ".city"] if include_city else [path]
    for suffix in SUFFIXES:
        for base: String in slots:
            var file := base + str(suffix)
            if _directory(file):
                return false
            if FileAccess.file_exists(file):
                if OS.has_feature("windows") and FileAccess.get_read_only_attribute(file):
                    return false
                targets.append(file)
    # Windows may allow a read while denying a rename. Keep both generations
    # recoverable until every file can leave the active slot together.
    var suffix := ".deleting-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
    var moved := PackedStringArray()
    for file in targets:
        var staging := file + suffix
        if FileAccess.file_exists(staging) or _directory(staging) or \
                DirAccess.rename_absolute(file, staging) != OK:
            for original in moved:
                if not FileAccess.file_exists(original) and not _directory(original):
                    DirAccess.rename_absolute(original + suffix, original)
            return false
        moved.append(file)
    var clean := true
    for original in moved:
        if DirAccess.remove_absolute(original + suffix) != OK:
            clean = false
    return clean


# Browsing a menu must never promote, rename or delete a file. Check both
# generations so even a newer backup is protected from explicit replacement.
static func inspect(path: String, decode: Callable, preview: Preview = null, rotation: Rotation = null) -> Dictionary:
    var entry := _committed(path, decode, preview)
    if rotation and entry.status == Status.READY:
        rotation.remember_generation(entry.bytes)
    entry.erase("bytes")
    return entry


## Only a fresh, fully decoded generation can be promoted to the autosave.
## Re-encoding numbers can change the bytes of an otherwise identical file,
## displacing the previous backup even when this slot is already current.
static func resume_to(path: String, automatic: String, decode: Callable, rotation: Rotation,
        ready := Callable()) -> Dictionary:
    var entry := _committed(path, decode, null)
    if entry.state.is_empty():
        return entry
    # Check the exact generation about to be promoted, including backups.
    if ready.is_valid() and not ready.call(entry.state):
        return {"status":Status.BLOCKED, "state":{}}
    if path != automatic or entry.status == Status.BACKUP:
        if not new()._write_checked(automatic, entry.bytes, decode, false, rotation):
            return {"status":Status.BLOCKED, "state":{}}
    if rotation:
        rotation.remember_generation(entry.bytes)
    entry.erase("bytes")
    return entry


static func _committed(path: String, decode: Callable, preview: Preview) -> Dictionary:
    var reader := new()
    var previous: Dictionary = preview.checked if preview else {}
    if preview:
        # A visible page keeps the exact generations it read. Do not clear
        # a dictionary an older page may still be comparing.
        preview.revision = {}
    var primary := reader._read(path, decode, previous, false, preview)
    # A healthy primary supplies the preview. Still read the backup and
    # check its outer and nested versions before allowing any action.
    var ready := not primary.is_empty()
    var backup := reader._read(path + ".bak", decode, primary if ready else previous, ready, preview)
    var result := {"status":Status.EMPTY, "state":{}, "time":0}
    if reader.save_blocked:
        result.status = Status.BLOCKED
    elif not primary.is_empty():
        result.status = Status.READY
        result.state = primary.state
        result.bytes = primary.bytes
        result.time = FileAccess.get_modified_time(path)
    elif not backup.is_empty():
        result.status = Status.BACKUP
        result.state = backup.state
        result.bytes = backup.bytes
        result.time = FileAccess.get_modified_time(path + ".bak")
    elif FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
        result.status = Status.DAMAGED
    if preview:
        result.revision = preview.revision
        var live: Dictionary = primary if ready else backup
        if result.state.is_empty() or live.bytes.size() > Preview.MAX_BYTES:
            preview.checked = {}
            preview.version_checked = PackedByteArray()
        else:
            # Keep display code from mutating the validated snapshot.
            preview.checked = live
            result.state = result.state.duplicate(true)
    return result


func restore(path: String, decode: Callable) -> Dictionary:
    restored_from_backup = false
    save_blocked = false
    invalid_path = ""
    var primary := _read(path, decode)
    var backup := _read(path + ".bak", decode, primary)
    if save_blocked:
        return {}
    if not primary.is_empty():
        return primary.state
    if not _archive_invalid(path):
        return {}
    if backup.is_empty():
        _archive_invalid(path + ".bak")
        return {}
    # Leave the good backup intact even if restoring the primary fails.
    restored_from_backup = true
    save_blocked = not _replace(path, backup.bytes)
    return backup.state


func save(path: String, data: Dictionary, decode: Callable, protect_damaged := false,
        rotation: Rotation = null, manual: ManualSave = null) -> bool:
    if manual:
        manual.written = false
    if decode.call(data).is_empty():
        return false
    var bytes := JSON.stringify(data, "", true, true).to_utf8_buffer()
    if bytes.size() > MAX_FILE_BYTES:
        return false
    # The player may have confirmed in a different frame. Verify both
    # generations just before writing, then the destination again after
    # rotating the autosave, even if that rotation took a long time.
    if manual and not manual.matches(true):
        return false
    if not _write_checked(path, bytes, decode, protect_damaged, rotation):
        return false
    if manual and manual.matches(false):
        # The exact validated bytes are common. Backups and version
        # checks belong to each destination independently.
        manual.written = new()._write_checked(manual.path, bytes, decode, false, manual.rotation)
    return true


func _write_checked(path: String, bytes: PackedByteArray, decode: Callable, protect_damaged: bool,
        rotation: Rotation) -> bool:
    # Retry transient I/O errors, but never move either generation until both
    # have been checked for a newer format, an unreadable file or a directory.
    save_blocked = false
    var previous := _read(path, decode, rotation.primary_checked if rotation else {})
    var known := rotation.for_backup(previous) if rotation else previous
    var backup := _read(path + ".bak", decode, known)
    if save_blocked:
        return false
    # Quick saving has no overwrite prompt. Refuse before archiving anything
    # when neither generation can be read as an existing save.
    if protect_damaged and previous.is_empty() and backup.is_empty() and \
            (FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")):
        return false
    if previous.is_empty() and not _archive_invalid(path):
        return false
    if backup.is_empty() and not _archive_invalid(path + ".bak"):
        return false
    if previous.is_empty():
        return _replace(path, bytes)
    if previous.bytes == bytes:
        # Repeated autosaves repair a missing backup without rotating a good one.
        return not backup.is_empty() or _replace(path + ".bak", bytes)
    if not _stage(path, bytes):
        return false
    # Windows can remove the destination before moving the source. Keep the
    # primary in place until its verified predecessor copy has landed.
    var rotate: bool = backup.is_empty() or backup.bytes != previous.bytes
    if rotate:
        if not _replace(path + ".bak", previous.bytes):
            DirAccess.remove_absolute(path + ".tmp")
            return false
    if _commit(path):
        return true
    # The final rename can fail even after rotation. Undo that rotation only
    # if both copies still hold our predecessor. A missing primary needs the
    # new backup, and an external replacement must never be overwritten.
    if rotate and not backup.is_empty() and FileAccess.get_file_as_bytes(path) == previous.bytes and \
            FileAccess.get_file_as_bytes(path + ".bak") == previous.bytes:
        _replace(path + ".bak", backup.bytes)
    return false


static func supported(data: Dictionary, legacy := false) -> bool:
    # JSON numbers arrive as floats. Comparing a broken array or string to
    # an integer raises a script error before the reader can try the backup.
    var version = data.get("version")
    return typeof(version) in [TYPE_INT, TYPE_FLOAT] and (version == VERSION or (legacy and version == 1))


static func is_journal(data: Dictionary) -> bool:
    return data.get("format") is String and data.format == JOURNAL_FORMAT


static func _newer(data: Dictionary) -> bool:
    var version = data.get("version")
    if typeof(version) in [TYPE_FLOAT, TYPE_INT] and version > VERSION:
        return true
    if is_journal(data) or (data.has("first") and data.has("city")):
        for key in ["first", "city"]:
            if data.get(key) is Dictionary:
                version = data[key].get("version")
                if typeof(version) in [TYPE_FLOAT, TYPE_INT] and version > VERSION:
                    return true
    return false


static func _bounded_read(file: FileAccess) -> Variant:
    var length := file.get_length()
    if length < 0 or length > MAX_FILE_BYTES:
        file.close()
        return null
    var bytes := file.get_buffer(length)
    file.close()
    return bytes if bytes.size() == length else null


static func _digest(bytes: PackedByteArray) -> String:
    var digest := HashingContext.new()
    digest.start(HashingContext.HASH_SHA256)
    if not bytes.is_empty():
        digest.update(bytes)
    return digest.finish().hex_encode()


## A record can grow or become unreadable after the confirmation opens.
## Never scan an oversized replacement just to detect that it changed.
static func file_revision(path: String) -> String:
    var file := FileAccess.open(path, FileAccess.READ)
    if not file:
        return ""
    var bytes: Variant = _bounded_read(file)
    return _digest(bytes) if bytes != null else ""


func _read(path: String, decode: Callable, checked: Dictionary = {}, version_only := false, preview: Preview = null) -> Dictionary:
    # Open once on the common path. Only a failed open needs extra probes
    # to distinguish an empty slot from a directory or a locked file.
    var file := FileAccess.open(path, FileAccess.READ)
    if not file and FileAccess.file_exists(path):
        file = _opened(path, FileAccess.READ)
    if not file:
        if FileAccess.get_open_error() != ERR_FILE_NOT_FOUND or _directory(path) or FileAccess.file_exists(path):
            save_blocked = true
        return {}
    var contents: Variant = _bounded_read(file)
    if contents == null:
        save_blocked = true
        return {}
    var bytes: PackedByteArray = contents
    if preview:
        # Hash the bytes already read. A backup can change independently
        # while the primary still displays exactly the same date and place.
        preview.revision[path] = _digest(bytes)
    # Only identical file contents can reuse a validated generation.
    if not checked.is_empty() and checked.bytes == bytes:
        return checked
    # A successful rotation often leaves the previous primary in .bak.
    # It was already fully checked, just like the previous preview's backup
    # was checked for newer versions. Neither can supply a load here.
    if version_only and preview and (preview.version_checked == bytes or \
            (not preview.checked.is_empty() and preview.checked.bytes == bytes)):
        preview.version_checked = bytes
        return {}
    var text := bytes.get_string_from_utf8()
    var json := JSON.new()
    if json.parse(text) == OK and json.data is Dictionary:
        if _newer(json.data):
            # A newer release owns this file. Refuse to start writing over it.
            save_blocked = true
            return {}
        # A NUL can hide a corrupt suffix. Godot can also substitute U+FFFD
        # for invalid input. Preserve valid Unicode text, including a UTF-8 BOM.
        if bytes.has(0):
            return {}
        if text.contains("\uFFFD") and text.to_utf8_buffer() != bytes:
            if bytes.slice(0,3) != PackedByteArray([0xef,0xbb,0xbf]) or bytes.slice(3) != text.to_utf8_buffer():
                return {}
        if version_only:
            if preview and bytes.size() <= Preview.MAX_BYTES:
                preview.version_checked = bytes
            return {}
        var state: Dictionary = decode.call(json.data)
        if not state.is_empty():
            return {"bytes":bytes, "state":state}
    return {}


func _archive_invalid(path: String) -> bool:
    if not FileAccess.file_exists(path):
        return true
    var archive := path + ".invalid-%d-%d" % [int(Time.get_unix_time_from_system()), Time.get_ticks_usec()]
    if FileAccess.file_exists(archive) or not _persist(func(): return DirAccess.rename_absolute(path, archive) == OK):
        save_blocked = true
    elif invalid_path.is_empty():
        invalid_path = archive
    return not save_blocked


static func _stage(path: String, bytes: PackedByteArray) -> bool:
    var temp := path + ".tmp"
    if _directory(path) or _directory(temp):
        return false
    var file := _opened(temp, FileAccess.WRITE)
    if not file:
        return false
    var written := file.store_buffer(bytes)
    file.flush()
    written = written and file.get_error() == OK
    file.close()
    if written and _persist(func(): return FileAccess.get_file_as_bytes(temp) == bytes):
        return true
    DirAccess.remove_absolute(temp)
    return false


static func _commit(path: String) -> bool:
    var temp := path + ".tmp"
    if _persist(func(): return DirAccess.rename_absolute(temp, path) == OK):
        return true
    # On Windows the engine deletes the target before moving the source. If only
    # the source is still held, the name is free and a plain copy cannot destroy anything.
    var landed := false
    if not FileAccess.file_exists(path) and DirAccess.copy_absolute(temp, path) == OK:
        landed = FileAccess.get_file_as_bytes(path) == FileAccess.get_file_as_bytes(temp)
        if not landed:
            DirAccess.remove_absolute(path)
    DirAccess.remove_absolute(temp)
    return landed


static func _replace(path: String, bytes: PackedByteArray) -> bool:
    return _stage(path, bytes) and _commit(path)
