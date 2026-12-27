extends Control
## Key assignments are preferences, independent of what Nora has restored.
signal description(line: String)
signal reset_requested

const Bindings := preload("res://interface/keys/bindings.gd")
const Pointer := preload("res://interface/keys/pointer.gd")
const PAGES := ["이동과 조사","도구와 능력","메뉴와 저장"]
const NOTE := "바꿀 동작을 고른다. 이미 쓰는 키를 누르면 두 동작의 키가 서로 바뀐다."
const WAITING := "A–Z · Shift · Space · Tab · F1–F9 · 문장부호 · 숫자패드    /    Esc 취소"
const PAD_WAITING := "새 버튼이나 조합을 누른다.    %s  취소"
const KEY_WAITING := "키보드에서 새 키를 누른다.    %s  취소"
const PAD_NOTE := "바꿀 동작을 고른다. 패드 설정은 키보드와 따로 저장한다."
const LOCKED := "이동·탭 전환·메뉴 확인·취소·일시정지 버튼은 고정이다."
const INVALID := "이 조합은 쓸 수 없다. 다른 버튼을 누른다."
const RECORD := "빠른 저장과 불러오기는 두 조합끼리만 맞바꾼다."
var editing_pad := false
var _chosen := false
var page := 0
var target := KEY_NONE
var _last_slots := {}
var _keys := Bindings.CAPTIONS.keys()
var player: Node


func _ready() -> void:
    $Device.pressed.connect(switch_device)
    $Previous.pressed.connect(turn.bind(-1))
    $Next.pressed.connect(turn.bind(1))
    for button in $Grid.get_children():
        button.pressed.connect(_select.bind(button))
        button.focus_entered.connect(_remember.bind(button))
    visibility_changed.connect(cancel)


func reset_position() -> void:
    _chosen = false
    _last_slots.clear()
    page = 0


func open() -> void:
    if not _chosen:
        editing_pad = Bindings.using_pad
        _chosen = true
    refresh()
    selected_slot().grab_focus()
    _note()


func switch_device() -> void:
    cancel()
    editing_pad = not editing_pad
    open()


func _note() -> void:
    if not editing_pad:
        description.emit(NOTE)
        return
    var key: int = selected_slot().get_meta(&"command",KEY_NONE)
    if key in Bindings.PadProfile.RECORD:
        description.emit(RECORD)
    elif key != KEY_NONE and not Bindings.PadProfile.editable(key):
        description.emit(LOCKED)
    else:
        description.emit(PAD_NOTE)


func _remember(button: Button) -> void:
    _last_slots[page] = button.get_index()
    if target == KEY_NONE:
        _note()


func selected_slot() -> Button:
    return $Grid.get_child(_last_slots.get(page, 0))


func refresh() -> void:
    $Device.text = "게임패드" if editing_pad else "키보드"
    $Heading.text = "%s     %d / %d" % [tr(PAGES[page]), page+1, PAGES.size()]
    for button in $Grid.get_children():
        var index: int = page * $Grid.get_child_count() + button.get_index()
        var key: int = _keys[index] if index < _keys.size() else KEY_NONE
        var waiting: bool = key != KEY_NONE and target == key
        button.set_meta(&"command", key)
        button.theme_type_variation = &"Listening" if waiting else &""
        var locked := editing_pad and key != KEY_NONE and not Bindings.PadProfile.editable(key)
        var reset := "패드 초기화" if editing_pad else "키만 초기화"
        button.text = ("" if waiting else "   ") + tr(Bindings.CAPTIONS.get(key, reset), &"commands")
        var cap := button.get_node("Key")
        cap.visible = key != KEY_NONE
        cap.modulate.a = 0.52 if locked else 1.0
        if key != KEY_NONE:
            cap.gamepad_legend = editing_pad
            cap.legend = "…" if waiting else (Bindings.PAD[key] if editing_pad else OS.get_keycode_string(key))


func turn(direction: int) -> void:
    target = KEY_NONE
    page = posmod(page+direction, PAGES.size())
    refresh()
    selected_slot().grab_focus()
    _note()


func cancel() -> void:
    if target != KEY_NONE:
        target = KEY_NONE
        refresh()
        _note()


func cancel_from_pointer(event: InputEventMouseButton) -> bool:
    # Stray trackpad motion must not cancel the assignment or change its page.
    if event.button_index != MOUSE_BUTTON_LEFT and event.button_index != MOUSE_BUTTON_RIGHT:
        return true
    var same := Pointer.contains($Grid.get_child(_keys.find(target) % $Grid.get_child_count()), event.position)
    cancel()
    return same or event.button_index == MOUSE_BUTTON_RIGHT


func _select(button: Button) -> void:
    target = button.get_meta(&"command")
    if target == KEY_NONE:
        reset_requested.emit()
        return
    button.grab_focus()
    if editing_pad and not Bindings.PadProfile.editable(target):
        target = KEY_NONE
        description.emit(LOCKED)
        return
    refresh()
    _waiting()


func _waiting() -> void:
    var back := Bindings.pad_name(KEY_ESCAPE) if Bindings.using_pad else "Esc"
    if editing_pad:
        description.emit(tr(PAD_WAITING,&"commands") % back)
    else:
        description.emit(tr(KEY_WAITING,&"commands") % back if Bindings.using_pad else WAITING)


func capture_pad(slot: int) -> void:
    if not editing_pad or target == KEY_NONE: return
    var action := target
    var other := Bindings.controller.action(slot)
    if not player.rebind_pad(action,slot):
        var record := action in Bindings.PadProfile.RECORD or slot in Bindings.PadProfile.RECORD
        description.emit(RECORD if record else INVALID)
        return
    cancel()
    if action == other:
        description.emit("이미 같은 동작에 지정돼 있다.")
    else:
        description.emit(tr("버튼을 맞바꿨다    %s %s   ·   %s %s", &"commands") % [
                tr(Bindings.CAPTIONS[action],&"commands"), Bindings.pad_name(action),
                tr(Bindings.CAPTIONS[other],&"commands"), Bindings.pad_name(other)])


func capture(event: InputEventKey) -> void:
    if not event.pressed or event.echo:
        return
    var raw := event.physical_keycode if event.physical_keycode else event.keycode
    if raw == KEY_ESCAPE:
        cancel()
        return
    if editing_pad or event.has_meta(Bindings.PAD_EVENT):
        _waiting()
        return
    var action := target
    var other := Bindings.code(event)
    if event.ctrl_pressed or event.alt_pressed or event.meta_pressed or not player.rebind(action, raw):
        description.emit("이 키는 지정할 수 없다.")
        return
    cancel()
    if Bindings.keypad_digit(raw):
        description.emit("자물쇠에서는 숫자패드로 숫자를 입력하고 Enter로 확인한다.")
    elif other == action:
        description.emit("이미 같은 동작에 지정돼 있다.")
    elif Bindings.CAPTIONS.has(other):
        var message := tr("키를 맞바꿨다   %s %s · %s %s", &"commands") % [
                tr(Bindings.CAPTIONS[action], &"commands"), Bindings.keyboard_name(action),
                tr(Bindings.CAPTIONS[other], &"commands"), Bindings.keyboard_name(other)]
        description.emit(message)


func handle(code: int) -> bool:
    if code not in [KEY_PAGEUP, KEY_PAGEDOWN]:
        return false
    turn(-1 if code == KEY_PAGEUP else 1)
    return true
