@tool
extends Node2D
## 원점은 배기구, Tip은 상승이 끝나는 위치다. 시각 효과와 판정 범위가 항상 같다.
@export_range(48,220) var radius := 102.0
var active := false


func _ready() -> void:
    _align()
    if not Engine.is_editor_hint():
        add_to_group(&"steam_columns")
        enable(false)


func enable(on: bool) -> void:
    active = on
    $Air.emitting = on
    $Mist.emitting = on
    $Light.visible = on
    $Vent.modulate = Color.WHITE if on else Color(0.58,0.56,0.54,0.85)


func _process(_delta: float) -> void:
    if Engine.is_editor_hint():
        _align()


func _align() -> void:
    var height := maxf(80.0,-$Tip.position.y)
    $Air.lifetime = height / $Air.initial_velocity_max
    $Air.emission_rect_extents = Vector2(radius * 0.86,4.0)
    $Mist.lifetime = height / $Mist.initial_velocity_max
    $Mist.emission_rect_extents = Vector2(radius * 0.43,3.0)
    $Light.scale = Vector2(radius*2.5/128.0,height*1.32/128.0)
    $Light.position.y = -height * 0.46


func contains(point: Vector2) -> bool:
    if not active or not is_visible_in_tree():
        return false
    var local := to_local(point)
    return absf(local.x) <= radius and local.y <= 18 and local.y >= $Tip.position.y
