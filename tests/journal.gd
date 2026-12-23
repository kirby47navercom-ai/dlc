extends SceneTree

const Journal := preload("res://case/journal.gd")
const Slot := preload("res://case/save_slot.gd")
const Status := Slot.Status
var folder := "user://journal_test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var journal := Journal.new(folder)
var checks := 0
var failures := 0


func check(value: bool, message: String) -> void:
    checks += 1
    if not value:
        printerr("FAIL ", message)
        failures += 1


func put(path: String, contents: String) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    check(file != null and file.store_string(contents), "create fixture")
    file.close()


func _initialize() -> void:
    _test.call_deferred()


func _test() -> void:
    if DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return
    _legacy_pair()
    _arrivals()
    _previews()
    _save_page()
    _running_quick()
    _broken_fields()
    _damaged_header()
    _replace()
    _gate_retry()
    _protected_pair()
    _quick_guard()
    _rotating()
    _manual_pair()
    _queued_pair()
    _transfers()
    _damage()
    for name in DirAccess.get_files_at(folder):
        check(DirAccess.remove_absolute(folder.path_join(name)) == OK, "remove " + name)
    check(DirAccess.remove_absolute(folder) == OK, "remove private folder")
    print("Journal · %d checks, %d failures" % [checks, failures])
    quit(int(failures != 0))


func _legacy_pair() -> void:
    var path := folder.path_join(Journal.LEGACY)
    var before := '{"version":1,"stage":6,"evidence":31,"solved":7,"x":4400}'
    var district := '{"version":1,"level":1,"zone":1,"flags":{"0:delivery":true}}'
    for i in range(Journal.COUNT + 1):
        check(journal.inspect(i).status == Status.EMPTY, "empty %d" % i)
    put(path + ".city.bak", '{"version":999}')
    check(not journal.begin() and not FileAccess.file_exists(journal.path(Journal.AUTO)),
            "never start over a protected legacy pair when the journal is absent")
    check(DirAccess.remove_absolute(path + ".city.bak") == OK, "release legacy backup")
    put(path, before)
    put(path + ".city", "{broken")
    put(path + ".city.bak", district)
    var entry := journal.inspect(0)
    check(entry.status == Status.BACKUP and entry.legacy, "legacy backup")
    check(journal.summary(entry).zone == 1 and journal.summary(entry).chapter == 2, "legacy district")
    check(FileAccess.get_file_as_string(path + ".city") == "{broken", "read-only preview")
    check(journal.resume(0) and journal.recovered, "import both parts")
    check(FileAccess.get_file_as_string(path) == before and FileAccess.get_file_as_string(path + ".city.bak") == district, "keep sources")
    var city := Journal.City.new()
    city.journal = journal
    check(city.restore() and city.has("0:delivery") and not city.mark("0:delivery"), "one award")
    journal.seconds = 83.75
    check(city.mark("1:a") and not journal.current.city.flags.has("1:a"), "resumed flags are independent")
    check(journal.quick_save(city.snapshot(), true) and journal.inspect(Journal.QUICK).state.city.flags.has("1:a")
            and not journal.current.city.flags.has("1:a"), "quick snapshot contains live city flags only in its slot")
    put(journal.path(Journal.QUICK) + ".bak", '{"version":767}')
    check(not journal.quick_save(city.snapshot(), true) and not journal.erase(Journal.QUICK)
            and not journal.resume(Journal.QUICK), "newer quick backup protected from all operations")
    var temp := journal.path(0) + ".tmp"
    check(DirAccess.make_dir_absolute(temp) == OK, "block resumed autosave")
    check(not city.save_game() and journal.store(1) and not journal.inspect(1).state.city.flags.has("1:a"),
            "failed first save after loading cannot leak new flags to a manual copy")
    check(DirAccess.remove_absolute(temp) == OK, "allow resumed autosave")
    check(city.save_game() and journal.store(1), "save upgraded district")
    check(city.mark("1:b") and not journal.current.city.flags.has("1:b"), "checkpoint is immutable")
    check(city.save_game() and journal.store(2), "independent second record")
    check(journal.summary(journal.inspect(2)).seconds == 83, "elapsed time")
    city.free()


