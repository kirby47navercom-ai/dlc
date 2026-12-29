extends Node
## Translate buttons into the same input stream used by the keyboard. Magnitude
## is sampled only at the edges so a held stick cannot spam a timed puzzle.
const Bindings := preload("res://interface/keys/bindings.gd")
const STICK_LEFT := 32
const STICK_RIGHT := 33
const STICK_UP := 34
const STICK_DOWN := 35
const LT := 36
const RT := 37
const BASIC := {
    JOY_BUTTON_DPAD_LEFT:KEY_A, JOY_BUTTON_DPAD_RIGHT:KEY_D, JOY_BUTTON_DPAD_UP:KEY_W, JOY_BUTTON_DPAD_DOWN:KEY_S,
    STICK_LEFT:KEY_A, STICK_RIGHT:KEY_D, STICK_UP:KEY_W, STICK_DOWN:KEY_S,
    JOY_BUTTON_A:KEY_SPACE, JOY_BUTTON_B:KEY_ESCAPE, JOY_BUTTON_X:KEY_E, JOY_BUTTON_Y:KEY_X,
    JOY_BUTTON_RIGHT_SHOULDER:KEY_SHIFT, JOY_BUTTON_LEFT_STICK:KEY_N, JOY_BUTTON_RIGHT_STICK:KEY_L,
    JOY_BUTTON_BACK:KEY_TAB, JOY_BUTTON_START:KEY_F10, RT:KEY_T
}
const TOOLS := {
    JOY_BUTTON_START:KEY_F11,
    JOY_BUTTON_X:KEY_Q, JOY_BUTTON_Y:KEY_R, JOY_BUTTON_A:KEY_F, JOY_BUTTON_B:KEY_P,
    JOY_BUTTON_DPAD_UP:KEY_F1, JOY_BUTTON_DPAD_DOWN:KEY_F2,
    JOY_BUTTON_DPAD_LEFT:KEY_F5, JOY_BUTTON_DPAD_RIGHT:KEY_F9
}
const MENUS := {
    JOY_BUTTON_DPAD_UP:KEY_M, JOY_BUTTON_DPAD_DOWN:KEY_C,
    JOY_BUTTON_DPAD_LEFT:KEY_B, JOY_BUTTON_DPAD_RIGHT:KEY_V,
    JOY_BUTTON_X:KEY_H, JOY_BUTTON_Y:KEY_G, JOY_BUTTON_A:KEY_ENTER, JOY_BUTTON_B:KEY_BACKSPACE,
    JOY_BUTTON_BACK:KEY_DELETE
}

@export_range(0.4,0.95,0.01) var press_threshold := 0.56
@export_range(0.08,0.4,0.01) var release_threshold := 0.32
@export_range(0,24,1) var mouse_threshold := 6.0
@onready var menu := $"../Menu"
@onready var prefs := $"../Preferences"
var _held := {}
var _focused := true
var _active_device := -1
var _last_pad := -1
var _mouse_motion := Vector2.ZERO
var _sticks := {}
var _queued := {}
var _tilted := {}


func _ready() -> void:
    for command in Bindings.ACTIONS:
        Bindings.register_pad_action(command, Bindings.physical(command))
    Input.joy_connection_changed.connect(_connection)
    menu.closing.connect(_shutdown)
    get_window().focus_exited.connect(_blur)
    get_window().focus_entered.connect(func() -> void: _focused = true)


func _exit_tree() -> void:
    _release_all()


func _shutdown() -> void:
    # Audio and the loader can take a few more frames to stop. The field
    # no longer exists, so no late tilt or deferred command may target it.
    set_process_input(false)
    _release_all()


func _select_pad(active: bool, device := -1) -> void:
    # A keyboard press or a second controller can confirm before the
    # deferred stick direction runs. Do not accept an unsettled choice
    # or forward that direction to the page underneath the dialog.
    if not _queued.is_empty():
        for pending: int in _queued.keys():
            if not active or pending != device:
                _tilted[pending] = _stick_axis(_queued[pending])
                _queued.erase(pending)
                menu.select_confirmation(false)
    _active_device = device if active else -1
    _mouse_motion = Vector2.ZERO
    var new_labels := false
    if active and device != _last_pad:
        _last_pad = device
        new_labels = Bindings.controller.identify(device)
    if new_labels or Bindings.using_pad != active:
        Bindings.using_pad = active
        prefs.keycaps_changed.emit()


func _blur() -> void:
    _focused = false
    if not _held.is_empty() and prefs.values.focus_pause and menu.page == menu.Page.PLAY:
        menu.pause_game()
    _release_all()


