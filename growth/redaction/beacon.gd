extends Node2D
## 각 거리 장면의 RedLetter를 옮기면 조사 위치와 알림 위치가 함께 바뀐다.
@export var radius := 102.0
@export var lift := 7.0
var _clock := 0.0


func nearby(hero: Node2D) -> bool:
    return is_visible_in_tree() and hero.global_position.distance_to(global_position) <= radius


func _process(delta: float) -> void:
    if not is_visible_in_tree():
        return
    _clock = fmod(_clock + delta, 40.0)
    $Leaf.position.y = -84.0 + sin(_clock * 2.8) * lift
    $Leaf.rotation = -0.175 + 0.096 * cos(_clock * 1.8)
    $Halo.modulate.a = 0.67 + 0.23 * sin(_clock * 4.0)
    $Leaf/Ink.modulate.a = 0.65 + 0.35 * sin(_clock * 6.0)
