extends Sprite2D
## 황동 받침은 움직이지 않고 유리와 빛줄기가 같은 칸에서 돈다.
@export_range(0.1, 0.36, 0.01, "suffix:s") var turn_time := 0.22
@export var notches := Vector4i(0, 16, 32, 48)
@export var loose := Color(1, 1, 1, 0.49)
@export var focused := Color(1, 0.93, 0.46, 0.94)
@onready var ray: Line2D = $"../Ray"
@onready var glint: Sprite2D = $"../Glint"
@onready var _width := ray.width
var _stop := -1
var _move: Tween


func align_to(index: int, solved: bool) -> void:
    var target := notches[index]
    if _stop == target:
        glint.visible = solved and frame == target
        return
    var start := _stop < 0
    _stop = target
    if _move:
        _move.kill()
    if start:
        _aim(float(target))
        _focus(solved)
        return
    glint.hide()
    _move = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _move.tween_method(_aim, float(frame), float(target), turn_time)
    _move.parallel().tween_property(ray, "width", _width * 0.52, turn_time * 0.5)
    _move.tween_callback(_focus.bind(solved))
    _move.tween_property(ray, "width", _width, turn_time * 0.48).set_ease(Tween.EASE_OUT)


func _aim(pose: float) -> void:
    frame = roundi(pose)
    ray.rotation_degrees = 135.0 * pose / notches.w - 90.0


func _focus(solved: bool) -> void:
    ray.default_color = focused if solved else loose
    glint.visible = solved
