extends Node2D
## 판정은 Routes가 정한 자리에 남는다. 가까이 온 노라에게만 바닥 틈에서 우표가 들린다.
@export_range(70, 250, 1, "suffix:px") var raised_at := 130.0
@export_range(250, 600, 1, "suffix:px") var rest_at := 350.0
@onready var _field = get_parent().get_parent()
@onready var _top: Vector2 = $Fragment.position
@onready var _seam: Vector2 = $Crack.position
var _displayed := -1.0


func _ready() -> void:
    visibility_changed.connect(_refresh)
    _refresh()


func _refresh() -> void:
    set_process(is_visible_in_tree())
    if is_processing():
        _process(0.0)


func _process(_delta: float) -> void:
    if not is_instance_valid(_field.game):
        return
    var feet: Vector2 = _field.game.hero.global_position
    var distance := feet.distance_to(to_global(_seam))
    var amount := 1.0 - smoothstep(raised_at, rest_at, distance)
    if is_equal_approx(amount, _displayed):
        return
    _displayed = amount
    $Fragment.position = _seam.lerp(_top, amount)
    $Fragment.self_modulate.a = amount
    $Halo.position = _seam.lerp(_top, amount * 0.86)
    $Halo.self_modulate.a = lerpf(0.32, 0.78, amount)
    $Bits.self_modulate.a = lerpf(0.23, 0.84, amount)
