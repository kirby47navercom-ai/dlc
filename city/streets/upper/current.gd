@tool
extends Node2D
## 원점은 배기구, Tip은 상승이 끝나는 위치다. 시각 효과와 판정 범위가 항상 같다.
@export_range(48,220) var radius := 102.0
@export_group("복원된 상승로")
@export var discoveries: PackedStringArray
@export var motor := false
@export var leads_to := ""
@export var approach := ""
@export_node_path("StaticBody2D") var landing: NodePath
@export var warmth := Color("ffe68c")
var active := false
var ready_path := false
var _calm := false


func _ready() -> void:
    _align()
    if not Engine.is_editor_hint():
        add_to_group(&"steam_columns")
        enable(false)
        set_process(false)


func restore(state, calm: bool, pixel: bool) -> void:
    if discoveries.is_empty():
        enable(state.research.proved("cool"))
        return
    var deck := get_node(landing)
    ready_path = state.research.proved("cool") and (not motor or state.field_skill("OC_SPEED"))
    for fact in discoveries:
        ready_path = ready_path and state.research.proved(fact)
    visible = ready_path
    _calm = calm
    # A temporary echo is a foothold, not a permanent outlet.
    enable(ready_path and (deck.layer == 0 or (deck.layer == 1) == pixel))
    $Air.self_modulate = warmth
    $Light.modulate = Color(warmth,.28 if _calm else .46)
    $Vent.modulate = Color.WHITE if active else Color("776b66b0")
    queue_redraw()


func hint() -> String:
    if active:
        return approach
    return "T   도트 발판으로 전환" if get_node(landing).layer == 1 else "T   선화 발판으로 전환"


func push(speed: float) -> Vector2:
    return Vector2.UP.rotated(global_rotation) * speed


func enable(on: bool) -> void:
    active = on
    $Air.emitting = on and not _calm
    $Mist.emitting = on and not _calm
    $Light.visible = on
    $Vent.modulate = Color.WHITE if on else Color(0.58,0.56,0.54,0.85)


func _process(_delta: float) -> void:
    if Engine.is_editor_hint():
        _align()


func _align() -> void:
    var height := maxf(80.0,-$Tip.position.y)
    $Vent.rotation = -rotation
    $Air.lifetime = height / $Air.initial_velocity_max
    $Air.emission_rect_extents = Vector2(radius * 0.86,4.0)
    $Mist.lifetime = height / $Mist.initial_velocity_max
    $Mist.emission_rect_extents = Vector2(radius * 0.43,3.0)
    $Light.scale = Vector2(radius*2.5/128.0,height*1.32/128.0)
    $Light.position.y = -height * 0.46
    if Engine.is_editor_hint():
        queue_redraw()


func _draw() -> void:
    if discoveries.is_empty() or (not active and not Engine.is_editor_hint()):
        return
    # Arrows remain in reduced motion. The same Tip controls the stream,
    # the hand-painted direction marks and the actual point of release.
    for y in range(83,int(-$Tip.position.y),236):
        for step in 2:
            var p := Vector2(0,-y-step*18)
            var arrow := PackedVector2Array([p+Vector2(-23,12), p, p+Vector2(23,12)])
            draw_polyline(arrow,Color("553728b8"),8.5,true)
            draw_polyline(arrow,warmth,4.25,true)


func contains(point: Vector2) -> bool:
    if not active or not is_visible_in_tree():
        return false
    var local := to_local(point)
    return absf(local.x) <= radius and point.y <= global_position.y + 18.0 and local.y >= $Tip.position.y
