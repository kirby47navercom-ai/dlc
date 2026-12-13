extends Sprite2D
## 구름 천의 위치와 주름은 재질에서, 도르래가 도는 시간은 여기서 조절한다.
@export_range(0.2,2.5,0.01,"suffix:s") var lift_time := 1.18
@export_range(0.0,0.4,0.01,"suffix:s") var slack := 0.16
var lifted := false
var position_on_rail := 0.0
var _delay := 0.0


func _ready() -> void:
    material = material.duplicate()
    set_process(false)


func pull(open: bool, fast: bool) -> void:
    lifted = open
    if fast:
        position_on_rail = float(open)
        _apply()
    elif is_processing() or position_on_rail==float(open):
        return
    _delay = slack
    set_process(position_on_rail!=float(open))


func _process(delta: float) -> void:
    if _delay>0.0:
        _delay = maxf(_delay-delta,0.0)
        return
    position_on_rail = move_toward(position_on_rail,float(lifted),delta/lift_time)
    _apply()
    if position_on_rail==float(lifted): set_process(false)


func _apply() -> void:
    visible = position_on_rail<1.0
    material.set_shader_parameter("opening",position_on_rail)