## A trip may be followed immediately by a menu, a new save, a load or exit.
## Do not wait a fixed number of frames. Each operation must order itself.
func _arrivals() -> void:
    var dir := folder.path_join("arrival")
    check(DirAccess.make_dir_absolute(dir) == OK, "arrival directory")
    var other := Journal.new(dir)
    var auto := other.path(Journal.AUTO)
    var town := Journal.City.new()
    root.add_child(town)
    check(town.is_inside_tree(), "test the actual tree exit signal")
    town.journal = other
    var tally := {"saved":0, "failed":0}
    other.saved.connect(func():
        check(OS.get_thread_caller_id() == OS.get_main_thread_id(), "save notice on main thread")
        tally.saved += 1
    )
    other.failed.connect(func():
        check(OS.get_thread_caller_id() == OS.get_main_thread_id(), "failure notice on main thread")
        tally.failed += 1
    )
    put(auto, FileAccess.get_file_as_string(journal.path(2)))
    check(other.resume(Journal.AUTO) and town.restore(), "arrive with solved first chapter")
    other.seconds = 861.9
    town.zone = 0
    town.queue_checkpoint()
    town.zone = 1
    town.mark("moved")
    town.growth.earn(6, 10)
    other.seconds = 900
    check(tally.saved == 0, "no optimistic success notice")
    check(other.store(1) and tally.saved == 1, "manual copy waits for the arrival")
    var shown: Dictionary = other.inspect(1).state
    check(shown.seconds == 861 and shown.city.zone == 0 and not shown.city.flags.has("moved")
            and shown.city.growth.stamps == town.growth.stamps - 6, "frozen arrival snapshot")
    town.queue_checkpoint()
    check(other.inspect(Journal.AUTO, true).state.city.zone == 1 and tally.saved == 2,
            "opening a save list sees the latest destination")
    var first := FileAccess.get_file_as_bytes(auto)
    town.zone = 0
    town.queue_checkpoint()
    var current := other.revision(Journal.AUTO)
    check(current[auto] == FileAccess.get_sha256(auto) and FileAccess.get_file_as_bytes(auto + ".bak") == first,
            "revision and rotated predecessor describe the completed transfer")
    town.zone = 1
    town.queue_checkpoint()
    town.zone = 0
    town.queue_checkpoint()
    check(other.current.city.zone == 0 and tally.saved == 5 and tally.failed == 0, "consecutive arrivals serialize")
    check(JSON.parse_string(FileAccess.get_file_as_string(auto + ".bak")).city.zone == 1, "last correct predecessor")
    town.zone = 1
    town.queue_checkpoint()
    town.zone = 0
    check(town.save_game() and other.current.city.zone == 0 and tally.saved == 7, "next checkpoint wins")
    town.zone = 1
    town.queue_checkpoint()
    check(other.resume(1) and other.current == shown and tally.saved == 8, "load waits for pending checkpoint")
    var disk := FileAccess.get_file_as_bytes(auto)
    check(DirAccess.make_dir_absolute(auto + ".tmp") == OK, "obstruct the writer")
    town.queue_checkpoint()
    check(other.current == shown and tally.failed == 1 and tally.saved == 8
            and FileAccess.get_file_as_bytes(auto) == disk, "failed trip leaves the prior current and primary")
    check(DirAccess.remove_absolute(auto + ".tmp") == OK, "unblock the writer")
    put(auto + ".bak", '{"version":99}')
    town.queue_checkpoint()
    check(other.finish_checkpoint() and tally.failed == 2 and FileAccess.get_file_as_bytes(auto) == disk
            and FileAccess.get_file_as_string(auto + ".bak") == '{"version":99}', "future backup stays protected")
    check(DirAccess.remove_absolute(auto + ".bak") == OK, "release the protected fixture")
    town.queue_checkpoint()
    check(other.begin() and other.current.city.is_empty() and tally.saved == 9, "new game cannot be replaced by a late save")
    # The frame loop may never tick again after an immediate exit.
    check(other.resume(1) and town.restore(), "reopen before exit")
    town.zone = 1
    var pavement := {"zone":1, "x":1742.25, "facing":-1.0}
    town.growth.settings.pixel = 9
    town.queue_checkpoint(pavement)
    pavement.x = 3100.0
    town.growth.settings.pixel = 4
    root.remove_child(town)
    var on_exit: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(auto)).city
    check(tally.saved == 10 and on_exit.zone == 1 and on_exit.street.x == 1742.25
            and on_exit.street.facing == -1 and on_exit.growth.settings.pixel == 9,
            "leaving settles the position and workshop settings captured before play resumed")
    town.journal = null
    town.save_path = dir.path_join("standalone.json")
    root.add_child(town)
    town.zone = 0
    town.queue_checkpoint()
    town.zone = 1
    root.remove_child(town)
    check(JSON.parse_string(FileAccess.get_file_as_string(town.save_path)).zone == 0,
            "standalone scene exit also waits for its original snapshot")
    town.queue_checkpoint()
    check(JSON.parse_string(FileAccess.get_file_as_string(town.save_path)).zone == 1,
            "outside the tree an arrival finishes synchronously")
    root.add_child(town)
    put(town.save_path + ".bak", '{"version":99}')
    town.zone = 0
    town.queue_checkpoint()
    check(town.save_blocked and not town._pending and JSON.parse_string(FileAccess.get_file_as_string(town.save_path)).zone == 1,
            "status read waits for the standalone writer and reports a protected backup")
    town.free()
    for name in DirAccess.get_files_at(dir):
        check(not name.ends_with(".tmp"), "no staged files left on exit")
        check(DirAccess.remove_absolute(dir.path_join(name)) == OK, "clean arrival fixture")
    check(DirAccess.remove_absolute(dir) == OK, "remove arrival folder")


