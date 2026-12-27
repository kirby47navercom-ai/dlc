extends "res://tests/playthrough.gd"
## Input and desktop lifecycle at the shipping entry. Use disposable storage
## even when run alone from a developer profile.
const Application := preload("res://scenes/application.tscn")
const Menu := preload("res://interface/front/front.gd")
const Journal := preload("res://case/journal.gd")
var folder := "user://desktop_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var app: Node
var menu: Node
var prefs: Node
var shots := 0
var checks := 0
var failures := 0


func check(ok: bool, note: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        var focus := root.gui_get_focus_owner()
        printerr("FAIL ", note," frame ",Engine.get_process_frames()," focus ", focus.get_path() if focus else "-")


func boot() -> void:
    app = Application.instantiate()
    menu = app.get_node("Menu")
    menu.directory = folder
    prefs = app.get_node("Preferences")
    prefs.storage = folder.path_join("prefs.json")
    prefs.use_window = false
    prefs.system_language = "ko_KR"
    root.add_child(app)
    await frames(18)


func sync_game() -> void:
    game = menu.game
    book = game.book
    actor = game.hero


func capture(label: String) -> void:
    await frames(18)
    if evidence_dir.is_empty():
        return
    await RenderingServer.frame_post_draw
    check(root.get_texture().get_image().save_png(evidence_dir.path_join("front_" + label + ".png")) == OK, "capture " + label)
    shots += 1


func click(control: Control, x := 0.50) -> void:
    await frames(18)
    var at := control.get_global_rect().position + control.size * Vector2(x,0.5)
    var hover := InputEventMouseMotion.new()
    hover.position = at
    hover.relative = Vector2(10,0)
    root.push_input(hover,true)
    await frames(2)
    for down in [true,false]:
        var press := InputEventMouseButton.new()
        press.button_index = MOUSE_BUTTON_LEFT
        press.pressed = down
        press.position = at
        root.push_input(press,true)
        await frames(2)


func choose(command: String) -> void:
    var target: Button = menu.rail.get_node(command if command=="Notices" else "Items/"+command)
    for step in 9:
        if target.has_focus():
            await tap()
            return
        await tap(KEY_DOWN)
    check(false,"cannot select "+command)


func wait_for_manual() -> void:
    await _wait_for_save(false)


func wait_for_quick() -> void:
    await _wait_for_save(true)


func _wait_for_save(quick: bool) -> void:
    # Observe the UI's completion path. Reading the journal here would
    # join the worker synchronously and skip the behavior under test.
    var deadline := Time.get_ticks_msec() + 5000
    while (menu._quick if quick else menu._writing) and Time.get_ticks_msec() < deadline:
        await process_frame
    if (menu._quick if quick else menu._writing):
        check(false, "quick save did not finish" if quick else "manual save did not finish")


func accept() -> void:
    check(menu.dialog.visible and menu.get_node("Dialog/Page/Cancel").has_focus(),"cancel is the default")
    await tap(KEY_RIGHT)
    await tap()
    await wait_for_manual()


func menus() -> void:
    check(menu.page == Menu.Page.TITLE and menu.items.get_node("New").has_focus(), "first launch")
    check(not menu.game and not menu.items.get_node("Continue").visible, "no false continue")
    await capture("01_first")
    await choose("Notices")
    check("Godot" in menu.notices.get_node("Text").text,"engine text")
    for i in 5:
        await tap(KEY_S)
        await tap()
        check("OPEN FONT LICENSE" in menu.notices.get_node("Text").text.to_upper(),"font " + str(i))
    await tap(KEY_PAGEDOWN)
    await frames(3)
    check(menu.notices.get_node("Text").get_v_scroll_bar().value > 0, "page down")
    await capture("02_font")
    await tap(KEY_S)
    await tap()
    check(menu.notices.get_node("Text").text.length() > 10000,"bundled notices")
    await tap(KEY_ESCAPE)
    await choose("Controls")
    await capture("03_guide")
    var guide_name: Label = menu.controls.get_node("Common/Control0/Name")
    var guide_hint: Label = menu.controls.get_node("Hint")
    var original := guide_name.get_theme_font_size("font_size")
    var hint_point := guide_hint.get_theme_font_size("font_size")
    var practice_label: Label = menu.controls.get_node("Start/Action/Name")
    var button_point := practice_label.get_theme_font_size("font_size")
    var saved_step: int = prefs.values.type_size
    prefs.change("type_size",2,false)
    await frames(2)
    check(guide_name.get_theme_font_size("font_size") > original and guide_hint.get_theme_font_size("font_size") > hint_point,
            "larger text reaches command descriptions and the footer")
    check(practice_label.get_theme_font_size("font_size") > button_point, "practice caption grows with the controls")
    prefs.change("type_size",saved_step,false)
    check(guide_name.get_theme_font_size("font_size") == original, "controls restore the authored size")
    await tap(KEY_TAB)
    check(menu.controls.page == 1,"Tab to notebook keys")
    await capture("04_notes")
    await tap(KEY_D)
    check(menu.controls.page == 2, "next control category")
    await capture("05_keys")
    await tap(KEY_ESCAPE)
    await choose("Options")
    check(menu.options.visible and menu.options.page == 0, "settings")
    await capture("06_display")
    await tap(KEY_RIGHT)
    check(prefs.values.mode == 1,"borderless")
    await tap(KEY_DOWN)
    check(menu.options.get_node("Display/size").has_focus(),"select window size")
    check(menu.options.get_node("Display/mode").get_theme_stylebox("hover") !=
            menu.options.get_node("Display/size").get_theme_stylebox("focus"),
            "pointer and keyboard selection have distinct marks")
    await tap(KEY_F11)
    check(menu.options.get_node("Display/mode").has_focus(),"fullscreen retains a keyboard target")
    check(prefs.values.mode == 2 and menu.options.get_node("Display/size").disabled,"fullscreen disables window size")
    await tap(KEY_F11)
    check(prefs.values.mode == 1 and not menu.options.get_node("Display/size").disabled, "restore mode")
    await tap(KEY_TAB)
    await tap(KEY_LEFT)
    check(prefs.values.volume == 95, "keyboard volume step")
    var before_volume: float = menu.get_node("Postcard")._time
    await click(menu.options.get_node("Mixer/music/Level"), 0.46)
    check(menu.get_node("Postcard")._time > before_volume, "volume does not rewind the panorama")
    check(prefs.values.music in range(41,52), "click volume slider")
    await capture("07_mixer")
    await tap(KEY_TAB)
    await tap(KEY_S)
    await tap(KEY_D)
    check(prefs.values.motion == 1,"reduce motion")
    var run_option: Button = menu.options.get_node("Play/run_mode")
    await click(run_option.get_node("More"))
    check(run_option.has_focus() and prefs.values.run_mode == 1,"toggle run with the mouse")
    await tap(KEY_LEFT)
    check(prefs.values.run_mode == 0, "keyboard switches back to hold")
    await tap(KEY_RIGHT)
    await capture("08_play")
    await click(menu.options.get_node("Defaults"))
    await tap(KEY_ESCAPE)
    check(prefs.values.motion == 1 and not menu.dialog.visible,"cancel restore defaults")
    await tap()
    await accept()
    check(prefs.values == prefs.DEFAULTS, "restore defaults")
    await click(menu.folio.get_node("Back"))
    check(menu.page == Menu.Page.TITLE,"click close")


func walk_slots() -> void:
    # The wide automatic slot is closer to both first-row cards than the
    # opposite card. Horizontal keys must stay on the manual row.
    await tap(KEY_END)
    check(menu.saves.cards[6].has_focus(), "last available manual slot")
    await tap(KEY_HOME)
    if not menu.saves.writing:
        check(menu.saves.cards[0].has_focus(), "automatic slot is first when loading")
        await tap(KEY_DOWN)
    check(menu.saves.cards[1].has_focus(), "first manual slot, never write to automatic")
    for step in [[KEY_RIGHT,2],[KEY_LEFT,1],[KEY_S,3],[KEY_D,4],[KEY_DOWN,6],
            [KEY_A,5],[KEY_RIGHT,6],[KEY_UP,4],[KEY_LEFT,3],[KEY_W,1]]:
        await tap(step[0])
        check(menu.saves.cards[step[1]].has_focus() and menu.saves.selected==step[1],
                "manual navigation to " + str(step[1]))


func intro() -> void:
    await click(menu.items.get_node("New"))
    check(menu.page == Menu.Page.PLAY,"click new")
    sync_game()
    check(game.mode==Mode.TALK and game.hud._line_number==1,"opening untouched by menu click")
    await frames(22)
    await tap(KEY_ESCAPE)
    check(paused and menu.page == Menu.Page.PAUSE, "pause during dialogue")
    await choose("Save")
    check(menu.dialog.visible and not menu.get_node("Dialog/Page/Accept").visible, "cannot save unfinished line")
    await capture("09_wait")
    await tap()
    await tap(KEY_ESCAPE)
    check(not paused and game.hud._line_number==1,"dialogue stays put")
    await finish_lines()
    await frames(12)
    check(book.stage == Stage.NORMAL and game.mode==Mode.FIELD, "walk in prologue")
    await tap(KEY_TAB)
    await tap(KEY_ESCAPE)
    check(not paused and game.mode==Mode.FIELD,"inventory gets Esc first")
    await tap(KEY_SPACE)
    await tap(KEY_F10)
    var position: Vector2 = actor.position
    var time: float = menu.journal.seconds
    await frames(75)
    check(paused and position==actor.position and time==menu.journal.seconds,"freeze movement and playtime")
    check(not game.save_reason().is_empty(),"no midair manual")
    await tap(KEY_ESCAPE)
    await frames(75)
    await tap(KEY_ESCAPE)
    check(game.save_reason().is_empty(),"ground save")
    await choose("Save")
    check(menu.saves.selected==1 and menu.saves.writing, "first manual")
    await walk_slots()
    await tap()
    await wait_for_manual()
    check(menu.journal.inspect(1).state.first.stage==0,"save after first conversation")
    await tap()
    check(menu.dialog.visible,"overwrite asks")
    await tap(KEY_ESCAPE)
    await tap(KEY_ESCAPE)
    await tap(KEY_ESCAPE)
    check(not paused, "return from ledger")
    await go(930, false)
    await tap(KEY_SPACE)
    await go(alley_x("Capsule") - 30)
    await frames(32)
    await tap()
    check(game.mode == Mode.BUSY,"start censor")
    await tap(KEY_F10)
    var before: int = book.stage
    await frames(100)
    check(paused and book.stage == before and game.mode==Mode.BUSY,"pause the censor timer")
    await tap(KEY_F10)
    await frames(90)
    await finish_lines()
    await frames(12)
    check(book.stage == Stage.CENSORED, "lost all features")
    await tap(KEY_ESCAPE)
    check(paused and menu.page == Menu.Page.PAUSE,"Esc during first stripped stage")
    await capture("10_pause")
    await choose("Save")
    check(menu.saves.selected==2 and not menu.saves.cards[0].has_focus(),"another empty position")
    await tap()
    await wait_for_manual()
    check(menu.journal.inspect(2).state.first.stage == Stage.CENSORED,"second independent record")
    await frames(122)
    await capture("11_slots")
    await tap()
    await capture("12_overwrite")
    await accept()
    check(not menu.dialog.visible and menu.journal.inspect(2).status == Journal.Status.READY,"confirm overwrite")


func prologue_platform() -> void:
    await go(930, false)
    await tap(KEY_SPACE)
    await go(alley_x("Crate"))
    await frames(60)
    var saved: Vector2 = actor.position
    check(actor.is_on_floor() and saved.y < 620, "stand on the unmoved crate")
    actor.facing = -1
    await tap(KEY_TAB)
    check(game.mode == Mode.BAG and game.checkpoint(), "checkpoint while rereading the original letter")
    check(is_equal_approx(menu.journal.current.first.x, saved.x), "letter does not discard the walk")
    menu._start(0)
    await frames(28)
    sync_game()
    check(game.mode == Mode.FIELD and actor.is_on_floor() and actor.position.distance_to(saved) < 2,
            "prologue reload stands on the solid crate")
    check(actor.facing == -1 and actor.art.transform.x.x == -1, "alley reload keeps the detective facing left")
    await go(saved.x + 260)


func load_and_resume() -> void:
    await tap(KEY_ESCAPE)
    await choose("Load")
    check(menu.saves.selected==0 and not menu.saves.writing,"auto in load view")
    await tap(KEY_DOWN)
    check(menu.saves.selected==1,"down from automatic targets first manual")
    for i in range(3,7):
        var empty: Button = menu.saves.cards[i]
        check(empty.disabled and empty.focus_mode == Control.FOCUS_NONE, "empty load slot %d" % i)
        await click(empty)
        check(menu.saves.selected == 1 and not menu.dialog.visible, "empty slots cannot redirect a load")
    await tap(KEY_DOWN)
    check(menu.saves.selected == 1, "no records below this row")
    # Exercise all six destinations on a full grid as well.
    for i in range(3,7):
        check(menu.journal.store(i), "fill manual slot %d" % i)
    menu._refresh_load(1)
    await walk_slots()
    for i in range(3,7):
        check(menu.journal.erase(i), "release temporary slot %d" % i)
    menu._refresh_load(1)
    await tap()
    await tap(KEY_ESCAPE)
    check(menu.page==Menu.Page.LOAD and book.stage==Stage.CENSORED,"cancel load retains state")
    await tap()
    await accept()
    await frames(26)
    sync_game()
    check(not paused and book.stage==Stage.NORMAL and game.mode==Mode.FIELD,"rewind to prologue without duplicating intro")
    check(menu.journal.inspect(2).state.first.stage==Stage.CENSORED,"other manual untouched")
    await prologue_platform()
    root.focus_exited.emit()
    await frames(4)
    check(paused and AudioServer.is_bus_mute(0),"focus loss pauses and mutes")
    root.focus_entered.emit()
    await frames(4)
    check(paused and not AudioServer.is_bus_mute(0),"no automatic unpause")
    await choose("Return")
    await accept()
    await frames(24)
    check(not paused and not menu.game and menu.items.get_node("Continue").has_focus(), "return title")
    await capture("13_continue")
    await choose("New")
    await capture("14_restart")
    await tap()
    check(menu.page==Menu.Page.TITLE and menu.journal.inspect(0).state.first.stage==0,"cancel new game")
    await choose("Load")
    await click(menu.saves.cards[2])
    await accept()
    await frames(28)
    sync_game()
    check(book.stage == Stage.CENSORED and game.mode==Mode.FIELD,"manual town access from title")
    await tap(KEY_ESCAPE)
    await choose("Options")
    await tap(KEY_TAB)
    await tap(KEY_LEFT)
    await tap(KEY_ESCAPE)
    await choose("Return")
    await accept()
    await frames(25)
    menu.get_node("Postcard/Score").stop()
    app.free()
    await frames(10)
    await boot()
    check(prefs.values.volume==95,"preferences independent of progress")
    await tap()
    await frames(25)
    sync_game()
    check(book.stage==Stage.CENSORED and game.mode==Mode.FIELD,"direct continue after process-style restart")
    await tap(KEY_ESCAPE)
    await choose("Load")
    await tap(KEY_DOWN)
    await tap(KEY_DELETE)
    var cancel := menu.get_node("Dialog/Page/Cancel")
    var accept_button := menu.get_node("Dialog/Page/Accept")
    await tap(KEY_LEFT)
    check(cancel.has_focus(), "left at cancel cannot arm deletion")
    var repeat_key := InputEventKey.new()
    repeat_key.physical_keycode = KEY_RIGHT
    repeat_key.pressed = true
    repeat_key.echo = true
    root.push_input(repeat_key, true)
    check(cancel.has_focus(), "a held direction cannot arm a newly opened dialog")
    await tap(KEY_D)
    await tap(KEY_RIGHT)
    check(accept_button.has_focus(), "repeated right stays on the right")
    await tap(KEY_A)
    check(cancel.has_focus(), "left returns to cancel")
    await tap(KEY_ESCAPE)
    check(not menu.journal.inspect(1).state.is_empty(),"cancel erase")
    await tap(KEY_DELETE)
    await accept()
    check(menu.journal.inspect(1).status==Journal.Status.EMPTY and not menu.journal.inspect(2).state.is_empty(),"erase selected only")
    await tap(KEY_ESCAPE)
    await choose("Quit")
    check(menu.dialog.visible,"confirm quit")
    await tap(KEY_ESCAPE)
    check(paused and not menu.dialog.visible,"cancel quit")
    await tap(KEY_ESCAPE)


func play() -> void:
    if DirAccess.make_dir_absolute(folder)!=OK:
        quit(1)
        return
    await boot()
    await menus()
    await intro()
    await load_and_resume()
    print("Desktop · %d checks, %d captures, %d failures" % [checks,shots,failures])
    await close_desktop()


func close_desktop() -> void:
    # Use the shipping close path so the music thread can release playback.
    if failures:
        quit(1)
        return
    root.close_requested.emit()
    var deadline := Time.get_ticks_msec() + 2500
    while Time.get_ticks_msec() < deadline:
        OS.delay_msec(1)
        await process_frame
    push_error("Window did not close")
    quit(1)


func _finalize() -> void:
    if DirAccess.dir_exists_absolute(folder):
        for name in DirAccess.get_files_at(folder):
            DirAccess.remove_absolute(folder.path_join(name))
        DirAccess.remove_absolute(folder)
