extends CanvasLayer
## 단서 메모를 보면서 물건을 제자리에 놓는다. 틀려도 놓은 자리는 그대로 남는다.
signal solved
signal closed
signal sound(id: StringName)
const Paragraph := preload("res://interface/press/paragraph.gd")
const Pointer := preload("res://interface/keys/pointer.gd")
const UNSEEN := "부엉이|아직 살피지 않은 곳이 있어. 거기부터 보자."
const INSTRUMENTS := [KEY_R, KEY_Q, KEY_T]
const CAPTIONS := ["잔상 대조", "잔열 보기", "도트 읽기"]
@export var gap := 184.0
@export var lift := 20.0
@export_range(0.05, 0.4, 0.01, "suffix:s") var settle := 0.14
@export var chosen := Color(1, 1, 1)
@export var resting := Color(0.86, 0.83, 0.78)
var order := PackedInt32Array()
var cursor := 0
var held := -1
var hinted := 0
var _site: Node
var _account: Resource
var _line := ""
var _hop: Tween
var _examining := false
var _pressed := -1
var _grab_x := 0.
var _pointer_at := Vector2.ZERO
var _home_x := 0.
var _dragging := false
@export_range(4., 30.) var drag_threshold := 10.
@onready var _cards: Array[Node] = $Desk/Cards.get_children()
@onready var _home: float = _cards[0].get_node("Paper").position.y
@onready var _middle: float = $Desk/Cards.position.x
@onready var _notes: Array[Node] = $Desk/Notes/List.get_children()


func _ready() -> void:
    for i in _cards.size():
        Pointer.enable(_cards[i],true)
        _cards[i].gui_input.connect(_point.bind(i))
    get_viewport().focus_exited.connect(_cancel_drag)
    visibility_changed.connect(_cancel_drag)
    for command in $Desk/Commands.get_children():
        command.activated.connect(handle_key)
    var prefs := get_tree().get_first_node_in_group(&"player_preferences")
    if prefs:
        prefs.changed.connect(_print)


func open(site: Node, start: PackedInt32Array) -> void:
    _site = site
    _account = site.account
    order = start
    cursor = 0
    held = -1
    hinted = 0
    _examining = false
    _line = ""
    $Desk/Cards.position.x = _middle - gap * (order.size() - 1) * 0.5
    show()
    _print()


func _still() -> bool:
    var prefs := get_tree().get_first_node_in_group(&"player_preferences")
    return prefs and prefs.values.motion


func _write(label: Label, text: String) -> void:
    label.text = Paragraph.balance(label, text)


func _print() -> void:
    if not visible:
        return
    _write($Desk/Notes/Title, _account.title)
    for i in _notes.size():
        _notes[i].visible = i < _account.notes.size()
        if _notes[i].visible:
            var known: bool = _site.seen(i)
            _notes[i].get_node("Pin").modulate.a = 1.0 if known else 0.25
            _notes[i].get_node("Text").modulate.a = 1.0 if known else 0.62
            _write(_notes[i].get_node("Text"), _account.notes[i] if known else _account.places[i])
    for i in _cards.size():
        _cards[i].visible = i < order.size()
        if not _cards[i].visible:
            continue
        var item := order[i]
        _cards[i].position.x = gap * i - _cards[i].size.x * 0.5
        var paper: Control = _cards[i].get_node("Paper")
        paper.get_node("Icon").texture = _account.icon
        paper.get_node("Icon").visible = _account.specimen_row != 3
        paper.get_node("Trace").frame = _account.specimen_row * 5 + item
        _write(paper.get_node("Name"), _account.items[item])
        _write(paper.get_node("Trait"), _account.traits[item])
        _write(_cards[i].get_node("Slot"), _account.slots[i])
    _write($Desk/Talk/Speaker, _line.get_slice("|", 0).get_slice("@", 0))
    _write($Desk/Talk/Line, _line.get_slice("|", 1))
    $Desk/Talk.visible = not _line.is_empty()
    _inspect_controls()
    _mark()


func can_examine() -> bool:
    var state = _site.city.state
    var available := false
    match _account.instrument:
        0: available = state.has("SYS_ECHO")
        1: available = state.has("SYS_THERM")
        2: available = state.can_switch_layers(_site.district)
    if available:
        for note in _account.reference_notes:
            if not _site.seen(note):
                return false
        return true
    return false


func _inspect_controls() -> void:
    var button = $Desk/Commands/Inspect
    button.visible = can_examine()
    var active: bool = button.visible and _examining and _line.is_empty()
    if not active:
        $Desk/Proof.hide()
    else:
        var known := PackedInt32Array()
        for i in _account.notes.size():
            if _site.seen(i):
                known.append(i)
        $Desk/Proof.expose(_account,order,known,gap,_still())
    if button.visible:
        var caption: String = CAPTIONS[_account.instrument]
        if _account.specimen_row == 2 and not _site.seen(3):
            caption = "저울 보기"
        button.assign(OS.get_keycode_string(INSTRUMENTS[_account.instrument]), "감식 끄기" if active else caption)
    for i in order.size():
        _cards[i].get_node("Paper/Heat").visible = active and _account.specimen_row == 2 and _site.seen(3) and order[i] in [0,1]


