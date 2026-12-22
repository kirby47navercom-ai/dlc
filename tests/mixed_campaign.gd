extends "res://tests/gamepad_campaign.gd"
## Optional campaign stress test. Alternate devices between gestures, keeping a
## held chord on its original device until the last release. Add -- --mouse
## to click dialogue prompts and right-click through menus and investigations.
const Binding := preload("res://interface/keys/bindings.gd")
const Pointer := preload("res://tests/pointer_input.gd")
var down_codes := {}
var use_pad := false
var expected_changes := 0
var switches := 0
var mismatches := 0
var key_presses := 0
var pad_presses := 0
var with_mouse := OS.get_cmdline_user_args().has("--mouse")
var click_key: Key = KEY_NONE
var click_point: Vector2
var dialogue_clicks := 0
var back_clicks := 0
var menu_backs := 0
var clicked_places := {}


func spawn() -> void:
    super.spawn()
    device_name = "keyboard/controller/mouse" if with_mouse else "keyboard/controller"


func key(code: Key, pressed: bool) -> void:
    var previous := Binding.using_pad
    super.key(code, pressed)
    if previous != Binding.using_pad:
        switches += 1
    if pressed and use_pad != Binding.using_pad:
        mismatches += 1
        if mismatches < 4:
            print("Device mismatch for ", OS.get_keycode_string(code), " at ", presses)


func choose_gesture(code: Key) -> void:
    var previous := use_pad
    use_pad = not use_pad
    if with_mouse and is_instance_valid(game):
        if code == KEY_ESCAPE or (code == KEY_F10 and paused and menu.page == menu.Page.PAUSE):
            use_pad = false
            click_point = root.get_visible_rect().get_center()
            click_key = code
        elif not use_pad and not paused and code == KEY_E:
            var speaker = city if is_instance_valid(city) else game
            if speaker.mode == speaker.Mode.TALK:
                var cap: Control = speaker.hud.talk.get_node("Return")
                click_point = Pointer.center(cap)
                if cap.is_visible_in_tree() and root.get_visible_rect().has_point(click_point):
                    click_key = code
                    clicked_places[city.zone if speaker == city else -1] = true
    # Keyboard and mouse share a set of prompts.
    if previous != use_pad:
        expected_changes += 1


func send_click(pressed: bool) -> void:
    var left := click_key == KEY_E
    if pressed:
        var motion := InputEventMouseMotion.new()
        motion.position = click_point
        motion.relative = Vector2(17, -3)
        root.push_input(motion, true)
        if left:
            dialogue_clicks += 1
        else:
            back_clicks += 1
            if paused:
                menu_backs += 1
    var event := InputEventMouseButton.new()
    event.position = click_point
    event.button_index = MOUSE_BUTTON_LEFT if left else MOUSE_BUTTON_RIGHT
    event.pressed = pressed
    if pressed:
        event.button_mask = MOUSE_BUTTON_MASK_LEFT if left else MOUSE_BUTTON_MASK_RIGHT
    root.push_input(event, true)
    if not pressed:
        click_key = KEY_NONE


func send_input(code: Key, pressed: bool) -> void:
    if pressed:
        if down_codes.is_empty():
            choose_gesture(code)
        down_codes[code] = true
        if use_pad:
            pad_presses += 1
        elif click_key != code:
            key_presses += 1
    else:
        down_codes.erase(code)
    if use_pad:
        super.send_input(code, pressed)
    elif click_key == code:
        send_click(pressed)
    else:
        Input.parse_input_event(Binding.shortcut(code, pressed))


func districts() -> void:
    await super.districts()
    print("Mixed inputs: ", switches, " changes, ", mismatches, " mismatches, ", key_presses, " key presses, ", pad_presses, " controller presses")
    check(mismatches == 0 and switches == expected_changes, "each gesture selects the right command labels")
    check(switches > 2000 and key_presses > 1000 and pad_presses > 1000, "both devices throughout the story")
    check(key_presses + pad_presses + dialogue_clicks + back_clicks == presses, "every press accounted for")
    if with_mouse:
        print("Pointer: ", dialogue_clicks, " dialogue clicks, ", back_clicks, " back clicks including ", menu_backs, " in menus")
        check(clicked_places.size() == 8 and clicked_places.has(-1), "clicked in the alley and all seven districts")
        check(menu_backs > 0 and back_clicks > menu_backs, "right click in menus and in play")
        check(click_key == KEY_NONE and down_codes.is_empty(), "no input left down")
