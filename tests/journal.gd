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
    if DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return
    _legacy_pair()
    _replace()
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
    check(city.mark("1:a") and city.save_game() and journal.store(1), "save upgraded district")
    check(city.mark("1:b") and not journal.current.city.flags.has("1:b"), "checkpoint is immutable")
    check(city.save_game() and journal.store(2), "independent second record")
    check(journal.summary(journal.inspect(2)).seconds == 83, "elapsed time")
    city.free()


func _replace() -> void:
    var old := FileAccess.get_file_as_bytes(journal.path(1))
    check(journal.begin() and journal.current.opening and journal.seconds == 0, "brand new")
    var book := Journal.Book.new()
    book.journal = journal
    check(not book.restore() and book.save_at(500) and journal.store(3), "prologue")
    check(book.restore() and book.stage == book.Stage.NORMAL and book.resume_x == 500, "restore prologue walk")
    book.stage = book.Stage.CENSORED
    check(book.collect(1) and book.save_at(1234) and journal.store(4), "post-censor checkpoint")
    check(journal.current.city.is_empty(), "new case has no old district")
    check(journal.resume(1) and journal.seconds == 83 and not journal.current.city.flags.has("1:b"), "restore first town")
    check(FileAccess.get_file_as_bytes(journal.path(1)) == old, "load cannot mutate manual")
    check(journal.resume(2) and journal.current.city.flags.has("1:b"), "restore second town")
    check(journal.resume(4) and book.restore() and book.evidence == 1 and book.resume_x == 1234, "back to first")
    check(journal.current.city.is_empty() and journal.inspect(0).state.city.is_empty(), "load cannot mix campaigns")
    check(not journal.store(0) and not journal.erase(0) and not journal.erase(-1), "manual-only commands")
    check(journal.store(2) and journal.erase(2) and journal.inspect(2).status == Status.EMPTY, "erase both generations")
    check(journal.store(5) and journal.store(6), "all manual positions")
    book.free()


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
