extends "res://tests/front_end.gd"
## Deliberately block staging files. This test owns its SceneTree and handles
## expected save_failed signals itself, unlike ordinary playthroughs.
var auto: String
var manual: String
var failed_writes := 0


func _initialize() -> void:
    play.call_deferred()


func put(path: String, value: String) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    check(file != null and file.store_string(value), "fixture " + path)
    file.close()


func deny(path: String, block: bool) -> void:
    var temp := path + ".tmp"
    var result := DirAccess.make_dir_absolute(temp) if block else DirAccess.remove_absolute(temp)
    check(result == OK, "change staging access")


func play() -> void:
    if DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return
    auto = folder.path_join("auto.json")
    manual = folder.path_join("manual_01.json")
    var future := '{"version":99}'
    var first := '{"version":1,"stage":1,"evidence":1,"solved":0,"x":750}'
    var old := folder.path_join(Journal.LEGACY)
    put(old,first)
    put(old + ".city","{stale")
    put(auto + ".bak",future)
    await boot()
    check(not menu.items.get_node("Continue").visible, "no downgrade to old city")
    await choose("New")
    check(menu.dialog.visible and not menu.get_node("Dialog/Page/Accept").visible, "no overwrite of a newer backup")
    await tap()
    check(not menu.game and FileAccess.get_file_as_string(auto+".bak")==future, "protection is not a confirmation")
    check(DirAccess.remove_absolute(auto + ".bak")==OK, "remove future fixture")
    root.focus_entered.emit()
    await frames(2)
    await choose("Load")
    check(menu.saves.entries[0].legacy and menu.saves.selected == 0, "stale district ignored on an unfinished case")
    check(not menu.saves.get_node("Playtime").visible, "legacy saves have no recorded duration")
    deny(auto,true)
    await tap()
    check(not menu.game and menu.dialog.visible and not FileAccess.file_exists(auto), "import must land before playing")
    await tap()
    deny(auto,false)
    await tap()
    await frames(30)
    sync_game()
    check(book.stage==Stage.CENSORED and book.evidence==1, "old evidence restored through menus")
    check(menu.journal.current.city.is_empty() and FileAccess.get_file_as_string(old)==first and
            FileAccess.get_file_as_string(old + ".city")=="{stale","never overwrite either source")
    menu.journal.failed.connect(func() -> void: failed_writes += 1)
    await tap(KEY_F10)
    await choose("Save")
    deny(manual,true)
    key(KEY_ENTER, true)
    key(KEY_ENTER, false)
    Input.flush_buffered_events()
    check(menu._writing != null, "writing when the close request arrives")
    root.close_requested.emit()
    await wait_for_manual()
    check(not menu._closing and menu.dialog.visible and paused and not FileAccess.file_exists(manual),
            "failed manual reported before closing")
    var written: Dictionary = JSON.parse_string(JSON.stringify(menu.journal.current, "", true, true))
    check("자동 저장" in menu.dialog.get_node("Page/Body").text and
            menu.journal.inspect(Journal.AUTO).state == written and written.first.evidence == book.evidence,
            "the error distinguishes a written automatic checkpoint from the missing manual copy")
    await tap()
    deny(manual,false)
    await tap()
    await wait_for_manual()
    check(not menu.dialog.visible and menu.journal.inspect(1).status==Journal.Status.READY,"retry manual")
    check(menu.saves.selected == 1 and menu.saves.cards[1].has_focus() and menu.saves.get_node("Delete").visible and
            menu.saves.entries[0].state == menu.saves.entries[1].state and
            menu.saves.entries[1].state == menu.journal.inspect(1).state, "refresh both cards and keep the written slot selected")
    var copy := FileAccess.get_sha256(manual)
    await tap(KEY_ESCAPE)
    check(menu.saves.entries.is_empty(), "closing Save releases all display copies")
    await tap(KEY_ESCAPE)
    await frames(130)
    var previous := FileAccess.get_sha256(auto)
    deny(auto,true)
    check(not game.checkpoint() and menu.get_node("Toast").visible and failed_writes==1,"one automatic failure notice")
    root.close_requested.emit()
    await frames(10)
    check(not menu._closing and paused and menu.dialog.visible and menu.get_node("Dialog/Page/Cancel").has_focus(),
            "window close stops on a failed write")
    await tap()
    check(paused and menu.game==game and not menu.dialog.visible, "keep unsaved session by default")
    check(app.get_node("Gamepad").is_processing_input(), "cancelled shutdown keeps controller input")
    await choose("Return")
    await accept()
    check(menu.dialog.visible and menu.game==game and menu.get_node("Dialog/Page/Cancel").has_focus(),
            "failed return cannot destroy the run")
    await tap(KEY_ESCAPE)
    check(failed_writes==3 and FileAccess.get_sha256(auto)==previous and FileAccess.get_sha256(manual)==copy,
            "disk full preserves both generations")
    deny(auto,false)
    await choose("Return")
    await accept()
    await frames(22)
    check(menu.page==Menu.Page.TITLE and menu.game==null and FileAccess.get_sha256(auto)!=previous, "retry after freeing storage")
    check(FileAccess.get_sha256(manual)==copy, "manual remains unchanged")
    var backup := FileAccess.get_sha256(auto+".bak")
    var before: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(auto+".bak"))
    put(auto,"{broken")
    await choose("Load")
    check(menu.saves.entries[0].status==Journal.Status.BACKUP and FileAccess.get_file_as_string(auto)=="{broken",
            "preview never repairs without permission")
    await tap()
    await frames(10)
    sync_game()
    check(book.evidence==1 and menu.journal.recovered and menu.get_node("Toast").visible, "announce recovery")
    check(menu.journal.inspect(0).state==before and FileAccess.get_sha256(auto+".bak")==backup,
            "restore from previous complete generation")
    await frames(96)
    await comparison_pause()
    deny(auto,true)
    root.close_requested.emit()
    await frames(12)
    check(menu.dialog.visible and not menu._closing, "explicit override required")
    print("Menu recovery · %d checks, %d failures" % [checks,failures])
    if failures:
        quit(1)
        return
    await accept()
    var deadline := Time.get_ticks_msec() + 2500
    while Time.get_ticks_msec() < deadline:
        OS.delay_msec(1)
        await process_frame
    push_error("Confirmed close without saving timed out")
    quit(1)


