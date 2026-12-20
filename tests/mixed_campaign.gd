extends "res://tests/gamepad_campaign.gd"
## Optional campaign stress test. Alternate devices between gestures, keeping a
## held chord on its original device until the last release. Remaps come from
## gamepad_campaign. Only the real gamepad driver and key events reach the game.
const Binding := preload("res://interface/keys/bindings.gd")
var down_codes := {}
var use_pad := false
var gestures := 0
var switches := 0
var mismatches := 0
var key_presses := 0
var pad_presses := 0


func spawn() -> void:
    super.spawn()
    device_name = "keyboard/controller"


func key(code: Key, pressed: bool) -> void:
    var previous := Binding.using_pad
    super.key(code, pressed)
    if previous != Binding.using_pad:
        switches += 1
    if pressed and use_pad != Binding.using_pad:
        mismatches += 1
        if mismatches < 4:
            print("Device mismatch for ", OS.get_keycode_string(code), " at ", presses)


func send_input(code: Key, pressed: bool) -> void:
    if pressed:
        if down_codes.is_empty():
            use_pad = not use_pad
            gestures += 1
        down_codes[code] = true
        if use_pad:
            pad_presses += 1
        else:
            key_presses += 1
    else:
        down_codes.erase(code)
    if use_pad:
        super.send_input(code, pressed)
    else:
        Input.parse_input_event(Binding.shortcut(code, pressed))


func districts() -> void:
    await super.districts()
    print("Mixed inputs: ", switches, " changes, ", mismatches, " mismatches, ", key_presses, " key presses, ", pad_presses, " controller presses")
    check(mismatches == 0 and switches == gestures, "each gesture selects the right command labels")
    check(switches > 2000 and key_presses > 1000 and pad_presses > 1000, "both devices throughout the story")
