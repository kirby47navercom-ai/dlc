extends RefCounted
## Each scene keeps its original logical key. Translate physical input once on
## entry and update InputMap as well for the actor's continuous physics actions.
const PadProfile := preload("res://interface/keys/pad_profile.gd")
const ACTIONS := {
    KEY_A:&"left", KEY_D:&"right", KEY_W:&"up", KEY_S:&"crouch",
    KEY_SPACE:&"jump", KEY_SHIFT:&"sprint", KEY_E:&"inspect", KEY_TAB:&"satchel"
}
# Keep 0–9 available for the cipher, and F10–F12 for suspend/window/Steam.
const SYMBOLS := {KEY_MINUS:"-",KEY_EQUAL:"=",KEY_COMMA:",",KEY_PERIOD:".",KEY_SLASH:"/",
        KEY_BACKSLASH:"\\",KEY_SEMICOLON:";",KEY_APOSTROPHE:"'",KEY_QUOTELEFT:"`",
        KEY_BRACKETLEFT:"[",KEY_BRACKETRIGHT:"]",KEY_KP_ADD:"N+",KEY_KP_SUBTRACT:"N-",
        KEY_KP_MULTIPLY:"N×",KEY_KP_DIVIDE:"N/",KEY_KP_PERIOD:"N."}
const ARROWS := {KEY_A:KEY_LEFT, KEY_D:KEY_RIGHT, KEY_W:KEY_UP, KEY_S:KEY_DOWN}
const PAD_EVENT := &"controller_key"
const PAD := {
    KEY_A:"←", KEY_D:"→", KEY_S:"↓", KEY_W:"↑", KEY_SHIFT:"RB", KEY_SPACE:"A", KEY_E:"X",
    KEY_TAB:"View", KEY_ENTER:"A", KEY_ESCAPE:"B", KEY_F10:"Start", KEY_T:"RT", KEY_X:"Y",
    KEY_N:"L3", KEY_L:"R3", KEY_Q:"LB+X", KEY_R:"LB+Y", KEY_F:"LB+A", KEY_P:"LB+B",
    KEY_F1:"LB+↑", KEY_F2:"LB+↓", KEY_F5:"LB+←", KEY_F9:"LB+→",
    KEY_M:"LT+↑", KEY_C:"LT+↓", KEY_B:"LT+←", KEY_V:"LT+→", KEY_H:"LT+X", KEY_G:"LT+Y",
    KEY_DELETE:"LT+View", KEY_BACKSPACE:"LT+B", KEY_F11:"LB+Start",
    KEY_PAGEUP:"←", KEY_PAGEDOWN:"→"
}
const CAPTIONS := {
    KEY_A:"왼쪽", KEY_D:"오른쪽", KEY_W:"위", KEY_S:"아래 · 앉기",
    KEY_SPACE:"점프", KEY_SHIFT:"달리기 · 대시", KEY_E:"조사 · 확인", KEY_TAB:"가방 · 수첩", KEY_L:"관측",
    KEY_F:"와이어 · 오토", KEY_T:"도트 · 선화", KEY_Q:"열감 투시", KEY_R:"잔상 재생", KEY_X:"역전 · 취소",
    KEY_P:"복원 전 보기", KEY_H:"힌트", KEY_V:"제보 · 재연", KEY_G:"연쇄 역전",
    KEY_N:"수사 수첩", KEY_M:"노선도", KEY_C:"작업대", KEY_B:"업적",
    KEY_F1:"조작 별지", KEY_F2:"복원 장부", KEY_F5:"빠른 저장", KEY_F9:"빠른 불러오기"
}
static var assigned := {}
static var _reverse := {}
static var using_pad := false
static var controller := PadProfile.new()


static func pad_name(key: int, fallback := "") -> String:
    # Editor previews run the cap tool script without a live profile.
    if Engine.is_editor_hint(): return PAD.get(key,fallback)
    var position := controller.position(key)
    return controller.glyph(PAD[position]) if PAD.has(position) else fallback