func comparison_pause() -> void:
    var first := {"version":1,"stage":6,"evidence":31,"solved":7,"x":4400}
    var town := {"version":1,"level":1,"zone":0,"flags":{"0:visited":true}}
    put(auto, JSON.stringify(menu.journal._make(first, town, 120, 100)))
    menu._start(0)
    await frames(32)
    var city = menu.game.city
    if not is_instance_valid(city):
        check(false, "city fixture")
        return
    city.growth._report()
    var report: Control = city.growth.games.get_node("Report")
    key(KEY_E, true)
    await frames(26)
    check(report.visible and report._state == report.State.CHOOSE, "report selection before pause")
    await tap(KEY_F10)
    key(KEY_E, false)
    await frames(3)
    await tap(KEY_E)
    check(not paused and report._state == report.State.READ and report._errors == 0,
            "releasing in the menu and confirming Continue never submits the report")
    await tap(KEY_ESCAPE)
    check(city.mode == city.Mode.FIELD, "cancel unsolved report after pause")
    var proof = city.growth.get_node("Proof")
    proof.begin(city, true)
    await preload("res://tests/pointer_input.gd").send(self, Vector2(650,296), MOUSE_BUTTON_RIGHT)
    check(menu.page == Menu.Page.PLAY and not paused and not proof.visible, "cancel only the comparison on right-click")
    proof.begin(city)
    check(paused and proof.visible, "comparison holds world")
    await tap(KEY_F10)
    check(paused and menu.page == Menu.Page.PAUSE and not proof.visible, "F10 takes over comparison")
    if proof.visible:
        proof.restore()
    if menu.page == Menu.Page.PAUSE:
        await tap(KEY_ESCAPE)
    check(not paused and menu.page == Menu.Page.PLAY, "F10 comparison release")
    proof.begin(city)
    menu.journal.seconds += 5
    deny(auto, true)
    root.close_requested.emit()
    await frames(4)
    check(menu.dialog.visible and menu.page == Menu.Page.PAUSE and not proof.visible,
            "failed close transfers paused comparison to the menu")
    if proof.visible:
        proof.restore()
    await tap(KEY_ESCAPE)
    check(paused and not menu.dialog.visible and menu.game.city == city, "failed close lets player keep playing")
    deny(auto, false)
    if menu.page == Menu.Page.PAUSE:
        await tap(KEY_ESCAPE)
    check(not paused and menu.game.checkpoint(), "retry after the comparison")
    menu.journal.seconds += 5


func _finalize() -> void:
    for path in [auto,manual]:
        if not path.is_empty() and DirAccess.dir_exists_absolute(path + ".tmp"):
            DirAccess.remove_absolute(path + ".tmp")
    super._finalize()
