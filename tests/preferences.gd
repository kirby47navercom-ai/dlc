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
    options.system_language = "ko_KR"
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
    check(Options.FRAME_RATES.size() == Options.LIMITS.frame_limit + 1,"all frame caps are selectable")
    for index in Options.FRAME_RATES.size():
        options.change("frame_limit", index, false)
        var rate: int = Options.FRAME_RATES[index]
        var expected := mini(144,rate) if rate else 144
        check(Engine.max_fps == expected,"respect launch rate with cap %d" % rate)
        options.focus(false)
        check(Engine.max_fps == options.background_fps,"idle limit and choice %d" % rate)
        options.focus(true)
        check(Engine.max_fps == expected,"return to the chosen rate %d" % rate)
    options.focus(false)
    options.change("frame_limit", Options.FRAME_RATES.find(60), false)
    check(Engine.max_fps == options.background_fps, "changing a limit while away stays idle")
    options.focus(true)
    check(Engine.max_fps == 60, "new choice on return")
    options.change("frame_limit",0,false)
    check(Engine.max_fps == 144, "switch off restores launch cap")
    Engine.max_fps = 0
    options.change("frame_limit", Options.FRAME_RATES.find(120), false)
    check(Engine.max_fps == 120, "limit uncapped window")
    options.change("frame_limit",0,false)
    check(Engine.max_fps == 0, "return to unlimited")
    check(Engine.physics_ticks_per_second == ticks, "physics clock untouched")
    options.use_window = false
    Engine.max_fps = original


func _run() -> void:
    if DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return
    var first := Options.new()
    first.storage = folder.path_join("first.json")
    first.use_window = false
    first.system_language = "en-GB"
    root.add_child(first)
    check(first.values.locale==1 and TranslationServer.get_locale()=="en","English Windows first launch")
    first.change("locale",0)
    first.free()
    first = Options.new()
    first.storage = folder.path_join("first.json")
    first.use_window = false
    first.system_language = "en_US"
    root.add_child(first)
    check(first.values.locale==0 and TranslationServer.get_locale()=="ko","manual language wins")
    first.free()
    check(Options.initial_language("en")==1 and Options.initial_language("ko")==0 and Options.initial_language("fr-FR")==0,"first locale fallback")
    var monitor := Rect2i(-1366,0,1366,720)
    var fitted := Options.Layout.fit(monitor,Rect2i(3600,460,2448,1820),true)
    var tiny := Options.Layout.decode([25,50,320,180])
    check(tiny.size == Vector2i(960,540), "legacy tiny window starts at the smallest readable preset")
    var small := Rect2i(-800,0,800,480)
    var limited := Options.Layout.fit(small,tiny,true)
    check(small.encloses(limited) and limited.size == Options.Layout.minimum(small,true),
            "the minimum still fits on a small monitor")
    check(monitor.encloses(fitted) and fitted.position.y>=36 and fitted.size.y<=676,"move oversized geometry off a missing monitor")
    for bad in [[0,1,"900",720],[0,0,-50,0],{},[1,2,3],[200000,0,1280,720]]:
        check(Options.Layout.decode(bad)==Rect2i(),"ignore invalid optional position")
    var options := make_options()
    var game := preload("res://scenes/main.tscn").instantiate()
    game.get_node("Investigation").save_path = folder.path_join("isolated.json")
    root.add_child(game)
    await process_frame
    check(options.values == Options.DEFAULTS, "default settings")
    options.layout.maximized = true
    options.change("size",options.values.size)
    check(not options.layout.maximized,"the current preset also restores a maximized window")
    var legacy := Options.DEFAULTS.duplicate()
    legacy.erase("frame_limit")
    legacy.erase("run_mode")
    legacy.music = 81
    var decoded: Dictionary = options._decode({"version":Options.Slot.VERSION,"options":legacy})
    check(decoded.get("options",{}).get("frame_limit") == 0 and decoded.options.music == 81,
            "pre-limit preferences preserve the mix")
    check(decoded.options.run_mode==0, "older settings keep hold to run")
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
    options.change("run_mode",1,false)
    options.change("frame_limit", Options.FRAME_RATES.find(90), false)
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
    var launch := Engine.max_fps
    options.use_window = true
    options.change("frame_limit",Options.FRAME_RATES.find(60),false)
    options.focus(false)
    options.free()
    check(Engine.max_fps == launch, "closing a paused window restores its original limit")
    for name in DirAccess.get_files_at(folder):
        DirAccess.remove_absolute(folder.path_join(name))
    DirAccess.remove_absolute(folder)
    # With --fixed-fps, nine frames can end before even one audio mix.
    # Let the mixer release the dialogue streams before tearing down Godot.
    var deadline := Time.get_ticks_msec() + 220
    while Time.get_ticks_msec() < deadline:
        OS.delay_msec(2)
        await process_frame
    print("Player preferences · %d checks, %d failures" % [checks, failures])
    quit(int(failures != 0))
