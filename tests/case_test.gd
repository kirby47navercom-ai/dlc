extends SceneTree
## godot --headless --script res://tests/case_test.gd

const Case = preload("res://case/investigation.gd")
var failures := 0


func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        printerr(message)


func _init() -> void:
    var book := Case.new()
    book.save_path = "user://test_postal_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
    check(not book.restore(), "Fresh save")
    check(not book.collect(1), "Premature clue")
    book.stage = Case.Stage.CENSORED
    check(book.collect(2) and not book.collect(2), "Duplicate")
    check(not book.can_repair() and not book.collect(4), "Premature repair")
    check(book.collect(1) and book.can_repair() and book.stamps == 6 and book.xp == 45, "First achievement")
    check(book.growth.purchase("MOV_BASE") and book.stamps == 3, "Mobility")
    book.sync()
    check(book.stage == Case.Stage.MOBILITY and book.collect(8) and book.collect(4), "Detail")
    check(book.xp == 110 and book.stamps == 11 and not book.collect(16), "Unopened invoice")
    check(book.growth.purchase("UI_LENS"), "Document lens")
    book.sync()
    check(book.collect(16) and book.growth.purchase("UI_RING") and book.growth.purchase("SYS_PRESS"), "Trace")
    book.sync()
    check(book.stage == Case.Stage.TRACE and book.stamps == 6, "Unlock evidence")
    check(not book.present(2, 8) and book.solved == 0, "Wrong answer")
    check(book.present(1, 2) and not book.present(1, 1), "Proof lock")
    book.save_at(1840)
    check(book.present(2, 4) and book.present(4, 8), "Proof")
    check(not book.growth.has("ACH_ZERO"), "Mistake must prevent perfect bonus")
    book.save_at(2100)
    var loaded := Case.new()
    loaded.save_path = book.save_path
    check(loaded.restore() and loaded.solved == 7 and loaded.resume_x == 2100, "Save / resume")
    check(loaded.stamps == 6 and loaded.xp == 145 and loaded.growth.has("SYS_PRESS"), "Restored balance")
    var f := FileAccess.open(book.save_path, FileAccess.WRITE)
    f.store_string('{"version":1,"stage":3,"evidence":15,"solved":0,"x":1840}')
    f.close()
    check(loaded.restore() and loaded.growth.has("UI_LENS") and not loaded.growth.has("SYS_PRESS"), "Legacy detail")
    check(loaded.xp == 110 and loaded.stamps == 6, "Legacy achievements and retained stamps")
    f = FileAccess.open(book.save_path, FileAccess.WRITE)
    f.store_string('{"version":1,"stage":6,"evidence":31,"solved":7,"x":4400}')
    f.close()
    check(loaded.restore() and loaded.growth.has("SYS_PRESS") and loaded.growth.has("ACH_CASE1"), "Legacy solved")
    check(loaded.xp == 160 and loaded.stamps == 8, "Legacy completed balance")
    check(Case.Slot.clear(book.save_path), "No fallback for invalid fixture")
    f = FileAccess.open(book.save_path, FileAccess.WRITE)
    f.store_string('{"version":1,"stage":4,"evidence":0,"solved":7,"x":2500}')
    f.close()
    check(not loaded.restore(), "Corrupt progression")
    if not loaded.invalid_path.is_empty():
        DirAccess.remove_absolute(loaded.invalid_path)
    check(loaded.reset_case(), "Clear test save")
    loaded.free()
    book.free()
    if not failures:
        print("PASS restoration purchases, rewards, deduction, v1 and v2 saves, corruption")
    quit(failures)