func _previews() -> void:
    var path := journal.path(Journal.COUNT)
    var current: Dictionary = journal.inspect(2).state
    var backup := current.duplicate(true)
    backup.seconds = 100
    put(path, JSON.stringify(current))
    put(path + ".bak", JSON.stringify(backup))
    var card := journal.inspect(Journal.COUNT, true)
    check(journal.summary(card) == journal.summary(journal.inspect(Journal.COUNT)),
            "card summary comes from the primary, with the original save format")
    check(card.state == current and not card.state.has("summary"), "preview cannot become part of a checkpoint")
    card.summary.seconds = 900
    card.state.city.flags["preview"] = true
    card = journal.inspect(Journal.COUNT, true)
    check(not card.state.city.flags.has("preview") and card.summary.seconds == 83 and
            journal.inspect(Journal.COUNT).state == current, "modifying a visible card cannot change a later preview or load")
    var next := current.duplicate(true)
    next.seconds = 82
    put(path, JSON.stringify(next))
    check(journal.summary(journal.inspect(Journal.COUNT, true)).seconds == 82 and journal.summary(card).seconds == 83,
            "same-size replacement is visible immediately and the previous card is independent")
    put(path, "{")
    card = journal.inspect(Journal.COUNT, true)
    check(card.status == Status.BACKUP and journal.summary(card).seconds == 100, "damaged primary displays backup details")
    check(DirAccess.remove_absolute(path + ".bak") == OK and
            journal.inspect(Journal.COUNT, true).status == Status.DAMAGED, "a removed backup is never retained")
    put(path, JSON.stringify(current))
    var invalid := backup.duplicate(true)
    invalid.city.level = 99
    put(path + ".bak", JSON.stringify(invalid))
    for i in 2:
        check(journal.inspect(Journal.COUNT, true).status == Status.READY, "preview a healthy primary twice")
    put(path, "{")
    check(journal.inspect(Journal.COUNT, true).status == Status.DAMAGED,
            "checking a backup version never validates it as a playable record")
    put(path, JSON.stringify(current))
    put(path + ".bak", JSON.stringify(backup))
    check(journal.inspect(Journal.COUNT, true).status == Status.READY, "valid secondary generation")
    backup.city.version = Slot.VERSION + 1
    put(path + ".bak", JSON.stringify(backup))
    card = journal.inspect(Journal.COUNT, true)
    check(card.status == Status.BLOCKED and card.state.is_empty() and journal.summary(card).is_empty(),
            "a healthy primary cannot hide a newer nested backup")
    check(Slot.clear(path), "remove private card fixtures")
    var writer := Journal.new(folder)
    writer.current = backup.duplicate(true)
    writer.current.city.version = Slot.VERSION
    var source := JSON.stringify(current)
    var protected := current.duplicate(true)
    protected.city.version = float(Slot.VERSION + 1)
    var future := JSON.stringify(protected)
    check(future.length() == source.length() and future != source, "same-size protected card")
    put(path, source)
    put(path + ".bak", source)
    for target in [path, path + ".bak"]:
        card = writer.inspect(Journal.COUNT, true)
        check(card.status == Status.READY, "preview before manual overwrite")
        card.state.city.flags.clear()
        put(target, future)
        var revision := writer.revision(Journal.COUNT)
        check(not writer.store(Journal.COUNT) and writer.revision(Journal.COUNT) == revision,
                "even after a full preview a newer primary or backup blocks a write")
        put(target, source)
    card = writer.inspect(Journal.COUNT, true)
    card.state.city.flags.clear()
    var changed := JSON.stringify(next)
    put(path, changed)
    check(writer.store(Journal.COUNT) and FileAccess.get_file_as_string(path + ".bak") == changed,
            "rotate the file actually on disk, independent of the old preview")
    check(writer.inspect(Journal.COUNT, true).summary.seconds == 100, "refresh the written generation")
    put(path, source)
    check(writer.store(Journal.COUNT) and FileAccess.get_file_as_string(path + ".bak") == source,
            "another slot write must rotate the new predecessor")
    check(Slot.clear(path), "clear overwrite fixtures")


