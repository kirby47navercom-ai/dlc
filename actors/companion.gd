extends Sprite2D
## 연계 오라와 작업대의 기준점은 고정한다. 표정과 날갯짓은 Sprite2D의 원화만 바꾼다.
@export_group("태엽 날개")
@export var drawings: SpriteFrames
@export_range(1.0, 1.5, 0.05) var pursuit_rate := 1.45
## 날개가 아래까지 내려간 두 구간은 펼칠 때까지 이어서 재생한다.
@export var downstrokes: Array[Vector2i] = [Vector2i(9, 15), Vector2i(22, 27)]
@export_group("추종")
@export_range(0.06, 0.36, 0.01, "suffix:s") var follow_delay := 0.18
@export_range(0, 12, 0.5, "suffix:°") var bank_degrees := 8.0
@export_range(0.02, 0.2, 0.01, "suffix:s") var bank_response := 0.08
@export_range(0, 55, 1, "suffix:px") var turn_margin := 22.0
@export_range(180, 280, 1, "suffix:px") var overhead := 235.0
@export_group("부유와 대화")
@export_range(0.4, 4, 0.1, "suffix:s") var hover_period := 1.6
@export_range(0, 10, 0.5, "suffix:px") var hover_height := 5.0
@export_range(0.1, 0.5, 0.01, "suffix:s") var nod_time := 0.24
@export_range(0, 7, 0.5, "suffix:°") var nod_degrees := 4.0

const Film = preload("res://growth/film/frames.tres")
var _stage := 4
var _answer_pending := false
var _motion := &"flight"
var _cell := 0
var _elapsed := 0.0
var _center := Vector2.ZERO
var _velocity := Vector2.ZERO
var perch_time := 0.0
var _perch := Vector2.ZERO
var _phase := 0.0
var _nod := 0.0
var _line := ""
@onready var _lens := get_node_or_null("Gold") as Sprite2D


func _ready() -> void:
    _start(&"flight")


func _start(action: StringName) -> void:
    _motion = action
    _cell = 0
    _elapsed = 0.0
    _present()


func _present() -> void:
    var action := &"owl_turn" if _motion == &"turn" else _motion
    var frame: int = Film.sample(action, _cell, drawings.get_frame_count(_motion), _stage)
    texture = drawings.get_frame_texture(_motion, frame)
    if not _lens:
        return
    # 정면을 지나거나 눈을 감는 동안 광점이 눈 밖으로 튀지 않게 한다.
    if _motion in [&"turn", &"answer"]:
        var end := drawings.get_frame_count(_motion) - 1
        _lens.modulate.a = 1.0 - smoothstep(0.0, end * 0.2, mini(frame, end - frame))
    else:
        _lens.modulate.a = 0.0 if _motion == &"rest" else 1.0


func _face(left: bool) -> void:
    flip_h = left
    if _lens:
        _lens.position.x = -absf(_lens.position.x) if left else absf(_lens.position.x)


func _wings_down() -> bool:
    if _motion == &"flight":
        for segment in downstrokes:
            if _cell >= segment.x and _cell <= segment.y:
                return true
    return false


func _advance(delta: float, speed: float, left: bool) -> void:
    if _motion != &"turn" and not _wings_down():
        if left != flip_h:
            _start(&"turn")
        elif _answer_pending and _motion == &"flight":
            _answer_pending = false
            _start(&"answer")
    if left != flip_h or _answer_pending:
        speed = 1.0
    var rate := lerpf(1.0, pursuit_rate, speed) if _motion == &"flight" else 1.0
    _elapsed += delta * drawings.get_animation_speed(_motion) * rate
    while _elapsed >= drawings.get_frame_duration(_motion, _cell):
        _elapsed -= drawings.get_frame_duration(_motion, _cell)
        _cell += 1
        if _motion == &"turn" and _cell == drawings.get_frame_count(&"turn") / 2:
            _face(left)
        if _cell == drawings.get_frame_count(_motion):
            _cell = 0
            if not drawings.get_animation_loop(_motion):
                _start(&"flight")
                return
        _present()