static func allowed(key: int) -> bool:
    return key in [KEY_SHIFT,KEY_SPACE,KEY_TAB] or (key >= KEY_A and key <= KEY_Z) \
            or (key >= KEY_F1 and key <= KEY_F9) or SYMBOLS.has(key) \
            or (key >= KEY_KP_0 and key <= KEY_KP_9)


static func physical(key: int) -> int:
    return assigned.get(key, key)


## Locally dispatch a printed control through its scene's existing rules.
## Never inject a pointer click into the OS or the held keyboard state.
static func shortcut(key: int, down := true) -> InputEventKey:
    var event := InputEventKey.new()
    event.physical_keycode = physical(key)
    event.keycode = event.physical_keycode
    event.pressed = down
    return event


static func back_click(event: InputEvent) -> bool:
    return event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT


static func raw_key(event: InputEventKey) -> int:
    return event.physical_keycode if event.physical_keycode else event.keycode


static func keypad_digit(raw: int) -> bool:
    return raw >= KEY_KP_0 and raw <= KEY_KP_9


static func code(event: InputEventKey) -> int:
    var raw := raw_key(event)
    if _reverse.has(raw):
        return _reverse[raw]
    return KEY_NONE if assigned.has(raw) else raw


static func decode(raw: Variant) -> Variant:
    if not raw is Dictionary or raw.size() > CAPTIONS.size():
        return null
    var map := {}
    var used := {}
    for key in CAPTIONS:
        var id := str(key)
        var value: Variant = raw.get(id, key)
        if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(value) or value != int(value):
            return null
        var number := int(value)
        if used.has(number) or not allowed(number):
            return null
        used[number] = true
        if number != key:
            map[key] = number
    return map if map.size() == raw.size() else null


static func replacement(key: int, target: int) -> Dictionary:
    var revised := assigned.duplicate()
    var other: int = _reverse.get(target, KEY_NONE if assigned.has(target) else target)
    if other != key and CAPTIONS.has(other):
        revised[other] = physical(key)
        if revised[other] == other:
            revised.erase(other)
    if key == target:
        revised.erase(key)
    else:
        revised[key] = target
    return revised


static func register_pad_action(key: int, button: int) -> void:
    # A controller emits logical keyboard events for the existing scenes.
    # Give physics a separate binding so releasing one device cannot clear
    # the other device's hold, even if both use the same physical key.
    var event := InputEventKey.new()
    event.device = InputEvent.DEVICE_ID_EMULATION
    event.physical_keycode = button
    var action: StringName = ACTIONS[key]
    if not InputMap.action_has_event(action,event):
        InputMap.action_add_event(action,event)


static func apply(mapping: Dictionary) -> void:
    for key in ACTIONS:
        var updated: int = mapping.get(key, key)
        if updated == physical(key):
            continue
        var action: StringName = ACTIONS[key]
        Input.action_release(action)
        InputMap.action_erase_events(action)
        var buttons := [updated, ARROWS.get(key, KEY_NONE)]
        if key == KEY_E:
            buttons.append_array([KEY_ENTER, KEY_KP_ENTER])
        for button in buttons:
            if button != KEY_NONE:
                var event := InputEventKey.new()
                event.physical_keycode = button
                InputMap.action_add_event(action, event)
        register_pad_action(key, updated)
    assigned = mapping.duplicate()
    _reverse.clear()
    for key in assigned:
        _reverse[assigned[key]] = key


static func keyboard_name(key: int) -> String:
    var button := physical(key)
    var letter := button in range(KEY_A, KEY_Z+1) or (SYMBOLS.has(button) and button < KEY_SPECIAL)
    if letter and DisplayServer.get_name() != "headless":
        return printed(button, DisplayServer.keyboard_get_label_from_physical(button))
    return printed(button, button)


## The same physical key can print a letter on one layout and punctuation on another.
static func printed(button: int, label: int) -> String:
    if SYMBOLS.has(label): return SYMBOLS[label]
    if button >= KEY_KP_0 and button <= KEY_KP_9: return "N%d" % (button-KEY_KP_0)
    var name := OS.get_keycode_string(label)
    if name.length() == 1:
        return name
    return SYMBOLS.get(button, OS.get_keycode_string(button))
