extends "res://tests/front_end.gd"
const Keys := preload("res://interface/keys/bindings.gd")
const Pad := preload("res://interface/keys/gamepad.gd")
const DEVICE := 137


func button(id: int, down: bool) -> void:
    var event := InputEventJoypadButton.new()
    event.device = DEVICE
    event.button_index = id
    event.pressed = down
    Input.parse_input_event(event)
    Input.flush_buffered_events()


func axis(id: int, value: float) -> void:
    var event := InputEventJoypadMotion.new()
    event.device = DEVICE
    event.axis = id
    event.axis_value = value
    Input.parse_input_event(event)
    Input.flush_buffered_events()


func press(id: int) -> void:
    button(id,true)
    await frames(2)
    button(id,false)
    await frames(2)


func play() -> void:
    if DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return
    await boot()
    var pad: Node = app.get_node("Gamepad")
    print("Physical gamepads detected: ", Input.get_connected_joypads().size())
    axis(JOY_AXIS_LEFT_Y,0.12)
    check(not Keys.using_pad and menu.items.get_node("New").has_focus(), "stick noise ignored")
    axis(JOY_AXIS_LEFT_Y,0.85)
    await frames(3)
    check(Keys.using_pad and menu.items.get_node("Options").has_focus(), "stick skips disabled Load")
    axis(JOY_AXIS_LEFT_Y,0.45)
    axis(JOY_AXIS_LEFT_Y,0.68)
    await frames(4)
    check(menu.items.get_node("Options").has_focus(), "one stick edge")
    axis(JOY_AXIS_LEFT_Y,0)
    await press(JOY_BUTTON_A)
    check(menu.page == Menu.Page.OPTIONS, "confirm settings")
    await press(JOY_BUTTON_DPAD_RIGHT)
    check(prefs.values.mode == 1, "no double press")
    button(JOY_BUTTON_LEFT_SHOULDER,true)
    await press(JOY_BUTTON_START)
    check(prefs.values.mode == 2 and menu.page == Menu.Page.OPTIONS, "pad fullscreen chord")
    await press(JOY_BUTTON_START)
    button(JOY_BUTTON_LEFT_SHOULDER,false)
    check(prefs.values.mode == 1, "pad restores the previous window mode")
    await press(JOY_BUTTON_BACK)
    check(menu.options.page == 1, "next tab")
    await press(JOY_BUTTON_B)
    check(menu.page == Menu.Page.TITLE, "cancel")
    await press(JOY_BUTTON_DPAD_DOWN)
    await press(JOY_BUTTON_A)
    check(menu.page == Menu.Page.GUIDE, "open guide")
    await press(JOY_BUTTON_DPAD_LEFT)
    check(menu.controls.get_node("PadGuide").visible, "gamepad guide")
    prefs.rebind(KEY_A,KEY_U)
    check(menu.controls.get_node("PadGuide/Control1/Keys/First/Top/Glyph").text == "A", "face label independent of keyboard")
    prefs.reset_keys()
    await press(JOY_BUTTON_DPAD_LEFT)
    check(menu.controls.get_node("Shortcuts/Control0/Keys/First/Top/Glyph").text == "LB+←", "quick chord displayed")
    check(menu.controls.get_node("Shortcuts/Control2/Keys/First/Top/Glyph").text == "LT+View", "delete chord displayed")
    await press(JOY_BUTTON_B)
    await press(JOY_BUTTON_DPAD_UP)
    await press(JOY_BUTTON_DPAD_UP)
    check(menu.items.get_node("New").has_focus(), "first entry")
    await press(JOY_BUTTON_A)
    await frames(24)
    if not menu.game:
        check(false, "pad starts a game")
        quit(1)
        return
    sync_game()
    check(game.mode == Mode.TALK and game.hud._line_number == 1, "game entered once")
    for i in 14:
        if game.mode != Mode.TALK:
            break
        await press(JOY_BUTTON_A)
    await frames(14)
    check(game.mode == Mode.FIELD, "continue speaking")
    prefs.rebind(KEY_D,KEY_J)
    prefs.rebind(KEY_E,KEY_K)
    var x: float = actor.position.x
    axis(JOY_AXIS_LEFT_X,0.98)
    await frames(19)
    button(JOY_BUTTON_DPAD_RIGHT,true)
    axis(JOY_AXIS_LEFT_X,0)
    await frames(3)
    check(actor.position.x > x+12 and Input.is_action_pressed("right"), "movement still held by D-pad")
    button(JOY_BUTTON_DPAD_RIGHT,false)
    await frames(12)
    check(not Input.is_action_pressed("right"), "movement released after both")
    await press(JOY_BUTTON_A)
    check(not actor.is_on_floor(), "jump from field")
    await frames(80)
    button(JOY_BUTTON_LEFT_SHOULDER,true)
    await press(JOY_BUTTON_DPAD_LEFT)
    button(JOY_BUTTON_LEFT_SHOULDER,false)
    check(not menu.journal.inspect(Journal.QUICK).state.is_empty(), "quick save chord")
    button(JOY_BUTTON_LEFT_SHOULDER,true)
    await press(JOY_BUTTON_DPAD_RIGHT)
    button(JOY_BUTTON_LEFT_SHOULDER,false)
    check(menu.dialog.visible and paused, "quick load confirmation")
    await press(JOY_BUTTON_B)
    check(not paused and menu.game == game, "return from quick prompt")
    await press(JOY_BUTTON_BACK)
    check(game.mode == Mode.BAG, "open bag")
    await press(JOY_BUTTON_B)
    check(game.mode == Mode.FIELD, "bag owns cancel")
    button(JOY_BUTTON_LEFT_SHOULDER,true)
    button(JOY_BUTTON_A,true)
    button(JOY_BUTTON_LEFT_SHOULDER,false)
    await frames(4)
    check(not Input.is_action_pressed("jump") and actor.is_on_floor(), "hook bound on press, no surprise jump")
    button(JOY_BUTTON_A,false)
    axis(JOY_AXIS_TRIGGER_LEFT,0.9)
    await press(JOY_BUTTON_DPAD_DOWN)
    axis(JOY_AXIS_TRIGGER_LEFT,0.0)
    check(game.mode == Mode.FIELD and not game.growth.shop.visible, "locked workbench stays locked")
    button(JOY_BUTTON_X,true)
    await frames(3)
    check(Input.is_action_pressed("inspect"), "inspect hold with remapped keyboard")
    pad._connection(DEVICE,false)
    await frames(3)
    check(paused and not Input.is_action_pressed("inspect") and pad._held.is_empty(), "unplug releases and pauses")
    await press(JOY_BUTTON_START)
    check(not paused, "start resumes")
    axis(JOY_AXIS_LEFT_X,-0.9)
    root.focus_exited.emit()
    await frames(3)
    check(paused and not Input.is_action_pressed("left"), "focus releases stick")
    root.focus_entered.emit()
    await frames(3)
    await tap(KEY_ESCAPE)
    check(not Keys.using_pad and not paused, "keyboard takes over")
    for logical in Keys.CAPTIONS:
        check(logical in Pad.BASIC.values() or logical in Pad.TOOLS.values() or logical in Pad.MENUS.values(),
                "mapped " + str(logical))
    print("Controller · %d checks, %d failures" % [checks,failures])
    await close_desktop()
