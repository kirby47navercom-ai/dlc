extends RefCounted
## Only the primary and .bak are committed. A leftover .tmp is never a checkpoint.
const VERSION := 2
enum Status { EMPTY, READY, BACKUP, DAMAGED, BLOCKED }
const SUFFIXES := [".tmp", ".bak.tmp", ".bak", ""]

var restored_from_backup := false
var save_blocked := false
var invalid_path := ""


static func clear(path: String, include_city := false) -> bool:
    # Check both slots before removing anything. Invalid archives are not candidates.
    var targets := PackedStringArray()
    var slots := [path, path + ".city"] if include_city else [path]
    for suffix in SUFFIXES:
        for base: String in slots:
            var file := base + str(suffix)
            if DirAccess.dir_exists_absolute(file):
                return false
            if FileAccess.file_exists(file):
                targets.append(file)
    for file in targets:
        if DirAccess.remove_absolute(file) != OK:
            return false
    return true


# Browsing a menu must never promote, rename or delete a file. Check both
# generations so even a newer backup is protected from explicit replacement.
static func inspect(path: String, decode: Callable) -> Dictionary:
    var reader := new()
    var primary := reader._read(path, decode, true)
    var backup := reader._read(path + ".bak", decode, true)
    var present := FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")
    var result := {"status":Status.DAMAGED if present else Status.EMPTY, "state":{}, "time":0}
    if reader.save_blocked or DirAccess.dir_exists_absolute(path) or DirAccess.dir_exists_absolute(path + ".bak"):
        result.status = Status.BLOCKED
    elif not primary.is_empty():
        result.status = Status.READY
        result.state = primary.state
        result.time = FileAccess.get_modified_time(path)
    elif not backup.is_empty():
        result.status = Status.BACKUP
        result.state = backup.state
        result.time = FileAccess.get_modified_time(path + ".bak")
    return result


func restore(path: String, decode: Callable) -> Dictionary:
    restored_from_backup = false
    save_blocked = false
    invalid_path = ""
    var primary := _read(path, decode)
    if not primary.is_empty():
        return primary.state
    if save_blocked:
        return {}
    var backup := _read(path + ".bak", decode)
    if backup.is_empty():
        return {}
    # Leave the good backup intact even if restoring the primary fails.
    restored_from_backup = true
    save_blocked = not _replace(path, backup.bytes)
    return backup.state


func save(path: String, data: Dictionary, decode: Callable) -> bool:
    if save_blocked or decode.call(data).is_empty():
        return false
    var bytes := JSON.stringify(data, "", true, true).to_utf8_buffer()
    var previous := _read(path, decode)
    if save_blocked:
        return false
    var backup := _read(path + ".bak", decode)
    if save_blocked:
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
    if backup.is_empty() or backup.bytes != previous.bytes:
        if not _replace(path + ".bak", previous.bytes):
            DirAccess.remove_absolute(path + ".tmp")
            return false
    return _commit(path)


func _read(path: String, decode: Callable, preview := false) -> Dictionary:
    if not FileAccess.file_exists(path):
        return {}
    var file := FileAccess.open(path, FileAccess.READ)
    if not file:
        save_blocked = true
        return {}
    var length := file.get_length()
    var bytes := file.get_buffer(length)
    file.close()
    if bytes.size() != length:
        save_blocked = true
        return {}
    var json := JSON.new()
    if json.parse(bytes.get_string_from_utf8()) == OK and json.data is Dictionary:
        var version = json.data.get("version")
        if typeof(version) in [TYPE_FLOAT, TYPE_INT] and version > VERSION:
            # A newer release owns this file. Refuse to start writing over it.
            save_blocked = true
            return {}
        var state: Dictionary = decode.call(json.data)
        if not state.is_empty():
            return {"bytes":bytes, "state":state}
    if preview:
        return {}
    var archive := path + ".invalid-%d-%d" % [int(Time.get_unix_time_from_system()), Time.get_ticks_usec()]
    if FileAccess.file_exists(archive) or DirAccess.rename_absolute(path, archive) != OK:
        save_blocked = true
    elif invalid_path.is_empty():
        invalid_path = archive
    return {}


static func _stage(path: String, bytes: PackedByteArray) -> bool:
    var temp := path + ".tmp"
    if DirAccess.dir_exists_absolute(path) or DirAccess.dir_exists_absolute(temp):
        return false
    var file := FileAccess.open(temp, FileAccess.WRITE)
    if not file:
        return false
    var written := file.store_buffer(bytes)
    file.flush()
    written = written and file.get_error() == OK
    file.close()
    if written and FileAccess.get_file_as_bytes(temp) == bytes:
        return true
    DirAccess.remove_absolute(temp)
    return false


static func _commit(path: String) -> bool:
    if DirAccess.rename_absolute(path + ".tmp", path) == OK:
        return true
    DirAccess.remove_absolute(path + ".tmp")
    return false


static func _replace(path: String, bytes: PackedByteArray) -> bool:
    return _stage(path, bytes) and _commit(path)
