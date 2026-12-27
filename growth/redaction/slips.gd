extends Control
## 관 번호와 소인 시각을 함께 대조한다. 추적은 현재 한 장과 같은 관만 짚는다.
signal input_key(key: int)
const Archive = preload("res://growth/redaction/archive.tres")
const Typeset := preload("res://interface/language/typeset.gd")
@export_range(1,5) var point_step := 4
@export_range(15,75) var pin_offset := 30.0
@export var tube_inks := PackedColorArray([Color("234c71"),Color("66502d"),Color("7a3825")])
@onready var _prefs := get_tree().get_first_node_in_group(&"player_preferences")
var columns := Vector2i(0,0)
var row := 0
var orders := [[0,1,2],[0,1,2]]
var magnify := false
var assist := false
var slower := false
var _shift: Tween
@onready var rows := [$Glass,$Press]


func _ready() -> void:
    for i in 2:
        for j in 3:
            _card(i,j).get_node("Pick").pressed.connect(_pick.bind(i,j))


func _card(i: int, j: int) -> Control:
    return rows[i].get_node("Slip%d" % j)


func start(state, fresh: bool) -> void:
    if fresh:
        row = 0
        columns = Vector2i.ZERO
        for group in orders:
            group.shuffle()
        # 시작하자마자 E만 누르면 맞는 조합은 피한다.
        if Archive.matches(orders[0][0],orders[1][0]):
            orders[1].push_back(orders[1].pop_front())
    assist = state.has("SYS_ECHO") or state.has("MOV_WIRE") or state.has("ANI_04") or state.linked("ANI")
    slower = state.linked("ANI")
    magnify = false
    for i in 2:
        var data: PackedStringArray = Archive.sent if i == 0 else Archive.received
        for j in 3:
            var fields := data[orders[i][j]].split("|")
            var slip := _card(i,j)
            slip.get_node("Code").text = fields[0]
            var tube := fields[0].to_int()
            slip.get_node("Stamp/Print/Tube").text = str(tube)
            slip.get_node("Stamp/Print").modulate = tube_inks[posmod(tube-1,tube_inks.size())]
            slip.get_node("Time").text = fields[1]
            slip.get_node("Memo").text = fields[2]
    _select(true)


func reading(step: int) -> void:
    for i in 2:
        Typeset.reading_line(rows[i].get_node("Mode"),step,2)
        for j in 3:
            var slip := _card(i,j)
            Typeset.reading_line(slip.get_node("Number"),step,2)
            Typeset.reading_line(slip.get_node("Code"),step,point_step)
            Typeset.reading_line(slip.get_node("Time"),step,point_step)
            Typeset.reading_line(slip.get_node("Memo"),step,point_step)


func _pick(i: int, j: int) -> void:
    row = i
    columns[row] = j
    _select(false)
    input_key.emit(KEY_NONE)


func _select(snap: bool) -> void:
    if _shift: _shift.kill()
    snap = snap or (_prefs and _prefs.values.motion)
    if not snap:
        _shift = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    var reference: String = _card(row,columns[row]).get_node("Code").text
    for i in 2:
        rows[i].get_node("Cursor").visible = row == i
        var pin := get_node("Pin%d" % i) as TextureRect
        var center := _card(i,columns[i]).get_rect().get_center().x
        var limit := center + (pin_offset if i else -pin_offset) - pin.size.x * 0.5
        if snap:
            pin.position.x = limit
        else:
            _shift.tween_method(_move_pin.bind(pin),pin.position.x,limit,0.16)
        for j in 3:
            var slip := _card(i,j)
            var current := j == columns[i]
            var active := current and i == row
            slip.get_node("Chosen").visible = current
            slip.get_node("Chosen").modulate = Color.WHITE if active else Color("c28965")
            slip.get_node("Chosen").position = Vector2(-6,-6) if active else Vector2(-3,-3)
            slip.get_node("Chosen").size = slip.size + Vector2.ONE * (12 if active else 6)
            slip.get_node("Stamp/Tick").visible = current
            var target := Vector2.ONE * (1.029 if active else 1.0)
            if snap:
                slip.scale = target
            else:
                _shift.tween_property(slip,"scale",target,0.14)
            var same: bool = magnify and (active or (row != i and slip.get_node("Code").text == reference))
            slip.get_node("Stamp/Match").visible = same
            slip.modulate = Color("d2c9bd") if magnify and not current and not same else Color.WHITE
            slip.get_node("Code").add_theme_color_override("font_color",Color("07524e") if same else Color("243648"))
    _thread()


func _move_pin(at: float, pin: TextureRect) -> void:
    pin.position.x = at
    _thread()


func _thread() -> void:
    var start: Vector2 = $Pin0.get_rect().get_center()
    var end: Vector2 = $Pin1.get_rect().get_center()
    var turn := Vector2((end.x - start.x) * 0.08, (end.y - start.y) * 0.45)
    $Thread.points = PackedVector2Array([start,start + turn,end - turn,end])


func key(code: int) -> int:
    match code:
        KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT:
            columns[row] = posmod(columns[row] + (-1 if code in [KEY_A,KEY_LEFT] else 1), 3)
        KEY_W, KEY_UP, KEY_S, KEY_DOWN, KEY_SPACE:
            row = 1 - row
        KEY_Q, KEY_F, KEY_R:
            magnify = assist and not magnify
        KEY_E:
            return 1 if Archive.matches(orders[0][columns.x],orders[1][columns.y]) else -1
        _:
            return 0
    _select(false)
    return 0


func tip() -> String:
    if magnify:
        return "밑줄은 같은 관 번호를, 붉은 책갈피는 선택한 두 장을 가리킨다."
    return "윗줄과 아랫줄에서 한 장씩 고른다. 같은 시각만으로는 부족하다."


func keys() -> Array:
    return [["W/S","송수신 전환"],["A/D","우편 선택"]]


func action() -> String:
    return "대조"


func aid() -> String:
    return ("원본 보기" if magnify else "관 추적") if assist else ""
