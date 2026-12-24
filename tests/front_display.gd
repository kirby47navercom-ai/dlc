extends SceneTree
## A real compatibility renderer on the hidden desktop. Never resize the editor.
const Entry := preload("res://scenes/application.tscn")
const Menu := preload("res://interface/front/front.gd")
var folder := "user://display_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var app: Node
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL ",message)


func settle() -> void:
    for i in 8:
        await process_frame
    await RenderingServer.frame_post_draw
    check(root.get_visible_rect().size == Vector2(1600,900), "logical size")
    check(root.get_texture().get_image().get_size() == Vector2i(1600,900), "render target")


func toggle() -> void:
    for down in [true,false]:
        var key := InputEventKey.new()
        key.physical_keycode = KEY_F11
        key.keycode = KEY_F11
        key.pressed = down
        Input.parse_input_event(key)
        Input.flush_buffered_events()
    await settle()


func click_window(target: Control) -> void:
    # Feed window pixels through the engine, including letterboxing. A local
    # viewport push would hide errors in the window-to-canvas conversion.
    var center := target.get_global_transform_with_canvas() * (target.size * 0.5)
    var scale := minf(root.size.x / 1600.0, root.size.y / 900.0)
    var margin := (Vector2(root.size) - Vector2(1600,900) * scale) * 0.5
    var point := (margin + center * scale).round()
    var motion := InputEventMouseMotion.new()
    motion.position = point
    motion.relative = Vector2(24,18)
    Input.parse_input_event(motion)
    Input.flush_buffered_events()
    await process_frame
    for pressed in [true,false]:
        var event := InputEventMouseButton.new()
        event.position = point
        event.button_index = MOUSE_BUTTON_LEFT
        event.pressed = pressed
        Input.parse_input_event(event)
        Input.flush_buffered_events()
        await process_frame
    for i in 22:
        await process_frame


func guide() -> void:
    var menu := app.get_node("Menu")
    var size := str(root.size)
    await click_window(menu.items.get_node("Controls"))
    check(menu.page == Menu.Page.GUIDE, "guide " + size)
    if menu.page != Menu.Page.GUIDE:
        return
    await click_window(menu.controls.get_node("Start"))
    # A cold start can still be decoding the practice actor. Only wait for
    # this click's loading card, never for a missing click or an error dialog.
    var deadline := Time.get_ticks_msec() + 15000
    while menu._requested == Menu.WAIT_FOR_PRACTICE and menu.get_node("Transit").visible \
            and Time.get_ticks_msec() < deadline:
        OS.delay_msec(1)
        await process_frame
    check(menu.controls.practice.visible and not menu.get_node("Transit").visible, "practice " + size)
    if not menu.controls.practice.visible:
        return
    await click_window(menu.controls.get_node("Practice/Next"))
    check(menu.controls.practice.step == 1, "next exercise " + size)
    await click_window(menu.get_node("Folio/Back"))
    check(not menu.controls.practice.visible and menu.page == Menu.Page.GUIDE, "back one step " + size)
    await click_window(menu.get_node("Folio/Back"))
    check(menu.page == Menu.Page.TITLE, "return to title " + size)


func run() -> void:
    if DisplayServer.get_name() == "headless" or DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return
    app = Entry.instantiate()
    app.get_node("Menu").directory = folder
    var prefs := app.get_node("Preferences")
    prefs.storage = folder.path_join("options.json")
    root.add_child(app)
    await settle()
    var largest: int = prefs.largest_size(0)
    for i in 26:
        await process_frame
    for size in [Vector2i(1183,769),Vector2i(1340,621),Vector2i(1024,768)]:
        root.size = size
        await settle()
        await guide()
    for i in range(largest + 1):
        prefs.change("size",i)
        await settle()
        var expected: Vector2i = prefs.SIZES[i]
        check(root.size == expected or (i == 0 and root.size.x < expected.x),"window preset %d" % i)
        await guide()
    # A choice made on a larger monitor survives a session on this one.
    if largest < prefs.SIZES.size() - 1:
        prefs.values.size = prefs.SIZES.size() - 1
        prefs._display()
        check(prefs.values.size == prefs.SIZES.size() - 1 and prefs.shown_size() == largest,"keep the larger choice")
        prefs.change("size",largest)
    prefs.change("mode",1)
    await settle()
    var before := root.size
    check(root.borderless and root.mode == Window.MODE_WINDOWED,"borderless")
    await guide()
    await toggle()
    var full := root.size
    check(root.mode == Window.MODE_FULLSCREEN,"full")
    await guide()
    await toggle()
    check(root.mode == Window.MODE_WINDOWED and root.borderless and root.size==before,"back to previous size and mode")
    prefs.change("sync",0)
    check(DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED,"disable sync")
    var initial_cap := Engine.max_fps
    var physics := Engine.physics_ticks_per_second
    prefs.change("frame_limit",prefs.FRAME_RATES.find(60))
    await settle()
    check(Engine.max_fps == (mini(60,initial_cap) if initial_cap else 60), "apply the cap in a real window")
    check(DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED,"cap leaves sync alone")
    prefs.reset_defaults()
    await settle()
    check(Engine.max_fps == initial_cap and Engine.physics_ticks_per_second == physics,"restore cap and physics")
    check(not root.borderless and root.mode == Window.MODE_WINDOWED,"reset display")
    check(DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_ENABLED,"restore sync")
    print("Desktop display · ",largest+1," sizes, ",full," fullscreen, ",failures," failures")
    if failures:
        quit(1)
        return
    root.close_requested.emit()
    var deadline := Time.get_ticks_msec() + 3000
    while Time.get_ticks_msec() < deadline:
        OS.delay_msec(1)
        await process_frame
    push_error("Close during load timed out")
    quit(1)


func _finalize() -> void:
    if DirAccess.dir_exists_absolute(folder):
        for name in DirAccess.get_files_at(folder):
            DirAccess.remove_absolute(folder.path_join(name))
        DirAccess.remove_absolute(folder)
