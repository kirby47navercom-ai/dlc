extends SceneTree
## A real compatibility renderer on the hidden desktop. Never resize the editor.
const Entry := preload("res://scenes/application.tscn")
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
    for i in range(largest + 1):
        prefs.change("size",i)
        await settle()
        var expected: Vector2i = prefs.SIZES[i]
        check(root.size == expected or (i == 0 and root.size.x < expected.x),"window preset %d" % i)
    prefs.change("mode",1)
    await settle()
    var before := root.size
    check(root.borderless and root.mode == Window.MODE_WINDOWED,"borderless")
    await toggle()
    var full := root.size
    check(root.mode == Window.MODE_FULLSCREEN,"full")
    await toggle()
    check(root.mode == Window.MODE_WINDOWED and root.borderless and root.size==before,"back to previous size and mode")
    prefs.change("sync",0)
    check(DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED,"disable sync")
    prefs.reset_defaults()
    await settle()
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
