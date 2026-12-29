extends Node2D
## 씬에서 고가 난간과 출발점, 기류의 끝을 편집한다. 카메라는 세계 좌표를 따른다.
## 이동을 처음 조합하는 길에만 붙이는 안내. 수첩과 같은 발판을 읽는다.
@export_node_path("Node2D") var climb_record:NodePath
@onready var climb:Node2D=get_node_or_null(climb_record) if not climb_record.is_empty() else null
var echo_deck: StaticBody2D
@onready var streams := get_node_or_null("Thermals") as Node2D


func read_wind(lens: bool, calm: bool) -> Node2D:
    if not streams:
        return null
    for draft in streams.get_children():
        draft.enable(lens,calm)
    return streams if lens else null


func refresh(state, visited: int, pixel: bool, calm := false) -> void:
    for deck in $Decks.get_children():
        deck.align_layer(pixel,state.research.proved("bridge"))
    if echo_deck and echo_deck.echo_left <= 0:
        echo_deck = null
    var echoes:=0
    for i in 3:
        echoes+=int(state.has("ACH_COUNTER%d"%(i+1)))
    for site in $Records.get_children():
        site.refresh(state.research,visited,echoes,state.has("UI_GUIDE"),calm)
    for vent in $Steam.get_children():
        vent.restore(state,calm,pixel)
    for ring in $Hooks.get_children():
        ring.modulate.a = 1.0 if state.has("MOV_WIRE") else 0.44


func mark_trail(state, calm: bool) -> void:
    for site in $Records.get_children():
        site.mark(state.has("UI_GUIDE") or state.research.tracking == site.id, calm)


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


func shortcut(id: String, actor: CharacterBody2D) -> Node2D:
    for vent in $Steam.get_children():
        if not vent.ready_path or vent.leads_to != id:
            continue
        if absf(actor.global_position.y - vent.global_position.y) <= 64.0:
            return vent
    return null


func outlet(actor: CharacterBody2D) -> Node2D:
    if actor.is_on_floor():
        for vent in $Steam.get_children():
            if not vent.ready_path:
                continue
            var d: Vector2 = (vent.global_position - actor.global_position).abs()
            if d.x < vent.radius and d.y < 22.0:
                return vent
    return null


func toward(id: String, actor: CharacterBody2D) -> Node2D:
    var spot: Node2D=$Records.get_node_or_null(NodePath(id))
    if not spot or not spot.visible or spot.collected:
        return null
    var entrance := shortcut(id,actor)
    if entrance:
        return entrance
    var next:=foothold(spot,actor)+1
    if next>=spot.waypoints.size():return spot
    return get_node_or_null(NodePath(spot.waypoints[next]))


## 지금 딛고 선 발판이 층을 바꾸면 사라지는가.
func layered_floor(actor:CharacterBody2D) -> bool:
    return _support(actor) != null


func _support(actor:CharacterBody2D) -> StaticBody2D:
    for deck in $Decks.get_children():
        if deck.layer!=deck.Layer.BOTH and deck.available \
                and absf(actor.global_position.x-deck.global_position.x)<=deck.width*.5+16.0 \
                and absf(actor.global_position.y-deck.global_position.y)<=23.0:
            return deck
    return null


func hold_support(actor: CharacterBody2D) -> bool:
    if not actor.is_on_floor():
        return false
    var deck := _support(actor)
    if not deck or deck.echo_left > 0:
        return false
    # Only the platform bearing Nora's weight can carry over. Other
    # platforms on the old layer really disappear at the switch.
    for i in actor.get_slide_collision_count():
        if actor.get_slide_collision(i).get_collider() == deck:
            echo_deck = deck
            deck.keep_print()
            return true
    return false


func tick_echo(delta: float) -> void:
    if echo_deck:
        echo_deck.wear(delta)
        if echo_deck.echo_left <= 0:
            echo_deck = null


func foothold(spot:Node2D,actor:CharacterBody2D) -> int:
    var steps: PackedStringArray=spot.waypoints
    for i in range(steps.size()-1,-1,-1):
        var part: Node2D=get_node_or_null(NodePath(steps[i]))
        if not part:
            continue
        var dx:=absf(actor.global_position.x-part.global_position.x)
        var dy:=absf(actor.global_position.y-part.global_position.y)
        var marker:=part is Marker2D
        var span:=126.0
        if not marker:
            var surface:CollisionShape2D=part.get_node("Surface")
            span=surface.shape.get_rect().size.x*.5+16.0
        if dx<=span and dy<=(202.0 if marker else 23.0):
            return i
    return -1