func _connection(device: int, connected: bool) -> void:
    if connected and _last_pad == -1:
        _last_pad = device
        if Bindings.controller.identify(device):
            prefs.keycaps_changed.emit()
    if not connected:
        if _last_pad == device:
            _last_pad = -1
            for other in Input.get_connected_joypads():
                if other != device:
                    _last_pad = other
                    break
            if Bindings.controller.identify(_last_pad) and _active_device != device:
                prefs.keycaps_changed.emit()
        var active := _active_device == device
        if menu.page == menu.Page.PLAY:
            # A pointer can take over the prompts without releasing a pad's
            # held comparison. Pause before unplugging can submit that clue.
            for id: Vector2i in _held:
                if id.x == device and _held[id] != KEY_NONE:
                    active = true
                    break
            if active:
                menu.pause_game()
        if active and menu.page == menu.Page.OPTIONS and menu.options.bindings.editing_pad:
            menu.options.bindings.cancel()
        _release_all(device)
        if active:
            prefs.movement_reset.emit()
        if _active_device == device:
            _select_pad(false)


func _release_all(device := -1) -> void:
    for state in [_sticks, _queued, _tilted]:
        if device == -1:
            state.clear()
        else:
            state.erase(device)
    for id: Vector2i in _held.keys():
        if device == -1 or id.x == device:
            _button(id, false)


func _input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Bindings.using_pad:
        _mouse_motion += event.relative
        if not event.button_mask and _mouse_motion.length() < mouse_threshold:
            get_viewport().set_input_as_handled()
        else:
            _select_pad(false)
        return
    if event is InputEventKey or event is InputEventMouseButton:
        if event.is_action_released(&"inspect") and Input.is_action_pressed(&"inspect"):
            # Do not submit a held clue until both devices have let go.
            get_viewport().set_input_as_handled()
            return
        if not event.has_meta(Bindings.PAD_EVENT) and event.is_pressed() and not event.is_echo():
            _select_pad(false)
        return
    if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
        return
    get_viewport().set_input_as_handled()
    if not _focused:
        return
    var device := event.device
    if event is InputEventJoypadButton:
        _navigate_stick(device)
        _button(Vector2i(device, event.button_index), event.pressed)
        return
    var strength: float = event.axis_value
    match event.axis:
        JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y: _stick(device, event.axis, strength)
        JOY_AXIS_TRIGGER_LEFT: _axis(device, LT, strength)
        JOY_AXIS_TRIGGER_RIGHT: _axis(device, RT, strength)


func _stick_axis(direction: int) -> int:
    return JOY_AXIS_LEFT_X if direction in [STICK_LEFT, STICK_RIGHT] else JOY_AXIS_LEFT_Y


func _stick(device: int, axis: int, strength: float) -> void:
    var value: Vector2 = _sticks.get(device, Vector2.ZERO)
    # A fast reversal can skip the neutral sample. Only the chosen axis
    # can rearm a tilt this way, and only with the other axis at rest.
    var crossed := value[axis] * strength < 0.0 and absf(value[1 - axis]) < release_threshold
    value[axis] = strength
    _sticks[device] = value
    var navigating: bool = menu.navigating_page()
    if navigating:
        for direction in range(STICK_LEFT, STICK_DOWN + 1):
            var id := Vector2i(device, direction)
            if _held.has(id):
                # Carrying a direction into a page must not choose a row.
                _button(id, false)
                _tilted[device] = _stick_axis(direction)
    if crossed and _tilted.get(device, -1) == axis:
        _tilted.erase(device)
    if not _tilted.has(device) and not navigating:
        # Walking, climbing, exercises and timed controls keep their two held axes.
        _queued.erase(device)
        _axis(device, STICK_LEFT if axis == JOY_AXIS_LEFT_X else STICK_UP, -strength)
        _axis(device, STICK_RIGHT if axis == JOY_AXIS_LEFT_X else STICK_DOWN, strength)
        return
    var amount := maxf(absf(value.x), absf(value.y))
    if amount < release_threshold:
        _navigate_stick(device)
        _tilted.erase(device)
    elif amount > press_threshold and not _tilted.has(device):
        # X and Y arrive separately. Choose the stronger one at the end of
        # this input batch, once per tilt, even if the other axis trails off.
        if not _queued.has(device):
            _navigate_stick.call_deferred(device)
        if absf(value.x) > absf(value.y):
            _queued[device] = STICK_LEFT if value.x < 0 else STICK_RIGHT
        else:
            _queued[device] = STICK_UP if value.y < 0 else STICK_DOWN


