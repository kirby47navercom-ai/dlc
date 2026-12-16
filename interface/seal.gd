extends TextureRect
## 인쇄면과 글씨의 배율은 도장이 닿는 순간 고정한다. 효과는 테두리 밖에서만 움직인다.
const Typeset := preload("res://interface/language/typeset.gd")
@export_range(0.08,0.4,0.01,"suffix:s") var drop_seconds := 0.12
@export_range(0.08,0.3,0.01,"suffix:s") var pressure_time := 0.18
@export_range(0.2,0.7,0.01,"suffix:s") var spread_time := 0.43
@export_range(1.1,3,0.05) var approach := 2.15
var _press: Tween


func _ready() -> void:
    # The editable Mark rectangle is the space between the die's two stars.
    Typeset.line($Mark, 4.0)


func reset() -> void:
    if _press:
        _press.kill()
    for burst in [$Left,$Right]:
        burst.emitting = false
        burst.hide()
    $Bleed.hide()
    scale = Vector2.ONE
    modulate.a = 1.0


func drop() -> float:
    reset()
    show()
    scale = Vector2.ONE * approach
    _press = create_tween()
    _press.tween_property(self,"scale",Vector2.ONE,drop_seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    return drop_seconds


func impact() -> void:
    reset()
    $Bleed.material.set_shader_parameter("phase",0.0)
    $Bleed.show()
    for burst in [$Left,$Right]:
        burst.show()
        burst.restart()
    _press = create_tween().set_parallel()
    _press.tween_property($Bleed.material,"shader_parameter/phase",1.0,spread_time)
    _press.tween_property(self,"scale",Vector2.ONE * 1.035,0.14).set_delay(pressure_time).set_trans(Tween.TRANS_SINE)
    _press.tween_property(self,"modulate:a",0.0,0.17).set_delay(0.52)
    _press.chain().tween_callback(hide)
