extends SceneTree
## godot --headless --fixed-fps 60 --script res://tests/save_recovery.gd
## Every scene and fixture receives a private path before entering the tree.

const Book := preload("res://case/investigation.gd")
const City := preload("res://city/record.gd")
const Main := preload("res://scenes/main.tscn")
const Slot := preload("res://case/save_slot.gd")

var folder := "user://backup_test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var path := folder.path_join("first.json")
var book := Book.new()
var city := City.new()
var failures := 0
var errors := 0
var checks := 0


func _initialize() -> void:
    if DirAccess.make_dir_absolute(folder) != OK:
        printerr("FAIL creating a private test directory")
        quit(1)
        return
    book.save_path = path
    city.save_path = path + ".city"
    book.save_failed.connect(func(): errors += 1)
    city.save_failed.connect(func(): errors += 1)
    _run.call_deferred()


func _run() -> void:
    for test in [_first, _town, _failed_write, _unsupported, _restart, _airborne, _activities]:
        _check(await test.call() == true, str(test) + " did not finish")
    book.free()
    city.free()
    for name in DirAccess.get_files_at(folder):
        _check(DirAccess.remove_absolute(folder.path_join(name)) == OK, "cleanup " + name)
    _check(DirAccess.remove_absolute(folder) == OK, "remove private directory")
    print("Save recovery: %d checks, %d failures" % [checks, failures])
    quit(1 if failures else 0)


func _check(ok: bool, note: String) -> void:
    checks += 1
    if not ok:
        printerr("FAIL ", note)
        failures += 1


func _write(target: String, text: String) -> void:
    var file := FileAccess.open(target, FileAccess.WRITE)
    _check(file != null and file.store_string(text), "write test fixture")
    file.close()


func _first() -> bool:
    var old := '{"version":1,"stage":1,"evidence":3,"solved":0,"x":1234}'
    _write(path, old)
    _check(book.restore() and not book.restored_from_backup, "v1 first")
    _check(book.growth.purchase("MOV_BASE"), "legacy balance")
    book.sync()
    _check(book.save_at(1870.5), "upgrade first to v2")
    _check(FileAccess.get_file_as_string(path + ".bak") == old, "preserve unmodified v1")
    _write(path, '{"version":2,"stage":')
    _check(book.restore() and book.restored_from_backup, "first backup")
    _check(FileAccess.get_file_as_string(book.invalid_path) == '{"version":2,"stage":', "retain damaged first")
    _check(FileAccess.get_file_as_string(path) == old, "primary healed")
    _check(book.stamps == 6 and book.xp == 45 and book.resume_x == 1234, "no mixed v1/v2 state")
    _check(book.restore() and not book.restored_from_backup and not book.collect(1), "recovery once only")
    _check(book.stamps == 6 and book.xp == 45, "no duplicate badge")
    _check(book.save_at(2384.5) and book.save_at(3300), "consecutive v2 checkpoints")
    _check(book.save_at(3300), "duplicate checkpoint")
    var edited: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
    edited.evidence = 1.5
    _write(path, JSON.stringify(edited))
    _check(book.restore() and book.restored_from_backup and book.resume_x == 2384.5,
            "reject fractional flags and keep previous distinct checkpoint")
    return true


func _town() -> bool:
    var target := city.save_path
    var legacy := '{"version":1,"level":1,"zone":0,"flags":{"0:delivery":true}}'
    _write(target, legacy)
    _check(city.restore() and city.stamps() == 11 and not city.mark("0:delivery"), "v1 city")
    city.growth.settings = {"pixel":3, "dusk":true, "skip":true}
    city.growth.tuning_levels.OC_SPEED = 3
    city.growth.reward("mail")
    city.growth.reward("patrol")
    city.growth.runs.question = 4
    city.growth.runs.mistakes = 1
    city.growth.runs.oc_cd = 53.5
    city.growth.tick(10.0)
    var stamps := city.stamps()
    _check(city.save_game(), "upgrade city to v2")
    var saved := FileAccess.get_file_as_string(target)
    _check(FileAccess.get_file_as_string(target + ".bak") == legacy, "legacy city backup")
    _check(city.mark("1:diary") and city.save_game(), "rare checkpoint")
    var broken: Dictionary = JSON.parse_string(saved)
    broken.growth.runs.question = 500
    _write(target, JSON.stringify(broken))
    _check(city.restore() and city.restored_from_backup and not city.invalid_path.is_empty(), "invalid report")
    _check(city.stamps() == stamps and city.count_rare() == 1 and not city.mark("0:delivery"), "restore entire economy")
    _check(city.growth.settings.dusk and city.growth.settings.skip and city.growth.settings.pixel == 3, "settings")
    _check(city.growth.tune("OC_SPEED") == 3 and city.growth.entry("OC_SPEED").cost == 14, "tuning")
    var runs := city.growth.runs
    _check(runs.mail_cd == 50 and runs.oc_cd == 43.5 and runs.route == 1, "cooldowns and next delivery")
    _check(runs.question == 4 and runs.mistakes == 1 and city.growth.current_chain() == 2, "report and chain")
    _check(city.mark("1:diary") and not city.mark("1:diary") and city.stamps() == stamps + 1, "one reward on replay")
    _check(city.save_game() and FileAccess.get_file_as_string(target + ".bak") == saved, "archive remains valid")
    _check(DirAccess.remove_absolute(target) == OK, "simulate interrupted replace")
    _write(target + ".tmp", legacy)
    _check(city.restore() and city.restored_from_backup and city.stamps() == stamps, "ignore uncommitted temp")
    _check(FileAccess.get_file_as_string(target) == saved, "city backup promoted")
    return true


