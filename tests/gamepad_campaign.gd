extends "res://tests/front_campaign.gd"
## Same route and progress checks as front_campaign. Every event delivered
## to the game is a joystick button or trigger, including cold start and menus.
const Pad := preload("res://interface/keys/gamepad.gd")
const DEV := 149


func spawn() -> void:
    device_name = "controller"
    super.spawn()
    if starts == 1:
        # Swapped keyboard bindings expose any driver still sending raw
        # keyboard events instead of following the controller's input path.
        for pair in [[KEY_A,KEY_D],[KEY_E,KEY_K],[KEY_SPACE,KEY_SHIFT],[KEY_TAB,KEY_B],
                [KEY_X,KEY_L],[KEY_T,KEY_F],[KEY_M,KEY_C],[KEY_F5,KEY_F8]]:
            check(menu.prefs.rebind(pair[0],pair[1]),"Remap " + str(pair[0]))
        menu.prefs.language.trace = true
        menu.prefs.change("locale",1)
        menu.prefs.change("type_size",2)


func reload_city() -> void:
    var target := 1 - int(menu.prefs.values.locale)
    menu.prefs.change("locale",target)
    await super.reload_city()
    check(TranslationServer.get_locale() == ("en" if target else "ko"),"Language on Continue")
    check(menu.prefs.values.type_size == 2,"Large dialogue on Continue")


func districts() -> void:
    await super.districts()
    for source in menu.prefs.language.missing:
        printerr("FAIL missing controller text ",source)
    check(menu.prefs.language.missing.is_empty(),"Controller prompts in both languages")


func _pad(button: int, down: bool) -> void:
    if button == Pad.LT or button == Pad.RT:
        var axis := InputEventJoypadMotion.new()
        axis.axis = JOY_AXIS_TRIGGER_LEFT if button == Pad.LT else JOY_AXIS_TRIGGER_RIGHT
        axis.axis_value = 1.0 if down else 0.0
        axis.device = DEV
        Input.parse_input_event(axis)
    else:
        var event := InputEventJoypadButton.new()
        event.button_index = button
        event.device = DEV
        event.pressed = down
        Input.parse_input_event(event)


func send_input(code: Key, pressed: bool) -> void:
    var input: int = {KEY_RIGHT:KEY_D, KEY_UP:KEY_W, KEY_ENTER:KEY_SPACE}.get(code,code)
    if input in Pad.BASIC.values():
        _pad(Pad.BASIC.find_key(input),pressed)
        return
    var tools := input in Pad.TOOLS.values()
    var buttons := Pad.TOOLS if tools else Pad.MENUS
    var modifier := JOY_BUTTON_LEFT_SHOULDER if tools else Pad.LT
    if not input in buttons.values():
        push_error("Missing pad mapping for " + OS.get_keycode_string(code))
        quit(1)
        return
    if pressed:
        _pad(modifier,true)
    _pad(buttons.find_key(input),pressed)
    if not pressed:
        _pad(modifier,false)
