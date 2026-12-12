extends Node2D
## 우표와 번짐의 기준은 조사한 물건의 중심이다. 이동하는 카메라와 같은 좌표계를 쓴다.
@export_range(0.22,0.55,0.01,"suffix:s") var duration := 0.35
@export_range(68,160,1) var clearance := 112.0
var _animation: Tween
@onready var _scale: Vector2 = $Stamp.scale
@onready var _tilt: float = $Stamp.rotation


func _ready() -> void:
    cancel()


func cancel() -> void:
    if _animation:
        _animation.kill()
    hide()


func find_at(origin: Vector2, hero: Node2D, printed: bool) -> void:
    cancel()
    global_position = origin
    var gap := origin.x - hero.global_position.x
    var rise: Vector2 = $Rise.position
    var sign_x := signf(gap) if absf(gap) > 1.0 else 1.0
    rise.x = sign_x * maxf(absf(rise.x),clearance - absf(gap))
    var slide := Vector2(sign_x * maxf(0.0,68.0 - absf(gap)),0)
    $Ink.visible = printed
    $Ink.material.set_shader_parameter("phase",0.0)
    $Stamp.position = slide
    $Stamp.rotation = _tilt * sign_x
    $Stamp.modulate.a = 1.0
    $Stamp.scale = _scale
    show()
    _animation = create_tween().set_parallel()
    _animation.tween_property($Ink.material,"shader_parameter/phase",1.0,duration)
    _animation.tween_property($Stamp,"position",rise,duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    _animation.tween_property($Stamp,"rotation",-sign_x*_tilt,duration)
    _animation.tween_property($Stamp,"scale",_scale,duration*0.38).from(_scale * 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    _animation.tween_property($Stamp,"modulate:a",0.0,duration*0.36).set_delay(duration*0.64)
    _animation.chain().tween_callback(hide)
