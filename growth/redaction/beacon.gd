extends Marker2D
## 조사할 자리는 바닥에, 흔적은 설비 표면에 둔다. 지나가는 동안 설비가 나타나거나 사라지지 않는다.
@export var radius := 102.0
@export_node_path("Sprite2D") var fixture: NodePath
@export var take_record := false
@onready var item: Sprite2D = get_node(fixture)
@onready var _trace: Line2D = item.get_node("Trace")
var _time := 0.0


func _ready() -> void:
    set_process(false)
    hide()


func mount(active: bool, spent: bool, animate: bool) -> void:
    visible = active
    item.visible = not (take_record and spent)
    _trace.visible = active
    _trace.modulate.a = 0.76
    set_process(active and animate)


func nearby(hero: CharacterBody2D) -> bool:
    return is_visible_in_tree() and hero.is_on_floor() and hero.global_position.distance_to(global_position) <= radius


func anchor() -> Vector2:
    var here := item.get_global_transform_with_canvas().origin
    here.y = minf(here.y - 108, get_global_transform_with_canvas().origin.y - 215)
    return here


func _process(delta: float) -> void:
    _time = fmod(_time + delta, 3.0)
    _trace.modulate.a = 0.55 + 0.39 * cos(_time * TAU / 3.0)
