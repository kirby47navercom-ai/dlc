extends Control
## Key assignments are preferences, independent of what Nora has restored.
signal description(line: String)
signal reset_requested

const Bindings := preload("res://interface/keys/bindings.gd")
const Pointer := preload("res://interface/keys/pointer.gd")
const PAGES := ["이동과 조사","도구와 능력","메뉴와 저장"]
const NOTE := "바꿀 동작을 고른다. 이미 쓰는 키를 누르면 두 동작의 키가 서로 바뀐다."
const WAITING := "A–Z · Shift · Space · Tab · F1–F9 · 문장부호 · 숫자패드    /    Esc 취소"
const PAD_WAITING := "바꿀 키를 키보드에서 누른다. 패드의 B로 취소할 수 있다."
var page := 0
var target := KEY_NONE
var _last_slots := {}
var _keys := Bindings.CAPTIONS.keys()
var player: Node


func _ready() -> void:
    $Previous.pressed.connect(turn.bind(-1))
    $Next.pressed.connect(turn.bind(1))
    for button in $Grid.get_children():
        button.pressed.connect(_select.bind(button))
        button.focus_entered.connect(_remember.bind(button))
    visibility_changed.connect(cancel)


func reset_position() -> void:
    _last_slots.clear()
    page = 0


func open() -> void:
    refresh()
    selected_slot().grab_focus()
    description.emit(NOTE)


func _remember(button: Button) -> void:
    _last_slots[page] = button.get_index()


func selected_slot() -> Button:
    return $Grid.get_child(_last_slots.get(page, 0))


func refresh() -> void:
    $Heading.text = "%s     %d / %d" % [tr(PAGES[page]), page+1, PAGES.size()]
    for button in $Grid.get_children():
        var index: int = page * $Grid.get_child_count() + button.get_index()
        var key: int = _keys[index] if index < _keys.size() else KEY_NONE
        var waiting: bool = key != KEY_NONE and target == key
        button.set_meta(&"command", key)
        button.theme_type_variation = &"Listening" if waiting else &""
        button.text = ("" if waiting else "   ") + tr(Bindings.CAPTIONS.get(key, "키만 초기화"))
        button.get_node("Key").visible = key != KEY_NONE
        if key != KEY_NONE:
            button.get_node("Key").legend = "…" if waiting else OS.get_keycode_string(key)


func turn(direction: int) -> void:
    target = KEY_NONE
    page = posmod(page+direction, PAGES.size())
    refresh()
    selected_slot().grab_focus()
    description.emit(NOTE)


func cancel() -> void:
    if target != KEY_NONE:
        target = KEY_NONE
        refresh()
        description.emit(NOTE)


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
    refresh()
    description.emit(PAD_WAITING if Bindings.using_pad else WAITING)


func capture(event: InputEventKey) -> void:
    if not event.pressed or event.echo:
        return
    var raw := event.physical_keycode if event.physical_keycode else event.keycode
    if raw == KEY_ESCAPE:
        cancel()
        return
    if event.has_meta(Bindings.PAD_EVENT):
        description.emit(PAD_WAITING)
        return
    var action := target
    var other := Bindings.code(event)
    if event.ctrl_pressed or event.alt_pressed or event.meta_pressed or not player.rebind(action, raw):
        description.emit("이 키는 지정할 수 없다.")
        return
    cancel()
    if other == action:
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