func _mark() -> void:
    for i in order.size():
        var paper: Control = _cards[i].get_node("Paper")
        paper.modulate = chosen if i == cursor or i == held else resting
        paper.position.y = _home - (lift if i == held else 0.0)
        _cards[i].get_node("Frame").visible = i == cursor
    $Desk/Commands/Pick.assign("E", "놓기" if held >= 0 else "집기")


func handle_key(key: int) -> void:
    if _pressed >= 0:
        _cancel_drag()
        if key == KEY_ESCAPE:
            return
    if key == INSTRUMENTS[_account.instrument] and can_examine():
        _examining = not $Desk/Proof.visible
        _line = ""
        sound.emit(&"reveal" if _examining else &"select")
        _print()
        return
    match key:
        KEY_A, KEY_LEFT, KEY_W, KEY_UP:
            _move(-1)
        KEY_D, KEY_RIGHT, KEY_S, KEY_DOWN:
            _move(1)
        KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
            _pick()
        KEY_F:
            _check()
        KEY_H:
            _line = "부엉이|" + _account.hints[mini(hinted, _account.hints.size() - 1)]
            hinted += 1
            sound.emit(&"select")
            _print()
        KEY_ESCAPE:
            if held >= 0:
                held = -1
                _mark()
            else:
                closed.emit()


func _move(step: int) -> void:
    cursor = posmod(cursor + step, order.size())
    sound.emit(&"select")
    _mark()


func _point(event: InputEvent, index: int) -> void:
    var source: Control = _cards[index]
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        source.accept_event()
        if event.pressed:
            _cancel_drag()
            cursor = index
            if held < 0:
                _pressed = index
                _grab_x = event.position.x
                _pointer_at = event.position
                _home_x = source.get_node("Paper").position.x
            _pick()
        elif _pressed == index:
            # Windows may send the last movement only on button-up.
            _aim(event.position,index)
            var place := cursor if _dragging else index
            var moved := _dragging
            _release()
            if moved:
                if place < 0:
                    held = -1
                    cursor = index
                    _mark()
                else:
                    cursor = place
                    _pick()
    elif event is InputEventMouseMotion and index == _pressed:
        if not event.button_mask & MOUSE_BUTTON_MASK_LEFT:
            if event.position.is_equal_approx(_pointer_at):
                return
            _cancel_drag()
        else:
            _aim(event.position,index)


func _aim(point: Vector2, index: int) -> void:
    _pointer_at = point
    var dx := point.x - _grab_x
    if not _dragging and absf(dx) < drag_threshold and Rect2(Vector2.ZERO, _cards[index].size).has_point(point):
        return
    _dragging = true
    var world: Vector2 = _cards[index].get_global_transform_with_canvas() * point
    var paper: Control = _cards[index].get_node("Paper")
    paper.z_index = 2
    paper.position.x = _home_x + clampf(dx,-index*gap,(order.size()-index-1)*gap)
    cursor = -1
    for i in order.size():
        if Pointer.contains(_cards[i],world):
            cursor = i
    _mark()


func _release() -> void:
    var paper: Control = _cards[_pressed].get_node("Paper")
    paper.z_index = 0
    paper.position.x = _home_x
    _pressed = -1
    _dragging = false


func _cancel_drag() -> void:
    if _pressed < 0:
        return
    cursor = _pressed
    held = -1
    _release()
    _mark()


func _pick() -> void:
    if held < 0:
        if _hop:
            _hop.kill()
        held = cursor
        sound.emit(&"select")
        _mark()
        return
    var from := held
    held = -1
    if from == cursor:
        _mark()
        return
    var item := order[from]
    order[from] = order[cursor]
    order[cursor] = item
    sound.emit(&"fit")
    _line = ""
    _print()
    _land([from, cursor])


func _land(places: Array) -> void:
    if _hop:
        _hop.kill()
    if _still():
        return
    _hop = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    for i in places:
        _hop.tween_property(_cards[i].get_node("Paper"), "position:y", _home, settle).from(_home - lift)


func _check() -> void:
    held = -1
    var wrong: PackedInt32Array = _account.broken(order)
    if wrong.size() == _account.lies:
        solved.emit()
        return
    _line = UNSEEN
    if _account.lies:
        if range(_account.notes.size()).all(_site.seen):
            _line = _account.replies[0]
    else:
        for note in wrong:
            if _site.seen(note):
                _line = _account.replies[note]
                break
    sound.emit(&"error")
    _print()
