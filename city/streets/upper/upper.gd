extends Node2D
## 씬에서 고가 난간과 출발점, 기류의 끝을 편집한다. 카메라는 세계 좌표를 따른다.


func refresh(state, visited: int, pixel: bool) -> void:
    for deck in $Decks.get_children():
        deck.align_layer(pixel,state.research.proved("bridge"))
    for site in $Records.get_children():
        site.refresh(state.research,visited)
    for vent in $Steam.get_children():
        vent.enable(state.research.proved("cool"))
    for ring in $Hooks.get_children():
        ring.modulate.a = 1.0 if state.has("MOV_WIRE") else 0.44


func nearby(actor: CharacterBody2D) -> Node2D:
    for site in $Records.get_children():
        if site.near(actor):
            return site
    return null


func hook(actor: CharacterBody2D, reach: float) -> Node2D:
    for ring in $Hooks.get_children():
        var d: Vector2 = actor.global_position - ring.global_position
        if absf(d.x) < reach and d.y > 75:
            return ring
    return null


func route(id: String) -> Node2D:
    return $Starts.get_node_or_null(NodePath(id))
