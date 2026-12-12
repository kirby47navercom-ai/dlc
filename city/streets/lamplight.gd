extends Node2D
## 복구한 가로등의 유리와 그 아래 비치는 빛에 같은 밝기 변화를 적용한다.

@export_range(0.0, 0.1, 0.005) var intensity := 0.06
@export_range(1.0, 6.0, 0.1, "suffix:s") var period := 2.8
var _angle := 0.0


func _ready() -> void:
    _angle = fposmod(global_position.x * 0.012, TAU)
    visibility_changed.connect(_sync)
    _sync()


func _sync() -> void:
    set_process(is_visible_in_tree())


func _process(delta: float) -> void:
    _angle = fposmod(_angle + delta * TAU / period, TAU)
    var value := 1.0 + intensity * (0.78 * sin(_angle) + 0.22 * sin(3.0 * _angle))
    for globe: Sprite2D in get_children():
        globe.self_modulate = Color(value, value, value, 1.0)
