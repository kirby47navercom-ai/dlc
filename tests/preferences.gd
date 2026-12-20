extends SceneTree

const Options := preload("res://interface/front/preferences.gd")
var folder := "user://options_test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var checks := 0
var failures := 0


func check(value: bool, message: String) -> void:
    checks += 1
    if not value:
        failures += 1
        printerr("FAIL ", message)


func _initialize() -> void:
    _run.call_deferred()


func make_options() -> Node:
    var options := Options.new()
    options.storage = folder.path_join("options.json")
    options.use_window = false
    root.add_child(options)
    return options


func focus_rates(options: Node) -> void:
    var original := Engine.max_fps
    var ticks := Engine.physics_ticks_per_second
    options.use_window = true
    for cap: int in [0, 20, 144]:
        Engine.max_fps = cap
        options.focus(false)
        options.focus(false)
        check(Engine.max_fps == (20 if cap == 20 else options.background_fps), "only lower high background rates")
        options.focus(true)
        check(Engine.max_fps == cap, "multiple focus events preserve the previous cap")
    options.change("focus_pause", 0, false)
    options.focus(false)
    check(Engine.max_fps == 144, "unpaused play retains the selected frame limit")
    options.change("focus_pause", 1, false)
    check(Engine.max_fps == options.background_fps, "idle limit follows auto-pause")
    options.focus(true)
    check(Engine.physics_ticks_per_second == ticks, "physics clock untouched")
    options.use_window = false
    Engine.max_fps = original


func _run() -> void:
    if DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return
    var options := make_options()
    var game := preload("res://scenes/main.tscn").instantiate()
    game.get_node("Investigation").save_path = folder.path_join("isolated.json")
    root.add_child(game)
    await process_frame
    check(options.values == Options.DEFAULTS, "default settings")
    focus_rates(options)
    var music := AudioServer.get_bus_index("Music")
    var effects := AudioServer.get_bus_index("Effects")
    check(music > 0 and effects > 0 and effects != music, "audio bus layout")
    check(game.get_node("Sound/Station").bus == &"Music" and game.get_node("Sound/Step").bus == &"Effects", "first street buses")
    options.change("music", 27)
    options.change("effects", 0)
    check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(music)), 0.27) and not AudioServer.is_bus_mute(music), "music gain")
    check(AudioServer.is_bus_mute(effects) and not AudioServer.is_bus_mute(0), "mute effects only")
    options.focus(false)
    check(AudioServer.is_bus_mute(0), "focus mute")
    options.focus(true)
    check(not AudioServer.is_bus_mute(0) and AudioServer.is_bus_mute(effects), "restore after focus")
    options.change("mode", 1)
    options.toggle_fullscreen()
    check(options.values.mode == 2, "fullscreen")
    options.toggle_fullscreen()
    check(options.values.mode == 1, "return to borderless")
    options.change("pace", 1)
    options.change("motion", 1)
    check(not game.hud.motion.enabled, "reduce movement")
    var press := InputEventKey.new()
    press.pressed = true
    press.keycode = KEY_ENTER
    game._input(press)
    var text: RichTextLabel = game.hud.get_node("Screen/Talk/Body")
    var line: String = game.hud._spoken
    check(text.visible_characters == 1, "timed dialogue")
    game._input(press)
    check(text.visible_ratio == 1.0 and game.hud._spoken == line, "show full line without advancing")
    game._input(press)
    check(game.hud._spoken != line and text.visible_characters == 1, "advance once")
    options.change("pace", 0)
    check(text.visible_ratio == 1.0, "instant option")
    options.change("volume", 42, false)
    check(options.flush(), "flush slider")
    var saved: Dictionary = options.values.duplicate()
    for player in game.find_children("*", "AudioStreamPlayer", true, false):
        check(player.bus != &"Master", "unrouted " + str(player.name))
        player.stop()
    game.free()
    options.free()
    options = make_options()
    check(options.values == saved, "persistent settings")
    options.toggle_fullscreen()
    options.free()
    options = make_options()
    check(options.values.mode == 2 and options.values.windowed == 1, "fullscreen remembers borderless across boots")
    options.toggle_fullscreen()
    check(options.values == saved, "fullscreen restores previous window style after relaunch")
    options.reset_defaults()
    check(options.values == Options.DEFAULTS and not AudioServer.is_bus_mute(effects), "reset")
    var path: String = options.storage
    for bad in ["2", [2], {"value":2}]:
        check(options._decode({"version":bad, "options":{}}).is_empty(),
                "non-numeric settings version is a damaged record")
    options.free()
    var file := FileAccess.open(path, FileAccess.WRITE)
    file.store_string('{"version":2,"options":{"mode":99}}')
    file.close()
    options = make_options()
    check(options.slot.restored_from_backup and options.values == saved, "invalid enum backed up")
    options.reset_defaults()
    options.free()
    for name in DirAccess.get_files_at(folder):
        DirAccess.remove_absolute(folder.path_join(name))
    DirAccess.remove_absolute(folder)
    await create_timer(0.15).timeout
    print("Player preferences · %d checks, %d failures" % [checks, failures])
    quit(int(failures != 0))
