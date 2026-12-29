extends CanvasLayer
## 추 세 개를 두 접시에 나눠 올려 캡슐의 무게를 잰다.
## 바늘이 가운데 서면 무게가 적힌다. 틀려도 올려 둔 추는 그대로 남는다.
signal finished
signal closed
const Paragraph := preload("res://interface/press/paragraph.gd")
const Pointer := preload("res://interface/keys/pointer.gd")
enum Row {WEIGHTS, CAPSULES, TAGS}
enum Side {OFF, FAR, NEAR}
@export var loads := PackedInt32Array([100, 300, 900])
## 찾는 곳과 같은 순서의 캡슐 무게.
@export var masses := PackedInt32Array([400, 200, 700, 1100, 700])
@export var tags := PackedStringArray()
## 목록에 놓인 차례. 값은 그 꼬리표가 붙을 캡슐이다.
@export var tag_order := PackedInt32Array([2, 0, 3, 4, 1])
@export_range(3.0, 20.0, 0.5, "suffix:°") var tilt := 11.0
@export_range(0.05, 0.8, 0.05, "suffix:s") var swing := 0.35
@export var resting := Color(0.8, 0.77, 0.72)
var row := Row.CAPSULES
var column := 0
var held := -1
var sides := [Side.OFF, Side.OFF, Side.OFF]
var hinted := 0
var _site: Node
var _line := ""
var _swing: Tween
var _jolt: Tween
@onready var _weights: Array[Node] = $Desk/Weights.get_children()
@onready var _tray: Array = _weights.map(func(w): return w.position)
@onready var _capsules: Array[Node] = $Desk/Capsules.get_children()
@onready var _labels: Array[Node] = $Desk/Notes/List.get_children()
@onready var _pans: Array[Node] = [$Desk/Beam/Near, $Desk/Beam/Far]


func _ready() -> void:
    for group in [[Row.WEIGHTS, _weights], [Row.CAPSULES, _capsules], [Row.TAGS, _labels]]:
        for i in group[1].size():
            Pointer.bind_action(group[1][i], _click.bind(group[0], i))
    for command in $Desk/Commands.get_children():
        command.activated.connect(handle_key)
    var prefs := get_tree().get_first_node_in_group(&"player_preferences")
    if prefs:
        prefs.changed.connect(_print)


func open(site: Node) -> void:
    _site = site
    held = -1
    sides = [Side.OFF, Side.OFF, Side.OFF]
    hinted = 0
    _line = ""
    row = Row.CAPSULES
    column = 0
    for i in _capsules.size():
        if _heard(i):
            _capsules[i].get_node("Print").reveal(true)
    show()
    _print()
    _settle(true)


func _say(words: String, cue: String) -> void:
    _line = words
    _site.game.audio.get_node(cue).play()


func _found(i: int) -> bool:
    return _site.has(1 << i)


func _weighed(i: int) -> bool:
    return _site.has(1 << (_site.WEIGHED + i))


func _tagged(i: int) -> bool:
    return _site.has(1 << (_site.TAGGED + i))


func _heard(i: int) -> bool:
    return _site.has(1 << (_site.HEARD + i))


func _ambiguous() -> bool:
    if held < 0 or _heard(held):
        return false
    for other in masses.size():
        if held != other and masses[held] == masses[other] and not _tagged(other):
            return true
    return false


func _stop_sample() -> void:
    $Desk/Contents.stop()
    if _jolt:
        _jolt.kill()
    $Desk/Beam/Near/Capsule.rotation = 0.0


func put_away() -> void:
    _stop_sample()
    hide()


static func unit(grams: int) -> String:
    return "%dg" % grams if grams < 1000 else "%.1fkg" % (grams / 1000.0)


func difference() -> int:
    var out := masses[held] if held >= 0 else 0
    for i in loads.size():
        out += loads[i] if sides[i] == Side.NEAR else -loads[i] if sides[i] == Side.FAR else 0
    return out