func _failed_write() -> bool:
    var before := FileAccess.get_file_as_string(path)
    var old_x := book.resume_x
    var signals := errors
    _check(DirAccess.make_dir_absolute(path + ".tmp") == OK, "obstruct temp")
    _check(not book.save_at(4020) and errors == signals + 1, "write failure surfaced")
    _check(DirAccess.remove_absolute(path + ".tmp") == OK, "release temp")
    _check(book.resume_x == old_x and FileAccess.get_file_as_string(path) == before, "old checkpoint unchanged")
    _check(book.save_at(4020) and not book.save_blocked, "retry")
    before = FileAccess.get_file_as_string(path)
    var backup := FileAccess.get_file_as_string(path + ".bak")
    _check(DirAccess.make_dir_absolute(path + ".bak.tmp") == OK, "obstruct rotation")
    _check(not book.save_at(4200) and errors == signals + 2, "abort on failed rotation")
    _check(DirAccess.remove_absolute(path + ".bak.tmp") == OK, "release backup")
    _check(FileAccess.get_file_as_string(path) == before and FileAccess.get_file_as_string(path + ".bak") == backup,
            "failed backup keeps both checkpoints")
    _check(not FileAccess.file_exists(path + ".tmp") and book.restore() and book.resume_x == 4020, "retry after failure")
    var target := city.save_path
    _write(target, "bad")
    _check(city.save_game() and not city.invalid_path.is_empty(), "archive corruption before autosave")
    _check(FileAccess.get_file_as_string(city.invalid_path) == "bad", "damaged city preserved")
    _check(city.restore() and not city.restored_from_backup, "valid current checkpoint preferred")
    return true


func _unsupported() -> bool:
    var future := '{"version":3,"new_data":"leave intact"}'
    _write(path, future)
    var signals := errors
    _check(not book.restore() and book.save_blocked and not book.restored_from_backup, "refuse newer save")
    _check(not book.save_at(1555) and errors == signals + 1, "protect future version")
    _check(FileAccess.get_file_as_string(path) == future, "newer save untouched")
    _write(path, "{")
    _write(path + ".bak", future)
    _check(not book.restore() and book.save_blocked and book.invalid_path.is_empty(), "check backup before archiving")
    _check(not book.save_at(1555) and FileAccess.get_file_as_string(path) == "{"
            and FileAccess.get_file_as_string(path + ".bak") == future, "protected pair remains intact")
    _write(path, "")
    _write(path + ".bak", "{")
    _check(not book.restore() and not book.save_blocked, "neither checkpoint valid")
    _check(not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".bak"), "invalid files archived")
    return true


func _restart() -> bool:
    book.stage = Book.Stage.CENSORED
    _check(book.save_at(1600) and book.save_at(1600), "repeat first checkpoint")
    _check(FileAccess.file_exists(path + ".bak"), "rebuild missing backup")
    _check(DirAccess.make_dir_absolute(city.save_path + ".bak.tmp") == OK, "obstruct reset")
    _check(not book.reset_case() and book.stage == Book.Stage.CENSORED, "failed reset keeps live progress")
    _check(FileAccess.file_exists(path) and FileAccess.file_exists(city.save_path), "both primaries kept")
    _check(DirAccess.remove_absolute(city.save_path + ".bak.tmp") == OK, "release reset")
    for base in [path, city.save_path]:
        for suffix in [".tmp", ".bak.tmp"]:
            _write(base + suffix, "partial")
    _check(book.reset_case() and book.stage == Book.Stage.NORMAL and book.xp == 0, "new game")
    for base in [path, city.save_path]:
        for suffix in ["", ".tmp", ".bak", ".bak.tmp"]:
            _check(not FileAccess.file_exists(base + suffix), "remove " + base + suffix)
    _check(not book.restore() and not city.restore(), "old progress cannot reappear")
    return true