func _save_page() -> void:
    var dir := folder.path_join("목록")
    check(DirAccess.make_dir_absolute(dir) == OK, "isolated save page")
    var records := Journal.new(dir)
    var data: Dictionary = journal.inspect(2).state
    for i in Journal.QUICK + 1:
        data.seconds = 100 + i
        data.time = 1700000000 + i * 60
        var path := records.path(i)
        if i != 2:
            put(path, "{" if i in [3, 4] else JSON.stringify(data))
        if i in [1, 3, 5]:
            put(path + ".bak", '{"version":99}' if i == 5 else JSON.stringify(data))
    var rows := records.previews()
    var states := [Status.READY, Status.READY, Status.EMPTY, Status.BACKUP, Status.DAMAGED,
            Status.BLOCKED, Status.READY, Status.READY]
    for i in states.size():
        var one := records.inspect(i)
        check(rows[i].revision == records.revision(i), "both generation hashes from the visible card %d" % i)
        check(rows[i].status == states[i] and rows[i].state == one.state
                and records.summary(rows[i]) == records.summary(one), "correct card and local date in slot %d" % i)
    rows[1].summary.seconds = 888
    rows[3].state.city.flags["edit"] = true
    data.seconds = 321
    put(records.path(Journal.QUICK), JSON.stringify(data))
    put(records.path(1) + ".bak", '{"version":99}')
    var again := records.previews(records.inspect(Journal.AUTO, true))
    check(again[1].revision != rows[1].revision and again[Journal.QUICK].revision != rows[Journal.QUICK].revision,
            "the hashes shown at confirmation stay independent of the next read")
    check(again[1].status == Status.BLOCKED and not again[3].state.city.flags.has("edit")
            and again[Journal.QUICK].summary.seconds == 321 and rows[Journal.QUICK].summary.seconds == 107,
            "refresh same-size quick writes and protected backups without sharing rows")
    for i in states.size():
        check(Slot.clear(records.path(i)), "remove page fixture %d" % i)
    check(DirAccess.remove_absolute(dir) == OK, "remove save page directory")


func _broken_fields() -> void:
    var path := folder.path_join("malformed.json")
    var valid: Dictionary = journal.inspect(1).state
    put(path + ".bak", JSON.stringify(valid))
    for bad in ["unknown", [null], {"value":1}]:
        var opening := journal._make({}, {}, 0, 100)
        opening.opening = bad
        check(journal._decode(opening).is_empty(), "reject malformed opening flag")
        for field in ["version", "format", "first.version", "first.street_layout", "city.version",
                "city.growth.runs.question", "city.growth.runs.recent"]:
            var data := valid.duplicate(true)
            var part := data
            var keys: PackedStringArray = field.split(".")
            for i in keys.size()-1:
                part = part[keys[i]]
            part[keys[-1]] = bad
            put(path, JSON.stringify(data))
            var entry := Slot.inspect(path, journal._decode)
            check(entry.status == Status.BACKUP and entry.state == valid, "backup for malformed " + field)


func _damaged_header() -> void:
    var path := journal.path(Journal.COUNT)
    var good: Dictionary = journal.inspect(1).state
    put(path + ".bak", JSON.stringify(good))
    var damaged := good.duplicate(true)
    damaged.time = 253402300800
    put(path,JSON.stringify(damaged))
    check(journal.inspect(Journal.COUNT,true).status == Status.BACKUP, "invalid date falls back before formatting the slot")
    var note := good.duplicate(true)
    note.city.flags["한글\uFFFD"] = true
    var bytes := JSON.stringify(note).to_utf8_buffer()
    put(path,bytes.get_string_from_utf8())
    check(journal.inspect(Journal.COUNT).state == note, "legitimate names may contain a replacement character")
    bytes.append(0)
    bytes.append(123)
    var file := FileAccess.open(path,FileAccess.WRITE)
    check(file.store_buffer(bytes), "write embedded NUL")
    file.close()
    check(journal.inspect(Journal.COUNT,true).status == Status.BACKUP, "do not accept a truncated UTF-8 prefix")
    file = FileAccess.open(path,FileAccess.WRITE)
    file.seek(Slot.MAX_FILE_BYTES)
    check(file.store_8(0), "make an implausibly large record")
    file.close()
    check(journal.inspect(Journal.COUNT,true).status == Status.BLOCKED and not journal.store(Journal.COUNT)
            and not journal.erase(Journal.COUNT), "never load or replace an oversized generation")
    check(Slot.file_revision(path).is_empty(), "a replacement over the size limit cannot be approved")
    put(path, "")
    check(Slot.file_revision(path) == FileAccess.get_sha256(path) and not Slot.file_revision(path).is_empty(),
            "an empty damaged file is distinct from an unreadable one")
    check(Slot.clear(path), "remove damaged header fixtures")


