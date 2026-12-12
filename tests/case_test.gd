extends SceneTree

const Case = preload("res://case/investigation.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        printerr(message)


func _init() -> void:
    var book := Case.new()
    book.save_path = "user://test_postal_%d.json" % OS.get_process_id()
    check(not book.restore(), "Fresh save")
    check(not book.collect(1), "Premature clue")
    book.stage = Case.Stage.CENSORED
    check(book.collect(2) and not book.collect(2), "Duplicate")
    check(not book.repair() and not book.collect(4), "Premature repair")
    check(book.collect(1) and book.repair() and book.stamps == 1, "Mobility")
    check(book.collect(8) and book.collect(4) and book.repair(), "Detail")
    check(book.xp == 80 and book.stamps == 2 and not book.repair(), "Read first")
    check(book.collect(16) and book.repair() and book.stamps == 0, "Trace")
    check(not book.present(2, 8) and book.solved == 0, "Wrong answer")
    check(book.present(1, 2) and not book.present(1, 1), "Proof lock")
    book.save_at(1840)
    check(book.present(2, 4) and book.present(4, 8), "Proof")
    book.save_at(2100)
    var loaded := Case.new()
    loaded.save_path = book.save_path
    check(loaded.restore() and loaded.solved == 7 and loaded.resume_x == 2100, "Save / resume")
    check(loaded.stamps == 0 and loaded.xp == 100, "Restored balance")
    var f := FileAccess.open(book.save_path, FileAccess.WRITE)
    f.store_string('{"version":1,"stage":4,"evidence":0,"solved":7,"x":2500}')
    f.close()
    check(not loaded.restore(), "Corrupt progression")
    loaded.reset_case()
    loaded.free()
    book.free()
    if not failures:
        print("PASS repairs, rewards, deduction, save, corruption")
    quit(failures)