func reset_flight() -> void:
    _start(&"flight")
    _center = position
    _velocity = Vector2.ZERO
    _phase = 0.0
    _nod = 0.0
    _line = ""
    _answer_pending = false
    rotation = 0.0
    _face(false)


# 임계 감쇠 스프링의 해. 매 프레임 목표가 바뀌어도 이전 속도를 그대로 이어간다.
func _pursue(target: Vector2, delta: float) -> void:
    var omega := 2.0 / follow_delay
    var decay := exp(-omega * delta)
    var gap := _center - target
    var step := (_velocity + omega * gap) * delta
    _center = target + (gap + step) * decay
    _velocity = (_velocity - omega * step) * decay


func set_perch(at: Vector2, duration: float) -> void:
    _perch=at
    perch_time=duration


func acknowledge() -> void:
    _nod=nod_time
    _answer_pending=true


func follow(delta: float, hero, distance: Vector2, limits: Vector2, expressive: bool,
        talk: Control, sleeping := false) -> void:
    var stage: int = hero.film_stage()
    if _stage != stage:
        _stage = stage
        _present()
    var offset := Vector2(-distance.x, distance.y)
    if hero.mobility:
        offset.x *= hero.facing
    if sleeping:
        offset = Vector2(-82, -85)
    var target: Vector2 = hero.position + offset
    if perch_time>0:
        perch_time=maxf(0,perch_time-delta)
        if sleeping or talk.visible or absf(_perch.x-hero.position.x)>305 or absf(_perch.y-hero.position.y)>335:
            perch_time=0
        else:
            target=_perch
    target.x = clampf(target.x, limits.x, limits.y)
    modulate = Color(0.61, 0.61, 0.67) if sleeping else Color.WHITE
    if not hero.mobility:
        position = target
        reset_flight()
        return
    _pursue(target, delta)
    var bank := 0.38
    var left := flip_h
    position = _center
    if not sleeping:
        _phase = fmod(_phase + delta * TAU / hover_period, TAU)
        position.y += sin(_phase) * hover_height
        # 방향키가 아니라 탐정이 실제로 반대편에 왔을 때 돌아본다.
        var dx: float = hero.position.x - position.x
        if absf(dx) > turn_margin:
            left = dx < 0.0
        # 방향을 바꾸는 도중에도 탐정의 얼굴을 가로지르지 않게 한다.
        var passing := 1.0 - smoothstep(turn_margin, maxf(distance.x, turn_margin + 1), absf(dx))
        position.y = lerpf(position.y, minf(position.y, hero.position.y - overhead), passing)
        bank = deg_to_rad(bank_degrees) * clampf(_velocity.x / hero.walk_speed, -1.0, 1.0)
    if not sleeping and hero.has_node("Traversal"):
        var weight: float = hero.traversal.wing_blend()
        if weight > 0.0:
            var near_foot: Vector2 = hero.position + Vector2(-hero.facing*14.0, 43.0)
            position = position.lerp(near_foot, weight)
            # 발 앞을 가로지르지 않고 코트의 바깥쪽으로 파고든다.
            position.x -= hero.facing * 62.0 * sin(PI * weight)
            bank *= 1.0 - weight
    var speaking: bool = expressive and not sleeping and talk.visible and talk.get_node("Owl").visible
    var text: String = talk.get_node("Body").text if speaking else ""
    if text != _line:
        _line = text
        _nod = nod_time if speaking else 0.0
        _answer_pending = speaking
    if sleeping or not expressive:
        _face(left)
        _start(&"rest" if sleeping else &"flight")
    else:
        if _motion == &"rest":
            _start(&"flight")
        _advance(delta, clampf(_velocity.length() / hero.walk_speed, 0.0, 1.0), left)
    if _nod > 0.0:
        _nod = maxf(0.0, _nod - delta)
        var tilt := deg_to_rad(nod_degrees) * sin(PI * _nod / nod_time)
        bank += -tilt if flip_h else tilt
    rotation = lerp_angle(rotation, bank, 1.0 - exp(-delta / bank_response))