func _scene() -> Node:
    var app := Main.instantiate()
    app.get_node("Investigation").save_path = path
    root.add_child(app)
    return app


func _frames(n: int) -> void:
    for i in n:
        await physics_frame


func _airborne() -> bool:
    book.stage = Book.Stage.CENSORED
    _check(book.collect(1) and book.collect(2) and book.growth.purchase("MOV_BASE"), "jump unlocked")
    book.sync()
    _check(book.save_at(1000), "jump origin")
    var app := _scene()
    await _frames(4)
    app._field()
    Input.action_press("left")
    Input.action_press("jump")
    await _frames(35)
    Input.action_release("jump")
    Input.action_release("left")
    var pos: Vector2 = app.hero.position
    _check(not app.hero.is_on_floor() and pos.y < 606 and absf(pos.x - 849) < 25, "save while jumping over crate " + str(pos))
    app.save_now()
    app.queue_free()
    await _frames(5)
    app = _scene()
    await _frames(10)
    _check(app.mode == app.Mode.RESUME and app.hero.is_on_floor(), "resume grounded")
    _check(absf(app.hero.position.x - pos.x) < 1 and absf(app.hero.position.y - 606) < 2,
            "land above solid crate at saved X, got " + str(app.hero.position))
    app._field()
    Input.action_press("right")
    await _frames(46)
    Input.action_release("right")
    _check(app.hero.position.x > 1010, "can leave restored platform")
    app.queue_free()
    await _frames(6)
    return true


func _campaign() -> Node:
    var game := preload("res://city/campaign.tscn").instantiate()
    game.save_path = city.save_path
    root.add_child(game)
    return game


func _interrupt(game: Node) -> Node:
    # No Escape, close handler or manual save. Read only the last checkpoint.
    game.music.stop_all()
    game.queue_free()
    await _frames(6)
    return _campaign()


func _activities() -> bool:
    var game := _campaign()
    game._field()
    _check(game.state.purchase("SYS_INTER"), "report requirement")
    game.state.badge("ACH_PRESS")
    var stamps: int = game.state.stamps
    game.growth._report()
    var report: Control = game.get_node("Growth/Challenges/Report")
    var question: int = game.state.runs.question
    report.handle_key(KEY_E, true)
    await _frames(24)
    if report._cursor == report._answer:
        report.handle_key(KEY_D, true)
    report.handle_key(KEY_E, false)
    _check(game.growth.games.visible and game.state.runs.get("mistakes") == 1, "error while report open")
    game = await _interrupt(game)
    _check(game.mode == game.Mode.FIELD and not game.growth.games.visible, "no input lock after report")
    _check(game.state.runs.question == question and game.state.runs.get("mistakes") == 1, "error survives forced exit")
    _check(game.state.stamps == stamps, "no unfinished report payout")
    game.growth._report()
    report = game.get_node("Growth/Challenges/Report")
    report.handle_key(KEY_E, true)
    await _frames(24)
    for i in 4:
        if report._cursor == report._answer:
            break
        report.handle_key(KEY_D, true)
    report.handle_key(KEY_E, false)
    _check(report.get_node("Explanation").visible and game.state.stamps > stamps,
            "file the correct response before leaving the explanation")
    stamps = game.state.stamps
    var earned: int = game.state.xp
    game = await _interrupt(game)
    _check(game.state.runs.question == -1 and game.state.runs.mistakes == 0 and game.state.has_report(question)
            and game.state.stamps == stamps and game.state.xp == earned, "forced exit keeps a solved report and payout")
    await game.growth._deliver()
    _check(game.zone == 0 and game.growth._mail > 0, "delivery in progress")
    game = await _interrupt(game)
    _check(game.zone == 0 and game.mode == game.Mode.TALK and game.growth._mail == 0, "delivery timer reset, first arrival still to be read")
    game._field()
    _check(game.state.stamps == stamps and game.state.runs.get("route",0) == 0, "no unpaid route advance")
    game.state.runs.sweep_cd = 9.0
    game.growth.salvage.catch_left = 1.0
    game.save_now()
    game.growth.overclock()
    _check(game.growth.games.visible, "overclock in progress")
    game = await _interrupt(game)
    _check(game.mode == game.Mode.FIELD and not game.growth.games.visible, "overclock timer reset")
    _check(game.growth.salvage.catch_left == 0 and game.state.runs.sweep_cd == 9, "owl bonus expired, cooldown retained")
    _check(game.state.stamps == stamps and game.state.runs.get("oc_cd",0) == 0, "no unfinished overclock payout")
    game.music.stop_all()
    game.queue_free()
    await _frames(8)
    return true
