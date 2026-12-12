extends Node2D
## 씬에서 고가 난간과 출발점, 기류의 끝을 편집한다. 카메라는 세계 좌표를 따른다.


func refresh(state, visited: int, pixel: bool) -> void:
    for deck in $Decks.get_children():
        deck.align_layer(pixel,state.research.proved("bridge"))
    var echoes:=0
    for i in 3:
        echoes+=int(state.has("ACH_COUNTER%d"%(i+1)))
    for site in $Records.get_children():
        site.refresh(state.research,visited,echoes)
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


func toward(id: String, actor: CharacterBody2D) -> Node2D:
    var spot: Node2D=$Records.get_node_or_null(NodePath(id))
    if not spot or not spot.visible:
        return null
    var steps: PackedStringArray=spot.waypoints
    var next: Node2D=spot
    for i in range(steps.size()-1,-1,-1):
        var part: Node2D=get_node_or_null(NodePath(steps[i]))
        if not part:
            continue
        var dx:=absf(actor.global_position.x-part.global_position.x)
        var dy:=absf(actor.global_position.y-part.global_position.y)
        var marker:=part is Marker2D
        var span:=126.0 if marker else float(part.width)*.5+16.0
        if dx<=span and dy<=(202.0 if marker else 23.0):
            return next
        next=part
    return next
