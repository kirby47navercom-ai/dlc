extends Control
## 동일한 셔터로 세 영상을 읽는다. 위조본은 네 컷에 한 번만 새 그림을 남긴다.
signal input_key(key: int)
const Pointer := preload("res://interface/keys/pointer.gd")
@export var subjects: Array[StringName] = [&"Courier", &"Guest", &"Baker", &"Maker"]
@export_range(0.4, 1.5) var speed := 1.0
@export_range(0.05, 0.3) var pick_time := 0.14
var forged := -1
var cursor := 0
var held := false
var analyzed := false
var assist := false
var frame := 0
var _phase := 0.0
var _motion: Tween
var _order: Array[StringName] = []
var _reels: Array[Node]


func _ready() -> void:
    _reels = get_children()
    for i in _reels.size():
        _reels[i].get_node("Pick").pressed.connect(_choose.bind(i))
        _reels[i].get_node("Pick").gui_input.connect(_scrub.bind(i))
        _reels[i].get_node("Window/Citizen/Contacts").hide()


func start(state, fresh: bool) -> void:
    if fresh:
        forged = randi_range(0,2)
        _order = subjects.duplicate()
        _order.shuffle()
        cursor = 0
        _phase = 0
        frame = 0
    held = false
    analyzed = false
    assist = state.linked("ANI") or state.has("SYS_THERM") or state.has("SYS_ECHO")
    for i in _reels.size():
        var sprite: AnimatedSprite2D = _reels[i].get_node("Window/Citizen/Walker")
        _reels[i].get_node("Window/Street").position.x = -230 - 32 * i
        sprite.animation = _order[i]
        sprite.pause()
    _select()
    play(0.0)


func _choose(index: int) -> void:
    # Only the separate confirmation button submits a suspect.
    if cursor == index: return
    cursor = index
    _select()
    input_key.emit(KEY_NONE)


func _scrub(event: InputEvent, index: int) -> void:
    var step := Pointer.wheel(event)
    if not step: return
    _reels[index].get_node("Pick").accept_event()
    if cursor != index:
        cursor = index
        _select()
    input_key.emit(KEY_W if step < 0 else KEY_S)


func _select() -> void:
    if _motion: _motion.kill()
    _motion = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    for i in _reels.size():
        var card := _reels[i]
        card.get_node("Pin").visible = i == cursor
        card.get_node("Border").visible = i == cursor
        _motion.tween_property(card,"position:y",4 if i == cursor else 17,pick_time)


func play(delta: float) -> void:
    if not held:
        _phase = fposmod(_phase + delta * speed, 1.0)
        frame = floori(_phase * 24)
    for i in _reels.size():
        var cell := (frame / 4) * 4 if i == forged else frame
        var card := _reels[i]
        var actor: AnimatedSprite2D = card.get_node("Window/Citizen/Walker")
        actor.frame = cell
        var detail := "재생 중"
        if analyzed:
            detail = "초당 6프레임" if i == forged else "초당 24프레임"
        elif held:
            detail = "%02d번 원화" % (cell + 1)
        card.get_node("Counter").text = detail


func key(code: int) -> int:
    match code:
        KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT:
            cursor = posmod(cursor + (-1 if code in [KEY_A,KEY_LEFT] else 1), 3)
            _select()
        KEY_SPACE:
            held = not held
        KEY_W, KEY_UP, KEY_S, KEY_DOWN:
            held = true
            frame = posmod(frame + (-1 if code in [KEY_S,KEY_DOWN] else 1), 24)
            _phase = frame / 24.0
        KEY_Q:
            analyzed = assist
        KEY_E:
            return 1 if cursor == forged else -1
    play(0.0)
    return 0


func tip() -> String:
    if analyzed:
        return "한 통에서만 원화 열여덟 장이 사라졌다."
    if held:
        return "한 컷씩 넘겨도 번호가 그대로인 필름이 있다."
    return "가장 자주 멈칫하는 발걸음을 찾는다."


func keys() -> Array:
    return [["A/D","필름 선택"],["Space","재생" if held else "정지"],["W/S","한 컷씩"]]


func action() -> String:
    return "%d번 지목" % (cursor + 1)


func aid() -> String:
    return "필름 감식" if assist and not analyzed else ""