func _replace() -> void:
    var old := FileAccess.get_file_as_bytes(journal.path(1))
    check(journal.begin() and journal.current.opening and journal.seconds == 0, "brand new")
    var book := Journal.Book.new()
    book.journal = journal
    check(not book.restore() and book.save_at(500) and journal.store(3), "prologue")
    check(book.restore() and book.stage == book.Stage.NORMAL and book.resume_x == 500, "restore prologue walk")
    var legacy: Dictionary = book.snapshot(500)
    legacy.erase("facing")
    check(book._decode(legacy, true).facing == 1, "older walk defaults to right")
    for bad in [null, false, "-1", {}, 0, -2, -0.9]:
        legacy.facing = bad
        check(book._decode(legacy, true).facing == 1, "invalid optional direction keeps a usable walk")
    book.stage = book.Stage.CENSORED
    check(book.collect(1) and book.save_at(1234, -1) and journal.store(4), "post-censor checkpoint")
    check(journal.current.city.is_empty(), "new case has no old district")
    check(journal.resume(1) and journal.seconds == 83 and not journal.current.city.flags.has("1:b"), "restore first town")
    check(FileAccess.get_file_as_bytes(journal.path(1)) == old, "load cannot mutate manual")
    check(journal.resume(2) and journal.current.city.flags.has("1:b"), "restore second town")
    check(journal.resume(4) and book.restore() and book.evidence == 1 and book.resume_x == 1234, "back to first")
    check(book.resume_facing == -1, "the first case retains its own direction")
    check(journal.current.city.is_empty() and journal.inspect(0).state.city.is_empty(), "load cannot mix campaigns")
    check(not journal.store(0) and not journal.erase(0) and not journal.erase(-1), "manual-only commands")
    check(journal.store(2) and journal.erase(2) and journal.inspect(2).status == Status.EMPTY, "erase both generations")
    check(journal.store(5) and journal.store(6), "all manual positions")
    book.free()


func _gate_retry() -> void:
    var old := journal.current.duplicate(true)
    var solved: Dictionary = journal.inspect(1).state.first
    var town: Dictionary = journal.inspect(1).state.city
    var temp := journal.path(0) + ".tmp"
    check(DirAccess.make_dir_absolute(temp) == OK, "deny gate autosave")
    check(not journal.checkpoint(solved, false) and journal.current == old, "failed gate stays uncommitted")
    var x := float(solved.x)
    solved.x = 501
    check(not journal.checkpoint(town, true) and journal.current == old, "failed town retry stays uncommitted")
    check(DirAccess.remove_absolute(temp) == OK, "allow town save")
    check(journal.checkpoint(town, true) and journal.resume(0) and journal.current.first.x == x
            and journal.current.city == town, "next town save recovers the whole solved case")
    check(journal.resume(4), "return to incomplete case")
    check(DirAccess.make_dir_absolute(temp) == OK, "deny second gate autosave")
    check(not journal.checkpoint(solved, false), "second failed gate")
    check(DirAccess.remove_absolute(temp) == OK, "allow another slot")
    check(journal.resume(4) and not journal.checkpoint(town, true) and journal.current.city.is_empty(),
            "a different session never picks up a pending gate")


func _protected_pair() -> void:
    var path := journal.path(2)
    var backup := path + ".bak"
    check(DirAccess.make_dir_absolute(backup) == OK, "obstruct backup path")
    check(journal.inspect(2).status == Status.BLOCKED and not journal.store(2)
            and not FileAccess.file_exists(path), "no orphaned primary behind a blocked backup")
    check(DirAccess.remove_absolute(backup) == OK, "release backup path")
    # Each half of a journal carries its own format revision.
    for part in ["first", "city"]:
        var newer: Dictionary = journal.inspect(1).state
        newer[part].version = Slot.VERSION + 1
        var payload := JSON.stringify(newer)
        put(path, "{")
        put(backup, payload)
        check(journal.inspect(2).status == Status.BLOCKED and not journal.store(2)
                and not journal.erase(2) and not journal.resume(2), "future " + part)
        check(FileAccess.get_file_as_string(path) == "{" and FileAccess.get_file_as_string(backup) == payload,
                "both generations retained for " + part)
    put(backup, JSON.stringify(journal.current))
    check(journal.store(2) and journal.inspect(2).status == Status.READY, "retry a previously blocked slot")


func _quick_guard() -> void:
    var quick := journal.path(Journal.QUICK)
    var backup := quick + ".bak"
    var first: Dictionary = journal.inspect(1).state.first
    for name in [quick, backup]:
        for broken in ["{", '{"version":999}']:
            put(name, broken)
            check(not journal.quick_save(first, false) and FileAccess.get_file_as_string(name) == broken,
                    "fast save cannot archive the only corrupt or protected generation")
            check(DirAccess.remove_absolute(name) == OK, "release quick fixture")
    put(quick, "{")
    var previous := JSON.stringify(journal.inspect(1).state)
    put(backup, previous)
    check(journal.quick_save(first, false) and journal.inspect(Journal.QUICK).status == Status.READY,
            "valid backup permits a fresh quicksave")
    check(FileAccess.get_file_as_string(backup) == previous, "good quick backup stays available")