func _navigate_stick(device: int) -> void:
    if not _queued.has(device):
        return
    var id := Vector2i(device, _queued[device])
    _queued.erase(device)
    if _focused and menu.navigating_page():
        _tilted[device] = _stick_axis(id.y)
        if menu.dialog.visible:
            # A physical Enter may already be in the input buffer. A
            # synthetic arrow appended after it would reach the next page.
            _select_pad(true, device)
            menu.select_confirmation(id.y in [STICK_RIGHT, STICK_DOWN])
            return
        _button(id, true)
        _button(id, false)


func _axis(device: int, button: int, value: float) -> void:
    if value > press_threshold:
        _button(Vector2i(device, button), true)
    elif value < release_threshold:
        _button(Vector2i(device, button), false)


func _position(id: Vector2i, exact := false) -> int:
    var lb := _held.has(Vector2i(id.x,JOY_BUTTON_LEFT_SHOULDER))
    var lt := _held.has(Vector2i(id.x,LT))
    if lb and TOOLS.has(id.y): return TOOLS[id.y]
    if lt and MENUS.has(id.y): return MENUS[id.y]
    if exact and (lb or lt): return KEY_NONE
    return BASIC.get(id.y, KEY_NONE)


func _logical(id: Vector2i) -> int:
    var slot := _position(id)
    # Title, pause and confirmations retain their physical south face button.
    # Field input, including practice, follows the player's assignments.
    var practice: bool = menu.page == menu.Page.GUIDE and menu.controls.practice.visible
    if (menu.page != menu.Page.PLAY and not practice) or menu.dialog.visible:
        if slot == KEY_SPACE: return KEY_ENTER
        # Keep confirmation prompts on their usual buttons. The practice
        # link and manual shortcuts still honor a reassigned field key.
        if menu.dialog.visible: return slot
        return Bindings.controller.action(slot)
    var command := Bindings.controller.action(slot)
    if not practice and menu.game.city and menu.game.city.mode == menu.game.city.Mode.WINDING and slot == KEY_SPACE:
        return KEY_ENTER
    # The south button always turns the page in a conversation, as the guide says.
    if slot == KEY_SPACE and not practice and (menu.game.city if menu.game.city else menu.game).mode == \
            (menu.game.city.Mode.TALK if menu.game.city else menu.game.Mode.TALK):
        return KEY_ENTER
    if command == KEY_SPACE and not practice:
        var scene: Node = menu.game.city if menu.game.city else menu.game
        if menu.game.city and scene.mode in [scene.Mode.BOOK, scene.Mode.ASK, scene.Mode.MACHINE,
                scene.Mode.PROOF, scene.Mode.NEGATIVE, scene.Mode.WINDING, scene.Mode.CREDITS, scene.Mode.ERRAND]:
            return KEY_ENTER
        if scene.mode == scene.Mode.TALK or (not menu.game.city and scene.mode in [
                menu.game.Mode.BAG,menu.game.Mode.END,menu.game.Mode.CONFIRM,menu.game.Mode.RESUME,menu.game.Mode.WEIGH]):
            return KEY_ENTER
    return command


func _button(id: Vector2i, down: bool) -> void:
    if down == _held.has(id):
        return
    var raw: int
    if down:
        if menu.page == menu.Page.OPTIONS and not menu.dialog.visible:
            var editor: Control = menu.options.bindings
            if editor.editing_pad and editor.target != KEY_NONE:
                # Consume the whole chord including its eventual release.
                # A release of the button that entered capture never assigns.
                var slot := _position(id,true)
                _held[id] = KEY_NONE
                _select_pad(true,id.x)
                if id.y not in [LT,JOY_BUTTON_LEFT_SHOULDER]:
                    if slot == KEY_ESCAPE:
                        editor.cancel()
                    else:
                        editor.capture_pad(slot)
                return
        # Remember the physical code until release, even after changing menus,
        # rebinding an action, or letting go of a modifier before the button.
        var logical := _logical(id)
        raw = Bindings.physical(logical)
        if raw == KEY_NONE and id.y not in [LT, JOY_BUTTON_LEFT_SHOULDER]:
            return
        _select_pad(true, id.x)
        if menu.dialog.visible and logical != KEY_F11:
            # Neither this press nor its release should arrive later as a
            # synthetic key on the page underneath a dismissed prompt.
            _held[id] = KEY_NONE
            menu.confirmation_input(logical, true)
            return
        var already_down := _held.values().has(raw)
        _held[id] = raw
        if already_down:
            return
    else:
        raw = _held[id]
        _held.erase(id)
        if _held.values().has(raw):
            return
    if raw == KEY_NONE:
        return
    var key := InputEventKey.new()
    key.set_meta(Bindings.PAD_EVENT,true)
    key.physical_keycode = raw
    key.keycode = raw
    if Bindings.code(key) in Bindings.ACTIONS:
        key.device = InputEvent.DEVICE_ID_EMULATION
    key.pressed = down
    Input.parse_input_event(key)
