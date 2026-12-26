extends SceneTree
## Unlike the campaign drivers this test must not preload the game scene.
## A cold boot must still accept input and never write on a cancelled start.
var folder := "user://cold_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var app: Node
var menu: Node
var failures := 0
var frames := 0


func _initialize() -> void:
    run.call_deferred()


func key(code: int) -> void:
    for down in [true,false]:
        var input := InputEventKey.new()
        input.physical_keycode = code
        input.keycode = code
        input.pressed = down
        Input.parse_input_event(input)
        Input.flush_buffered_events()


func check(value: bool, message: String) -> void:
    if not value:
        failures += 1
        printerr("FAIL ", message)


func early_practice(arrival: Node) -> void:
    key(KEY_DOWN)
    key(KEY_ENTER)
    check(menu.page == menu.Page.GUIDE, "controls available before the first decode")
    key(KEY_ENTER)
    var wait := menu.get_node("Transit")
    check(wait.visible and wait.get_node("Card/Caption").text == "조작 연습" and
            not menu.controls.practice.visible, "practice uses the cancellable loading card")
    key(KEY_ESCAPE)
    check(not wait.visible and menu.page == menu.Page.GUIDE and not menu.game, "cancel only the exercise")
    key(KEY_ENTER)
    var deadline := Time.get_ticks_msec() + 15000
    while not menu.controls.practice.visible and Time.get_ticks_msec() < deadline:
        OS.delay_msec(1)
        await process_frame
    check(not wait.visible and not arrival.done and menu.controls.practice.nora.is_playing(),
            "animated tutorial available while the campaign is still loading")
    check(not menu.game and not FileAccess.file_exists(menu.journal.path(0)), "practice creates no investigation")
    key(KEY_ESCAPE)
    key(KEY_ESCAPE)
    key(KEY_UP)
    check(menu.items.get_node("Options").has_focus(), "leave practice and return to the title")


func launch(prepare := Callable()) -> bool:
    if DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return false
    if prepare.is_valid():
        prepare.call()
    var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
    app = scene.instantiate()
    menu = app.get_node("Menu")
    menu.directory = folder
    var config := app.get_node("Preferences")
    config.storage = folder.path_join("preferences.json")
    config.use_window = false
    root.add_child(app)
    return true


func run() -> void:
    if not launch():
        return
    var arrival := menu.get_node("Arrival")
    check(not ResourceLoader.has_cached("res://casework/files.tres")
            and not ResourceLoader.has_cached("res://art/inquiry/rooms/platform.webp")
            and not ResourceLoader.has_cached("res://art/mechanisms/doors.webp")
            and not ResourceLoader.has_cached("res://art/story/doorstep0.webp"),
            "reading district names on the title should not decode the investigation reels")
    var calibration: SubViewport = app.get_node("OpticalCheck")
    check(calibration.gui_disable_input and calibration.size==Vector2i(3,3),"no visible or interactive lens preview")
    var start := Time.get_ticks_msec()
    key(KEY_ENTER)
    check(menu.get_node("Transit").visible and not menu.game,"start awaits resources")
    key(KEY_ESCAPE)
    check(not menu.get_node("Transit").visible and not menu.game, "cancel start")
    check(not FileAccess.file_exists(menu.journal.path(0)), "no change to disk")
    var load_button: Button = menu.items.get_node("Load")
    check(load_button.disabled and load_button.focus_mode == Control.FOCUS_NONE, "no empty load option")
    key(KEY_DOWN)
    check(menu.items.get_node("Options").has_focus(), "skip disabled load")
    await early_practice(arrival)
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
    check(calibration.render_target_update_mode==SubViewport.UPDATE_DISABLED, "no continuing optical pass")
    key(KEY_ENTER)
    check(menu.options.visible and menu.page == menu.Page.OPTIONS,"open options while preparing")
    key(KEY_ESCAPE)
    key(KEY_UP)
    key(KEY_ENTER)
    check(menu.get_node("Transit").visible and menu.get_node("Transit/Card/Caption").text != "조작 연습",
            "restart while loading with the correct label")
    root.focus_exited.emit()
    var last := Time.get_ticks_msec()
    var longest := 0
    while not arrival.done and Time.get_ticks_msec() - start < 45000:
        # Fixed-step tests can otherwise consume every queued frame in less
        # time than the decoder takes to read a single large texture.
        OS.delay_msec(1)
        await process_frame
        var now := Time.get_ticks_msec()
        if not arrival.done:
            longest = maxi(longest, now-last)
        last = now
        frames += 1
    check(arrival.done and frames > 1 and menu.game != null, "finish in background")
    check(ResourceLoader.has_cached("res://casework/files.tres"), "evidence pages ready before entering the field")
    if menu.game:
        var seconds: float = menu.journal.seconds
        for i in 8:
            await process_frame
        check(paused and menu.page == menu.Page.PAUSE and menu.journal.seconds == seconds,
                "loading in an inactive window honors auto-pause")
        root.focus_entered.emit()
        key(KEY_ESCAPE)
        check(menu.game.hud._line_number == 1 and menu.page == menu.Page.PLAY, "enter once, first line intact")
        check(menu.journal.inspect(0).state.get("opening",false), "prologue committed")
        check(menu.session.get_child_count() == 1, "single scene")
    print("Cold title · ",frames," frames, ",Time.get_ticks_msec()-start,
            " ms, longest loading frame ",longest," ms, ",failures," failures")
    if failures:
        quit(1)
        return
    for i in 10:
        await process_frame
    root.close_requested.emit()
    var timeout := Time.get_ticks_msec() + 3000
    while Time.get_ticks_msec() < timeout:
        OS.delay_msec(1)
        await process_frame
    push_error("Normal close timed out")
    quit(1)


func _finalize() -> void:
    if DirAccess.dir_exists_absolute(folder):
        for name in DirAccess.get_files_at(folder):
            DirAccess.remove_absolute(folder.path_join(name))
        DirAccess.remove_absolute(folder)
