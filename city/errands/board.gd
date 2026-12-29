extends CanvasLayer
## 단서 메모를 보면서 물건을 제자리에 놓는다. 틀려도 놓은 자리는 그대로 남는다.
signal solved
signal closed
signal sound(id: StringName)
const Paragraph := preload("res://interface/press/paragraph.gd")
const Pointer := preload("res://interface/keys/pointer.gd")
const UNSEEN := "부엉이|아직 살피지 않은 곳이 있어. 거기부터 보자."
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
@onready var _cards: Array[Node] = $Desk/Cards.get_children()
@onready var _home: float = _cards[0].get_node("Paper").position.y
@onready var _middle: float = $Desk/Cards.position.x
@onready var _notes: Array[Node] = $Desk/Notes/List.get_children()


func _ready() -> void:
    for i in _cards.size():
        Pointer.bind_action(_cards[i], _click.bind(i))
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
        paper.get_node("Icon").modulate = _account.tints[item] if item < _account.tints.size() else Color.WHITE
        _write(paper.get_node("Name"), _account.items[item])
        _write(paper.get_node("Trait"), _account.traits[item])
        _write(_cards[i].get_node("Slot"), _account.slots[i])
    _write($Desk/Talk/Speaker, _line.get_slice("|", 0).get_slice("@", 0))
    _write($Desk/Talk/Line, _line.get_slice("|", 1))
    $Desk/Talk.visible = not _line.is_empty()
    _mark()


func _mark() -> void:
    for i in order.size():
        var paper: Control = _cards[i].get_node("Paper")
        paper.modulate = chosen if i == cursor or i == held else resting
        paper.position.y = _home - (lift if i == held else 0.0)
        _cards[i].get_node("Frame").visible = i == cursor
    $Desk/Commands/Pick.assign("E", "놓기" if held >= 0 else "집기")


func handle_key(key: int) -> void:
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


func _click(index: int) -> void:
    cursor = index
    _pick()


func _pick() -> void:
    if held < 0:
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
