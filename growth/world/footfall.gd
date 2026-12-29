extends Node2D
## The alley grate and the cap share a magnetic circuit. A real downward
## strike can reach one existing seam on the same surface, never a rescue.
@export_range(.12,.7,.01,"suffix:s") var travel := .21
@export_range(.15,.8,.01,"suffix:s") var residue := .32
@export_range(10,78,1,"suffix:px") var same_floor := 32.0
@export var gold := Color("ffdc82")
@export var rim := Color("382e35")
@export var metal := Color("caf8fa")
@onready var field := get_parent()
var _age := 0.0
var _radius := 0.0
var _contact := INF
var _return := INF
var _calm := false
var _ring: StringName
var _width := 0.0
var _pending := -1
var _listening := false


func _ready() -> void:
    reset()


func reset() -> void:
    set_process(false)
    hide()
    _ring = &""
    _contact = INF
    _return = INF
    _pending = -1
    _listening = false


func bind() -> void:
    reset()
    var actor: Node = field.game.hero
    if actor.has_signal("struck_floor") and not actor.is_connected("struck_floor",strike):
        actor.connect("struck_floor",strike)


func reach() -> float:
    return absf(($RailReach if field.state.research.proved("iron") else $Reach).position.x - $Source.position.x)


func _active() -> bool:
    var game = field.game
    if _listening:
        return field.active and game.mode in [game.Mode.TALK, game.Mode.FIELD] and not field.panel_open()
    return field.active and game.mode == game.Mode.FIELD and field.state.magnetic_strike() \
        and game.hero.can_move and game.hero.is_visible_in_tree() and not field.panel_open()


func examine(point: Node2D) -> void:
    # While the player reads the exhibit, do not collect a nearby seam.
    reset()
    _listening = true
    var offset: Vector2 = $Listening.position
    var near_right := point.get_global_transform_with_canvas().origin.x > get_viewport_rect().size.x - offset.x - 104.0
    if near_right or field.game.hero.global_position.x > point.global_position.x + 18:
        offset.x = -offset.x
    global_position = point.global_position + offset - $Source.position
    _age = 0
    _calm = field.game.hud.preferences != null and field.game.hud.preferences.values.motion
    _radius = 1.0
    _width = 6.0
    _return = 0.0
    show()
    set_process(true)
    queue_redraw()


func strike(feet: Vector2) -> void:
    if not field.state.magnetic_strike() or not _active():
        return
    reset()
    global_position = feet - Vector2($Source.position.x,0)
    _age = 0.0
    _calm = field.game.hud.preferences != null and field.game.hud.preferences.values.motion
    _radius = reach()
    _width = clampf(field.state.pixels() * .89,3.2,12.0)
    if field.get_node("Rifts").visible and field._mail <= 0:
        for i in mini(4,field._rifts.size()):
            var site: Node2D = field._rifts[i]
            if not site.visible or not site.reachable(feet):
                continue
            var delta := site.global_position + Vector2(0,84) - feet
            if absf(delta.y) <= same_floor and absf(delta.x) < minf(_radius,absf(_contact)):
                _pending = i
                _contact = delta.x
    if field.zone in [2,6] and field.state.can_hear_metal():
        var point = field.game.points.get_node("a")
        var offset: Vector2 = point.global_position - feet
        if point.visible and absf(offset.y) <= same_floor and absf(offset.x) <= _radius \
                and (field.game.has("a") or field.game._needs("a").is_empty()):
            _return = offset.x
            _ring = &"shell" if field.zone == 2 else &"ingot"
    show()
    set_process(true)
    queue_redraw()


func _process(delta: float) -> void:
    if not _active():
        reset()
        return
    _age += delta
    if _pending >= 0 and _age >= travel * absf(_contact) / _radius:
        var site := _pending
        _pending = -1
        # Resolve on contact. A manual pickup, hidden layer or departure
        # during the pulse must still win over an in-flight strike.
        if field._mail <= 0 and not (int(field.area.mask) & (1<<site)) \
                and absf(field.game.hero.global_position.y-global_position.y) <= same_floor:
            field.collect(site)
    if _ring and _age >= travel * absf(_return) / _radius:
        field._cue(_ring)
        _ring = &""
    if _age >= (1.85 if _listening else travel+residue+(.44 if is_finite(_return) else 0.0)):
        reset()
    else:
        queue_redraw()


func _stroke(a: Vector2, b: Vector2, ink: Color, fade: float) -> void:
    draw_line(a,b,Color(rim,fade*.96),_width+4.0,true)
    draw_line(a,b,Color(ink,fade),_width,true)


func _draw() -> void:
    if _radius <= 0.0 or not visible:
        return
    var t := 1.0 if _calm else clampf(_age/travel,0.0,1.0)
    var alpha := 1.0 - smoothstep(travel,travel+residue,_age)
    var source: Vector2 = $Source.position
    for side in [-1,1]:
        var hits: bool = is_finite(_contact) and side*_contact > 0
        var limit := minf(absf(_contact)+16.0,_radius) if hits else _radius
        var end := minf(_radius*t,limit)
        var start := maxf(end-124.0,8.0)
        if _calm:
            start = 8.0
        if end <= start or alpha <= .01:
            continue
        var arm := Vector2(side,0)
        var tip := source+arm*end
        var ink := gold if hits else metal
        var center := tip-arm*27.0
        var arc := PackedVector2Array()
        for i in 14:
            var angle := lerpf(-1.34,1.34,i/13.0)
            arc.append(center+Vector2(side*cos(angle)*27.0,sin(angle)*15.0))
        draw_polyline(arc,Color(rim,alpha*.97),_width+4.0,true)
        draw_polyline(arc,Color(ink,alpha),_width,true)
        _stroke(source+arm*start,tip-arm*14.0,ink,alpha*.74)
        if not _calm:
            for tick in range(1,6):
                var x := end-21*tick
                if x > start:
                    var point := source+arm*x
                    var dy := 4.0+absf(sin(t*6+tick))*13.0
                    draw_circle(point-Vector2(0,dy),3.2,Color(ink,alpha*.88),true,-1,true)
                    draw_circle(point+Vector2(4,dy*.52),2.2,Color(Color.WHITE,alpha*.66),true,-1,true)
    if not is_finite(_return):
        return
    var age := _age-travel*absf(_return)/_radius
    if age < 0:
        return
    # An empty shell sustains a long series of oscillations. The solid
    # insert produces a compact thud, including with the effects bus muted.
    var shell: bool = field.zone == 2
    var n := 13 if shell else 5
    var fade := 1.0-smoothstep(1.45,1.85,age) if _listening else 1.0-smoothstep(residue*.74,residue+.37,age)
    for i in n:
        var p := source+Vector2(_return+(i-n/2)*12,-28)
        var height := 7+34*cos((i-n/2)*.92)*cos((i-n/2)*.92)
        if not _calm:
            height *= smoothstep(.0,.11,age)
        _stroke(p,p-Vector2(0,height),metal if shell else gold,fade)