func handle_key(key: int) -> void:
    match key:
        KEY_A, KEY_LEFT:
            _move(-1)
        KEY_D, KEY_RIGHT:
            _move(1)
        KEY_W, KEY_UP:
            _turn(-1)
        KEY_S, KEY_DOWN:
            _turn(1)
        KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
            _act()
        KEY_F:
            _shake()
        KEY_H:
            var words: PackedStringArray = _site.game.text.mail_hints
            _say(words[mini(hinted, words.size() - 1)], "Tick")
            hinted += 1
            _print()
        KEY_ESCAPE:
            closed.emit()


func _size() -> int:
    return loads.size() if row == Row.WEIGHTS else masses.size()


func _move(step: int) -> void:
    # 꼬리표는 세로로 붙어 있어 어느 방향키로도 차례를 넘긴다.
    column = posmod(column + step, _size())
    _site.game.audio.get_node("Tick").play()
    _print()


func _turn(step: int) -> void:
    if row == Row.TAGS and column + step in range(tags.size()):
        column += step
    else:
        row = posmod(row + step, Row.size()) as Row
        column = 0 if row == Row.TAGS else clampi(column, 0, _size() - 1)
        if row == Row.CAPSULES and held >= 0:
            column = held
    _site.game.audio.get_node("Tick").play()
    _print()


func _click(target: Row, index: int) -> void:
    row = target
    column = index
    _act()


func _act() -> void:
    match row:
        Row.WEIGHTS:
            sides[column] = (sides[column] + 1) % Side.size()
            _line = ""
            _site.game.audio.get_node("Metal").play()
            _read()
        Row.CAPSULES:
            if not _found(column):
                _line = ""
            elif _tagged(column):
                _say(_site.game.text.mail_already, "Tick")
            else:
                _stop_sample()
                held = -1 if held == column else column
                _line = ""
                _site.game.audio.get_node("Metal").play()
                _read()
                if held >= 0 and _weighed(held) and _ambiguous():
                    _line = _site.game.text.mail_listen
        Row.TAGS:
            _attach(tag_order[column])
    _print()
    _settle()


func _read() -> void:
    if held < 0 or difference() != 0 or _weighed(held):
        return
    var first := true
    for i in masses.size():
        first = first and not _weighed(i)
    _site.mark(1 << (_site.WEIGHED + held))
    if _ambiguous():
        _say(_site.game.text.mail_listen, "Reward")
    elif first:
        _say(_site.game.text.mail_weigh, "Reward")
    else:
        _site.game.audio.get_node("Reward").play()


func _shake() -> void:
    if held < 0:
        _say(_site.game.text.mail_empty, "Tick")
        _print()
        return
    _stop_sample()
    _site.mark(1 << (_site.HEARD + held))
    _line = _site.game.text.mail_shake[held]
    var strip: Control = _capsules[held].get_node("Print")
    strip.reveal(_still())
    $Desk/Contents.stream = strip.sample
    $Desk/Contents.play()
    var picture: Control = $Desk/Beam/Near/Capsule
    if not _still():
        _jolt = create_tween()
        for turn in [0.16, -0.16, 0.1, -0.1, 0.0]:
            _jolt.tween_property(picture, "rotation", turn, strip.sample.get_length() * 0.13)
    _print()


func _attach(owner_index: int) -> void:
    if _tagged(owner_index):
        return
    var words: PackedStringArray = _site.game.text.mail_wrong
    if held < 0 or not _weighed(held):
        _say(words[2], "Error")
    elif masses[held] == masses[owner_index] and _ambiguous():
        _say(_site.game.text.mail_listen, "Tick")
    elif held == owner_index:
        _stop_sample()
        _site.mark(1 << (_site.TAGGED + held))
        held = -1
        sides = [Side.OFF, Side.OFF, Side.OFF]
        _line = ""
        _site.game.audio.get_node("Reward").play()
        for i in masses.size():
            if not _tagged(i):
                return
        finished.emit()
    else:
        if masses[held] == masses[owner_index]:
            _site.mark(1 << (_site.REJECTED + held))
        _say(words[1 if masses[held] == masses[owner_index] else 0], "Error")


