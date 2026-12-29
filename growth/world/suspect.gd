extends Node2D
## A glimpse on an object the player knows. This cannot open an investigation
## or reveal evidence. If skipped, every route and price stays the same.
@export_enum("진동","미열","잔상") var kind := 0
@export var tool: String
@export var picture: Texture2D
@export var subject: String
@export var promise: String
@export_range(.7,2.5,.025,"suffix:s") var duration := 1.38
@export_range(120,500,10,"suffix:px") var distance := 345.0
@export var highlight := Color("fff4bc")
@export var dark := Color("32333c")
@export var warm := Color("ff9255")
@export var cold := Color("82eff7")
var _quiet := false
var _age := 0.0
var noticed := false


func _ready() -> void:
    set_process(false)
    hide()


func observe(field: Node) -> void:
    if noticed:
        return
    var game=field.game
    if absf(game.hero.global_position.x-global_position.x)>distance or not game.hero.is_on_floor():
        return
    var state=field.state
    if state.has(tool):
        return
    match kind:
        0:
            if not state.has("UI_LENS") or not game.book.found(game.Clue.STRAP) or game.book.stage>=game.Stage.RELEASED or field.near_offer():
                return
        1:
            if not state.research.proved("iron") or not game.has("b"):
                return
        2:
            if not game.thermal or not state.has("SYS_THERM"):
                return
    if kind==0:
        global_position=get_parent().get_node("Floating/Plate").global_position
    noticed=true
    _quiet=game.hud.preferences!=null and (game.hud.preferences.values.motion or game.hud.preferences.values.soft_light)
    _age=0
    show()
    set_process(true)
    queue_redraw()


func _process(delta:float) -> void:
    _age+=delta
    if _age>=duration:
        hide()
        set_process(false)
        return
    var fade := _age/duration
    if kind==0:
        global_position=get_parent().get_node("Floating/Plate").global_position
    modulate.a=1.0 if _quiet else smoothstep(0,.13,fade)*(1.0-smoothstep(.68,1,fade))
    if not _quiet:
        queue_redraw()


func _draw() -> void:
    var t := .46 if _quiet else _age/duration
    match kind:
        0:
            for side in [-1,1]:
                for i in 3:
                    var r:=50.0+22.0*i+12.0*sin(t*13.0-.47*i)
                    var start:= -.53+(PI if side<0 else 0.0)
                    draw_arc(Vector2(0,0),r,start,start+1.06,23,dark,16,true)
                    draw_arc(Vector2(0,0),r,start,start+1.06,23,highlight,9,true)
        1:
            for i in 4:
                var p:=Vector2((i-1.5)*49,15 if i%2 else -9)
                var glow:=clampf(.55+.45*cos(t*8.-i),.18,1.)
                draw_set_transform(p,.15 if i%2 else -.11,Vector2(1.0,.54))
                for size in [23,17,10]:
                    draw_circle(Vector2.ZERO,size,Color(dark if size==23 else (warm if size==17 else highlight),glow),true,-1,true)
                draw_set_transform(Vector2.ZERO)
                var line:=PackedVector2Array()
                for j in 14:
                    line.append(p+Vector2(sin(t*7.+j*.53+i)*6,-j*5.))
                draw_polyline(line,Color(warm,glow),5,true)
        2:
            for i in 3:
                var p:=Vector2(13+i*32.0-sin(t*6.+i*.8)*23.0,cos(t*8.+i)*13.0)
                var a:=.84-.21*i
                draw_arc(p,45,-2.4,2.6,34,Color(dark,a),11,true)
                draw_arc(p,45,-2.4,2.6,34,Color(cold,a),6,true)
                var needle:=Vector2.from_angle(-1.2+.4*sin(t*6.)+i*.54)*38
                draw_line(p,p+needle,Color(dark,a),10,true)
                draw_line(p,p+needle,Color(highlight,a),5,true)
                draw_circle(p,6,Color(cold,a),true,-1,true)
