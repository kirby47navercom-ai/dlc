extends Node2D
## 구역의 첫 걸음과 멀리 다시 열린 균열을 봉투의 궤적으로 가리킨다.
@export_range(0.35,1.4) var duration := 0.84
@export_range(110,600) var distance := 370.0
@export_range(12,110) var rise := 54.0
@export_range(0.04,0.15) var delay := 0.077
@export_range(0,0.5,0.01,"suffix:s") var after_light := 0.31
var _breeze: Tween
var _start: Vector2
var _flight: Vector2


func _ready() -> void:
    cancel()


func cancel() -> void:
    if _breeze: _breeze.kill()
    hide()


func fly(origin: Vector2, target: Vector2, entering := false) -> void:
    cancel()
    if origin.distance_to(target) < 64.0: return
    _start = origin
    _flight = (target-origin).limit_length(distance)
    show()
    _breeze = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    for i in get_child_count():
        _drift(0,i)
        _breeze.tween_method(_drift.bind(i),0.0,1.0,duration).set_delay(i*delay + (after_light if entering else 0.0))
    _breeze.chain().tween_callback(hide)


func _drift(t: float, i: int) -> void:
    var leaf := get_child(i) as Sprite2D
    var wave := sin(t * PI)
    var wind := -wave * (rise + i*13) + 8.0 * sin(TAU*t+i)
    leaf.global_position = _start + t * _flight + Vector2(0,wind)
    leaf.rotation = signf(_flight.x) * (t+0.15*i-0.32)
    leaf.modulate.a = clampf(wave * 1.95,0,1)