func _still() -> bool:
    var prefs := get_tree().get_first_node_in_group(&"player_preferences")
    return prefs and prefs.values.motion


func _write(label: Label, text: String) -> void:
    label.text = Paragraph.balance(label, text)


func _print() -> void:
    if not visible:
        return
    for i in _labels.size():
        var item := tag_order[i]
        _write(_labels[i].get_node("Text"), tags[item])
        _labels[i].get_node("Mass").text = unit(masses[item])
        _labels[i].get_node("Done").visible = _tagged(item)
        _labels[i].get_node("Pencil").visible = held >= 0 and held != item and masses[item] == masses[held] and not _tagged(item) and _site.has(1 << (_site.REJECTED + held))
        _labels[i].modulate.a = 0.5 if _tagged(item) else 1.0
        _labels[i].get_node("Frame").visible = row == Row.TAGS and column == i
    for i in _capsules.size():
        var card: Node = _capsules[i]
        var printed := _heard(i) and not _tagged(i)
        card.get_node("Icon").visible = _found(i) and held != i and not printed
        card.get_node("Print").visible = printed
        card.get_node("OnScale").visible = held == i
        card.get_node("Mass").text = unit(masses[i]) if _weighed(i) else "?"
        card.modulate = resting if not _found(i) or _tagged(i) else Color.WHITE
        card.get_node("Done").visible = _tagged(i)
        card.get_node("Frame").visible = row == Row.CAPSULES and column == i
    $Desk/Beam/Near/Capsule.visible = held >= 0
    for i in _weights.size():
        _weights[i].get_node("Mass").text = unit(loads[i])
        _weights[i].get_node("Frame").visible = row == Row.WEIGHTS and column == i
    $Desk/Even.visible = held >= 0 and difference() == 0
    _write($Desk/Even, "평형")
    $Desk/Talk.visible = not _line.is_empty()
    _write($Desk/Talk/Speaker, _line.get_slice("|", 0).get_slice("@", 0))
    _write($Desk/Talk/Line, _line.get_slice("|", 1))
    $Desk/Commands/Pick.assign("E", ["추 옮기기", "올리고 내리기", "꼬리표 붙이기"][row])


## 접시와 그 위의 추가 함께 기운다. 연출을 끄면 바로 제자리에 놓인다.
func _settle(at_once := false) -> void:
    var gap := difference()
    var angle := 0.0 if gap == 0 else -signf(gap) * deg_to_rad(lerpf(tilt * 0.4, tilt, minf(absf(gap) / 900.0, 1.0)))
    if _swing:
        _swing.kill()
    if at_once or _still():
        _lean(angle)
        return
    _swing = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    _swing.tween_method(_lean, $Desk/Beam/Bar.rotation, angle, swing)


func _lean(angle: float) -> void:
    $Desk/Beam/Bar.rotation = angle
    $Desk/Beam/Needle.rotation = angle
    for i in 2:
        var hook: Marker2D = $Desk/Beam/Bar.get_child(i)
        _pans[i].position = $Desk/Beam/Bar.position + hook.position.rotated(angle)
    var filled := [0, 0]
    for i in _weights.size():
        if sides[i] == Side.OFF:
            _weights[i].position = _tray[i]
            continue
        var pan := 0 if sides[i] == Side.NEAR else 1
        var slots: Node = _pans[pan].get_node("Slots")
        var place: Marker2D = slots.get_child(filled[pan])
        filled[pan] += 1
        _weights[i].position = $Desk/Beam.position + _pans[pan].position + slots.position + place.position - _weights[i].size * Vector2(0.5, 1.0)
