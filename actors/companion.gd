extends Sprite2D
## 위치와 기울기만 바꾼다. 연계 오라와 작업대 안내는 이 노드의 실제 좌표를 따른다.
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

var _center := Vector2.ZERO
var _velocity := Vector2.ZERO
var _phase := 0.0
var _nod := 0.0
var _line := ""
@onready var _lens := get_node_or_null("Gold") as Sprite2D


func reset_flight() -> void:
    _center = position
    _velocity = Vector2.ZERO
    _phase = 0.0
    _nod = 0.0
    _line = ""
    rotation = 0.0
    flip_h = false
    if _lens:
        _lens.position.x = absf(_lens.position.x)


# 임계 감쇠 스프링의 해. 매 프레임 목표가 바뀌어도 이전 속도를 그대로 이어간다.
func _pursue(target: Vector2, delta: float) -> void:
    var omega := 2.0 / follow_delay
    var decay := exp(-omega * delta)
    var gap := _center - target
    var step := (_velocity + omega * gap) * delta
    _center = target + (gap + step) * decay
    _velocity = (_velocity - omega * step) * decay


func follow(delta: float, hero, distance: Vector2, limits: Vector2, expressive: bool,
        talk: Control, sleeping := false) -> void:
    var offset := Vector2(-distance.x, distance.y)
    if hero.mobility:
        offset.x *= hero.facing
    if sleeping:
        offset = Vector2(-82, -85)
    var target: Vector2 = hero.position + offset
    target.x = clampf(target.x, limits.x, limits.y)
    modulate = Color(0.61, 0.61, 0.67) if sleeping else Color.WHITE
    if not hero.mobility:
        position = target
        reset_flight()
        return
    _pursue(target, delta)
    var bank := 0.38
    position = _center
    if not sleeping:
        _phase = fmod(_phase + delta * TAU / hover_period, TAU)
        position.y += sin(_phase) * hover_height
        # 방향키가 아니라 탐정이 실제로 반대편에 왔을 때 돌아본다.
        var dx: float = hero.position.x - position.x
        if absf(dx) > turn_margin:
            flip_h = dx < 0.0
            if _lens:
                _lens.position.x = -absf(_lens.position.x) if flip_h else absf(_lens.position.x)
        # 방향을 바꾸는 도중에도 탐정의 얼굴을 가로지르지 않게 한다.
        var passing := 1.0 - smoothstep(turn_margin, maxf(distance.x, turn_margin + 1), absf(dx))
        position.y = lerpf(position.y, minf(position.y, hero.position.y - overhead), passing)
        bank = deg_to_rad(bank_degrees) * clampf(_velocity.x / hero.walk_speed, -1.0, 1.0)
    var speaking: bool = expressive and not sleeping and talk.visible and talk.get_node("Owl").visible
    var text: String = talk.get_node("Body").text if speaking else ""
    if text != _line:
        _line = text
        _nod = nod_time if speaking else 0.0
    if _nod > 0.0:
        _nod = maxf(0.0, _nod - delta)
        var tilt := deg_to_rad(nod_degrees) * sin(PI * _nod / nod_time)
        bank += -tilt if flip_h else tilt
    rotation = lerp_angle(rotation, bank, 1.0 - exp(-delta / bank_response))