func _running_quick() -> void:
    var dir := folder.path_join("running")
    check(DirAccess.make_dir_absolute(dir) == OK, "separate quick slot")
    var records := Journal.new(dir)
    var original: Dictionary = journal.inspect(2).state
    put(records.path(0), JSON.stringify(original))
    check(records.resume(0), "start quick test in town")
    var town: Dictionary = original.city
    var notices := {"saved":0, "failed":0}
    records.saved.connect(func(): notices.saved += 1)
    records.failed.connect(func(): notices.failed += 1)
    records.seconds = 680
    var job := records.queue_quick_save(town, true)
    town.flags["after"] = true
    records.seconds = 687
    records.queue_city_checkpoint(town)
    var page := records.previews()
    check(job.committed and page[0].state.city.flags.has("after") and page[0].summary.seconds == 687
            and not page[Journal.QUICK].state.city.flags.has("after") and page[Journal.QUICK].summary.seconds == 680
            and notices.saved == 1 and notices.failed == 0, "a later automatic arrival and F5 remain independent")
    var older := records.queue_quick_save(town, true)
    records.seconds = 696
    var last := records.queue_quick_save(town, true)
    check(older.committed and records.resume(Journal.QUICK) and last.committed and records.seconds == 696
            and JSON.parse_string(FileAccess.get_file_as_string(records.path(Journal.QUICK) + ".bak")).seconds == 687,
            "consecutive presses and immediate load keep the latest two marks")
    job = records.queue_quick_save(town, true)
    check(records.erase(Journal.QUICK) and job.committed and records.revision(Journal.QUICK).is_empty(),
            "a removed quick slot cannot reappear when its worker finishes")
    check(Slot.clear(records.path(0)) and DirAccess.remove_absolute(dir) == OK, "remove running fixture")


func _rotating() -> void:
    var child := folder.path_join("rotation")
    check(DirAccess.make_dir_absolute(child) == OK, "rotation fixture")
    var records := Journal.new(child)
    var first: Dictionary = journal.inspect(1).state.first
    check(records.begin(), "open isolated journal")
    for index in [Journal.AUTO, Journal.QUICK]:
        var save := records.checkpoint if index == Journal.AUTO else records.quick_save
        var path := records.path(index)
        var backup := path + ".bak"
        for turn in 4:
            records.seconds += 30
            check(save.call(first, false), "successive checkpoint")
        var before := FileAccess.get_file_as_string(backup)
        var future := before.replace('"version":2','"version":9')
        check(before != future and before.length() == future.length(), "same-size newer version")
        put(backup, future)
        var protected := records.revision(index)
        check(not save.call(first, false) and records.revision(index) == protected, "refuse a newer backup after rotation")
        put(backup, before)
        records.seconds += 30
        var primary := FileAccess.get_file_as_bytes(path)
        check(save.call(first, false) and primary == FileAccess.get_file_as_bytes(backup), "restore, then rotate the live file")
        check(DirAccess.remove_absolute(path) == OK and records.inspect(index).status == Status.BACKUP,
                "freshly read predecessor can stand alone")
        check(DirAccess.remove_absolute(backup) == OK and records.inspect(index).status == Status.EMPTY,
                "remembered bytes cannot resurrect a deleted backup")
        check(save.call(first, false) and not FileAccess.file_exists(backup), "no old generation carried across deletion")
        check(Slot.clear(path), "remove rotating pair")
    check(DirAccess.remove_absolute(child) == OK, "remove rotation fixture")


func _manual_pair() -> void:
    var child := folder.path_join("paired")
    check(DirAccess.make_dir_absolute(child) == OK, "manual fixture")
    var records := Journal.new(child)
    var first: Dictionary = journal.inspect(1).state.first
    var auto := records.path(Journal.AUTO)
    var target := records.path(4)
    var manual := records.manual_save(4)
    check(records.manual_save(0) == null and records.manual_save(Journal.QUICK) == null,
            "only manual slots may accompany a checkpoint")
    check(records.begin() and records.store(4), "opening in both slots")
    var opening := FileAccess.get_file_as_string(target)
    records.seconds = 17
    check(records.checkpoint(first, false), "an independent autosave")
    var prior := FileAccess.get_file_as_string(auto)
    records.seconds = 24
    check(records.checkpoint(first, false, manual) and manual.written, "write a manual copy")
    check(FileAccess.get_file_as_bytes(auto) == FileAccess.get_file_as_bytes(target)
            and FileAccess.get_file_as_string(target + ".bak") == opening
            and FileAccess.get_file_as_string(auto + ".bak") == prior, "same payload, distinct predecessors")
    records.inspect(4, true)
    records.inspect(0, true)
    var shown := records.inspect_manual_copy(4)
    shown.state.clear()
    check(int(records.inspect(0, true).state.seconds) == 24, "display copies cannot change one another")
    put(target, prior)
    check(int(records.inspect_manual_copy(4).state.seconds) == 17, "a different file beats a preview hint")
    put(target + ".bak", '{"version":999}')
    var protected := records.revision(4)
    records.seconds = 35
    check(records.checkpoint(first, false, manual) and not manual.written
            and records.revision(4) == protected and int(records.inspect(0).state.seconds) == 35,
            "a protected manual backup leaves the autosave intact")
    put(target + ".bak", opening)
    put(auto + ".bak", '{"version":999}')
    protected = records.revision(4)
    check(not records.checkpoint(first, false, manual) and not manual.written
            and records.revision(4) == protected, "failed autosave cannot rotate a manual file")
    check(Slot.clear(auto) and Slot.clear(target) and DirAccess.remove_absolute(child) == OK, "remove manual fixture")


