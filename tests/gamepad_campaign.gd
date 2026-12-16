extends "res://tests/front_campaign.gd"
## Same route and progress checks as front_campaign. Every event delivered
## to the game is a joystick button or trigger, including cold start and menus.
const Pad := preload("res://interface/keys/gamepad.gd")
const DEV := 149


func spawn() -> void:
    device_name = "controller"
    super.spawn()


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
