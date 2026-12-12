extends Sprite2D
## 손잡이가 홈을 지나면 단말기 안에 불이 들어온다. 역방향도 현재 자세에서 시작한다.
@export_range(0.12, 0.36, 0.01, "suffix:s") var shift_time := 0.24
@export var daylight := Color(1, 0.58, 0.29)
@export var memory := Color(0.18, 1, 1)
@onready var light: Sprite2D = $"../Light"
@onready var _size := light.scale
var _target := -1
var _motion: Tween


func switch_to(active: bool) -> void:
    var next := hframes * vframes - 1 if active else 0
    if _target == next:
        return
    var tint := memory if active else daylight
    var first := _target < 0
    _target = next
    if _motion:
        _motion.kill()
    if first or next == frame:
        frame = next
        light.modulate = tint
        light.scale = _size
        return
    var seconds := shift_time * clampf(float(abs(next - frame)) / (hframes * vframes - 1), 0.4, 1.0)
    _motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _motion.tween_property(self, "frame", next, seconds)
    _motion.parallel().tween_property(light, "modulate", tint, seconds * 0.53).set_delay(seconds * 0.47)
    _motion.parallel().tween_property(light, "scale", _size * 0.4, seconds * 0.52)
    _motion.tween_property(light, "scale", _size * 1.16, seconds * 0.4)
    _motion.tween_property(light, "scale", _size, seconds * 0.6)