func _queued_pair() -> void:
    var dir := folder.path_join("queued")
    check(DirAccess.make_dir_absolute(dir) == OK, "private queued saves")
    var pair := Journal.new(dir)
    var auto := pair.path(0)
    var target := pair.path(3)
    var first: Dictionary = journal.inspect(1).state.first
    check(pair.begin() and pair.store(3), "two independent originals")
    var earlier := FileAccess.get_file_as_bytes(target)
    var expected := {0:pair.revision(0), 3:pair.revision(3)}
    var observed := {"saved":0, "failed":0}
    pair.saved.connect(func():
        check(OS.get_thread_caller_id() == OS.get_main_thread_id(), "manual success on main thread")
        observed.saved += 1
    )
    pair.failed.connect(func(): observed.failed += 1)
    check(not pair.queue_manual_save(0, first, false, expected)
            and not pair.queue_manual_save(3, first, false, {3:{}}), "must identify both destinations")
    pair.seconds = 937
    var initial: float = first.x
    var job := pair.queue_manual_save(3, first, false, expected)
    first.x += 80
    expected[3].clear()
    pair.seconds = 981
    check(observed.saved == 0, "no early success when submission returns")
    var ready := pair.inspect(3, true)
    check(ready.status == Status.READY and ready.state.first.x == initial and ready.state.seconds == 937
            and job.committed and job.manual.written and observed.saved == 1, "slot inspection joins a frozen copy")
    var cards: Dictionary = job.manual.cards
    check(cards.size() == 2 and cards[0].revision == pair.revision(0) and cards[3].revision == pair.revision(3)
            and cards[3].summary == ready.summary and cards[3].state == ready.state,
            "the worker read back both committed generations and their individual backups")
    cards[3].state.first.x += 70
    cards[3].summary.seconds = 0
    check(cards[0].state.first.x == initial and cards[0].summary.seconds == 937
            and pair.inspect(3, true) == ready and pair.current.first.x == initial,
            "editing a completed card cannot mutate another display, a cache or the current game")
    check(FileAccess.get_file_as_bytes(auto) == FileAccess.get_file_as_bytes(target)
            and FileAccess.get_file_as_bytes(target + ".bak") == earlier, "matching saved bytes and manual backup")

    for path in [target, target + ".bak", auto, auto + ".bak"]:
        expected = {0:pair.revision(0), 3:pair.revision(3)}
        var original := FileAccess.get_file_as_string(path)
        put(path, original + " ")
        var fresh := [pair.revision(0), pair.revision(3)]
        job = pair.queue_manual_save(3, first, false, expected)
        check(pair.finish_checkpoint() and job.manual.changed and not job.committed and job.manual.cards.is_empty()
                and fresh == [pair.revision(0), pair.revision(3)] and observed.saved == 1
                and observed.failed == 0, "cancel a changed generation without touching either pair")
        put(path, original)
    expected = {0:pair.revision(0), 3:pair.revision(3)}
    check(DirAccess.make_dir_absolute(target + ".tmp") == OK, "block only the second commit")
    job = pair.queue_manual_save(3, first, false, expected)
    check(pair.revision(3) == expected[3] and job.committed and not job.manual.written
            and job.manual.cards.is_empty() and pair.current.seconds == 981 and observed.saved == 2,
            "an auto-only commit must not publish a saved pair")
    check(DirAccess.remove_absolute(target + ".tmp") == OK, "restore the manual destination")
    expected = {0:pair.revision(0), 3:pair.revision(3)}
    check(DirAccess.make_dir_absolute(auto + ".tmp") == OK, "block the first commit")
    pair.seconds = 1002
    job = pair.queue_manual_save(3, first, false, expected)
    check(pair.current.seconds == 981 and not job.committed and not job.manual.written
            and pair.revision(3) == expected[3] and observed.failed == 1, "failed auto cannot write the copy")
    check(DirAccess.remove_absolute(auto + ".tmp") == OK, "restore the automatic destination")
    job = pair.queue_manual_save(3, first, false, expected)
    check(pair.resume(3) and job.manual.written and pair.seconds == 1002 and observed.saved == 3,
            "a load right after confirming waits for the new generation")
    check(Slot.clear(auto) and Slot.clear(target) and DirAccess.remove_absolute(dir) == OK, "remove queued copies")


