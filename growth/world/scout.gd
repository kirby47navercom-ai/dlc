extends Node2D
## A trail points to a real, uncollected object. Flashing the lens and
## sending Otto scout the street. Only ordinary contact can claim a seam.
@export_group("부엉이 정찰")
@export_range(.7,3.0,.05,"suffix:s") var visit := 1.65
@export_range(320,1700,10,"suffix:px") var nearby := 1120.0
@export var teal := Color("9afff2")
@export_group("금빛 반사")
@export_range(.6,2.6,.05,"suffix:s") var duration := 1.35
@export_range(120,590,5,"suffix:px") var reach := 396.0
@export var brass := Color("ffce55")
@export var ink := Color("62432a")
@onready var field := get_parent()
var target := Vector2.INF
var perch := Vector2.INF
var _site: Node2D
var _treasure := ""
var _time := 0.0
var _flight := 0.0
var _quiet := false


func _ready() -> void:
    reset()


func reset() -> void:
    _site = null
    _treasure = ""
    target = Vector2.INF
    perch = Vector2.INF
    _time = 0
    _flight = 0
    hide()
    set_process(false)


func _wake() -> void:
    var prefs = field.game.hud.preferences
    _quiet = prefs != null and (prefs.values.motion or prefs.values.soft_light)
    show()
    set_process(true)
    queue_redraw()


func _seam(i: int) -> bool:
    var site: Node2D = field._rifts[i]
    return site.is_visible_in_tree() and site.modulate.a > .05 and not (int(field.area.mask) & (1 << i))


func glint() -> void:
    if field.zone < 0 or not field.state.field_skill("OC_GOLD"):
        return
    var game = field.game
    var hero: Vector2 = game.hero.global_position
    _time = 0.0
    _site = null
    _treasure = ""
    target = Vector2.INF
    var best := INF
    # Gold seams take precedence over other optional finds. A hidden
    # bridge, emergency seam or unexamined story lead is never a shortcut.
    for i in mini(4,field._rifts.size()):
        if not field.state.linked("GFX") or not (int(field.area.gold) & (1 << i)) or not _seam(i):
            continue
        var spot: Node2D = field._rifts[i]
        var dist := hero.distance_to(spot.global_position)
        if dist < best:
            target = spot.source()
            best = dist
            _site = spot
    if not _site:
        for tag in game.record.RARE:
            if not tag.begins_with("%d:" % field.zone) or game.record.has(tag):
                continue
            var id: String = tag.get_slice(":",1)
            if id == "echo" or game._needs(id):
                continue
            if id == "safe" and not (game.record.has("1:echo") and game.record.has("2:echo")):
                continue
            if id == "delivery" and not game.record.has("1:asked"):
                continue
            if id == "chest" and not field.state.has("SYS_REVERT"):
                continue
            var spot: Node2D = game.points.get_node_or_null(NodePath(id))
            if not spot or not spot.is_visible_in_tree() or not spot.get_node("Icon").visible or spot.get_node("Icon").modulate.a < .05:
                continue
            var dist := hero.distance_to(spot.global_position)
            if dist < best:
                target = spot.get_node("Icon").global_position
                best = dist
                _site = spot
                _treasure = tag
    if _site:
        _time = duration
        _wake()
    else:
        queue_redraw()


func scout() -> void:
    if field.zone < 0 or not field.state.field_skill("OC_AUTO"):
        return
    var game = field.game
    if game.mode != game.Mode.FIELD or game.story.carrying_otto(game.record) or not game.owl.visible:
        return
    var feet: Vector2 = game.hero.global_position
    var upper := Vector2.INF
    var best := nearby
    for i in mini(4,field._rifts.size()):
        if not _seam(i):
            continue
        var site: Node2D = field._rifts[i]
        var dest: Vector2 = site.source()
        var d := dest.distance_to(feet)
        if dest.y < feet.y-145 and d < best:
            best = d
            upper = dest
    if not upper.is_finite():
        for deck in game.roofs.get_node("Decks").get_children():
            if not deck.available or deck.global_position.y > feet.y - 135:
                continue
            var d := feet.distance_to(deck.global_position)
            if d < best:
                best = d
                upper = deck.global_position
    if not upper.is_finite():
        game.owl.acknowledge()
        return
    var limit: Vector2 = $Reach.position.abs()
    var gap := upper - feet
    perch = feet + Vector2(clampf(gap.x,-limit.x,limit.x),maxf(-limit.y,gap.y-54))
    _flight = visit
    _wake()


func _process(delta: float) -> void:
    var game = field.game
    if not field.active or field.zone < 0 or game.mode != game.Mode.FIELD or field.panel_open():
        reset()
        return
    if _time > 0:
        _time -= delta
        if _time <= 0 or not is_instance_valid(_site) or not _site.is_visible_in_tree() or _site.modulate.a < .05 \
                or (_treasure and (game.record.has(_treasure) or game._needs(_treasure.get_slice(":",1)))):
            _time = 0
            target = Vector2.INF
    if _flight > 0:
        _flight -= delta
        var d: Vector2 = (perch - game.hero.global_position).abs()
        if d.x > 305 or d.y > 335 or game.story.carrying_otto(game.record) or not game.owl.visible:
            _flight = 0.0
        else:
            var phase := clampf(1.0 - _flight/visit,0.0,1.0)
            var offset := Vector2.ZERO
            if not _quiet:
                var turn := TAU * minf(1.0, phase*1.43)
                offset = Vector2(21.0*sin(turn),-12.0*(1.0-cos(turn)))
            if game.owl.perch_time < .12:
                game.owl.set_perch(perch+offset,.1)
    if _time <= 0 and _flight <= 0:
        reset()
    else:
        queue_redraw()


func _star(point: Vector2, size: float, strength: float, color: Color) -> void:
    for scale_ in [1.32,1.0,.45]:
        var x: float = size*scale_
        var shape := PackedVector2Array()
        for i in 8:
            var v := Vector2.UP.rotated(PI*.25*i) * (x if i%2 == 0 else x*.36)
            shape.append(point + v*Vector2(.78,1))
        draw_colored_polygon(shape,Color(ink if scale_>1 else color if scale_==1 else Color.WHITE,strength))


func _draw() -> void:
    if _flight > 0:
        var t := 1.0-_flight/visit
        var at := to_local(perch)+Vector2.DOWN*59
        _star(at,13.0,1.0 if _quiet else sin(PI*t),teal)
    if _time <= 0:
        return
    var origin: Vector2 = to_local(field.game.hero.global_position) + $Start.position
    var end := to_local(target)
    var gap := (end-origin).limit_length(reach)
    var t := clampf(1.0-_time/duration,0.0,1.0)
    var fade := 1.0 if _quiet else smoothstep(0.0,.08,t)*(1.0-smoothstep(.68,1.0,t))
    var progress := 1.0 if _quiet else 1.0-pow(1.0-minf(1.0,t*1.62),2.0)
    var p := origin + gap * progress
    var ray := gap.normalized()
    for n in range(1,6):
        if n*16 > gap.length()*progress:
            break
        var dot := p - ray*(n*16)
        draw_circle(dot,6.6-n*.58,Color(ink,fade*.8),true,-1,true)
        draw_circle(dot,5.2-n*.58,Color(brass,fade),true,-1,true)
    _star(p,25.0,fade,brass)
