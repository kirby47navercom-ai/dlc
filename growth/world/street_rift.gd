extends Node2D
## 판정은 Routes의 발 위치를 따른다. 수거하기 전에는 금이 간 표면만 남는다.
@export_range(25, 150, 1, "suffix:px") var reach_above := 96.0
@export var deck_crack: PackedVector2Array
@export var gold := Color(1.0, 0.68, 0.14)
@export var urgent := Color(0.77, 1.0, 1.0)
@onready var _ground: Vector2 = $Crack.position
@onready var _split: PackedVector2Array = $Crack.points
@onready var _ordinary: Color = $Crack.default_color
@onready var _stroke: float = $Crack.width
var _bridge: Node2D
var _deck := false
var _feet := 0.0


func place_on(marker: Marker2D, street: Node2D, floor_y: float) -> void:
    position = marker.position - Vector2(0, 84)
    _feet = global_position.y + 84.0
    _bridge = street.get_node(marker.get_meta("bridge")) if marker.has_meta("bridge") else null
    _deck = marker.position.y < floor_y
    $Crack.position = $DeckSeam.position if _deck else _ground
    $Rim.position = $Crack.position + Vector2.DOWN
    $Crack.points = deck_crack if _deck else _split
    $Rim.points = $Crack.points
    update_bridge()


func tint(rare: bool, rescue: bool, guiding: bool, pixels: int) -> void:
    $Crack.default_color = urgent if rescue else (gold if rare else _ordinary)
    var marked := rare or rescue or guiding
    # 뺏긴 화면에서도 포장 틈이 픽셀 하나보다 가늘어져 사라지지 않는다.
    $Crack.width = maxf(_stroke, pixels * 1.12) * (1.44 if marked else 1.0)
    $Rim.width = $Crack.width + maxf(3.5, pixels * 1.32)
    $Rim.self_modulate.a = 0.99 if marked else 0.7


func update_bridge() -> void:
    modulate.a = 0.0 if is_instance_valid(_bridge) and _bridge.modulate.a < 0.5 else 1.0


func on_pavement() -> bool:
    return not _deck and modulate.a>0.0


func reachable(feet: Vector2) -> bool:
    # 강화된 자석도 발판 아래 도로나 사라진 다리에서는 회수하지 못한다.
    return modulate.a > 0.0 and (not _deck or absf(feet.y - _feet) <= reach_above)


func source() -> Vector2:
    return $Crack.global_position