func _transfers() -> void:
    var dir := folder.path_join("transfers")
    if DirAccess.make_dir_absolute(dir) != OK:
        check(false, "private transfer folder")
        return
    var other := Journal.new(dir)
    check(other.begin(), "initial autosave")
    var auto := other.path(Journal.AUTO)
    for slot in [2, Journal.QUICK]:
        var path := other.path(slot)
        var before := FileAccess.get_file_as_bytes(auto)
        var data := other.current.duplicate(true)
        data.seconds = 300 + slot
        var source := JSON.stringify(data, "  ", false, true) + "\n"
        var bytes := source.to_utf8_buffer()
        put(path, source)
        var card := other.inspect(slot, true)
        check(card.state.seconds == data.seconds and not card.has("bytes"), "separate display data")
        card.state.seconds = 0
        check(other.resume(slot) and other.seconds == data.seconds and not other.recovered,
                "a fresh disk read selects the committed record")
        check(FileAccess.get_file_as_bytes(auto) == bytes and FileAccess.get_file_as_bytes(auto + ".bak") == before,
                "preserve the source bytes and the previous autosave")
        # An existing save made on another machine can have different
        # whitespace and spellings for numbers in all three files.
        put(auto, source)
        put(auto + ".bak", before.get_string_from_utf8())
        check(other.resume(slot) and FileAccess.get_file_as_bytes(auto + ".bak") == before,
                "loading an identical copy cannot displace a distinct backup")
        # Matching the last promoted file can avoid duplicate decoding. A
        # replacement of exactly the same length must still be checked afresh.
        var future := source.replace('"version": 2', '"version": 9')
        check(future != source and future.length() == source.length(), "same-size protected generation")
        for target in [auto, auto + ".bak"]:
            var original := FileAccess.get_file_as_string(target)
            put(target, future)
            var protected := other.revision(Journal.AUTO)
            check(not other.resume(slot) and other.revision(Journal.AUTO) == protected,
                    "check both live files after promotion")
            put(target, original)
        var replacement := source.replace('"seconds": ' + str(data.seconds), '"seconds": 482')
        check(replacement != source and replacement.length() == source.length(), "same-size replacement")
        put(auto, replacement)
        check(other.resume(slot) and FileAccess.get_file_as_string(auto + ".bak") == replacement,
                "rotate the live predecessor even after a promotion")
        put(path + ".bak", source)
        put(path, "{truncated")
        check(other.resume(slot) and other.recovered and FileAccess.get_file_as_bytes(auto) == bytes,
                "recover the exact manual or quick backup")
        check(FileAccess.get_file_as_string(path) == "{truncated", "never rewrite the source slot")
        var active := FileAccess.get_file_as_bytes(auto)
        put(path, '{"version":99}')
        check(not other.resume(slot) and FileAccess.get_file_as_bytes(auto) == active,
                "a protected primary takes precedence over a readable backup")
    var good := (JSON.stringify(other.current, "  ", false, true) + "\n").to_utf8_buffer()
    put(auto + ".bak", good.get_string_from_utf8())
    put(auto, "{truncated")
    check(other.resume(Journal.AUTO) and other.recovered and FileAccess.get_file_as_bytes(auto) == good,
            "repair the autosave without altering the backup representation")
    check(FileAccess.get_file_as_bytes(auto + ".bak") == good, "retain the last recoverable generation")
    for file in DirAccess.get_files_at(dir):
        check(DirAccess.remove_absolute(dir.path_join(file)) == OK, "clean transfer fixture")
    check(DirAccess.remove_absolute(dir) == OK, "remove transfer folder")


func _damage() -> void:
    var immutable := journal.current.duplicate(true)
    var auto := journal.path(0)
    var manual := journal.path(5)
    put(manual, '{"version":99}')
    check(journal.inspect(5).status == Status.BLOCKED and not journal.store(5) and not journal.erase(5), "future data protected")
    check(not journal.resume(5) and journal.current == immutable, "failed load retains active scene")
    var broken := journal.current.duplicate(true)
    broken.city = journal.inspect(1).state.city
    put(journal.path(6), JSON.stringify(broken))
    check(journal.inspect(6).status == Status.DAMAGED and not journal.resume(6), "reject mixed first and town")
    var temp := auto + ".tmp"
    check(DirAccess.make_dir_absolute(temp) == OK, "simulate no space")
    check(not journal.begin() and not journal.resume(1) and journal.current == immutable, "failed write cannot switch session")
    check(DirAccess.remove_absolute(temp) == OK, "restore write access")
    put(auto, "{")
    check(journal.inspect(0).status == Status.BACKUP and FileAccess.get_file_as_string(auto) == "{", "preview leaves corruption alone")
    check(journal.resume(0) and journal.recovered and journal.inspect(0).status == Status.READY, "repair on use")
    put(auto + ".bak", '{"version":99}')
    var good := FileAccess.get_file_as_bytes(auto)
    check(journal.inspect(0).status == Status.BLOCKED and not journal.begin() and not journal.resume(1), "protected backup")
    check(FileAccess.get_file_as_bytes(auto) == good, "no unintended replacement")
