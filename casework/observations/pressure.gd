@tool
extends "res://casework/observations/insert.gd"
## A single brass manifold, then its open relay. The same dial and copper
## tubing appear twice so a pressure change has the same meaning on both pages.
@export var copper:=Color("bb713f")
@export var shadow:=Color("4b2d23")
@export_range(32,62) var wheel_radius:=41.0
@export_range(1,35) var plunger_travel:=27.0
@export_range(30,82) var pipe_depth:=49.0
var _last:=Vector3(-1,-1,-1)
var _turn:=Vector3.ZERO
var _old_pressure:=-1.0
var _change:=0.0
var _triggered:=false
var _home:=Vector2.ZERO


func _ready() -> void:
    super()
    _home=$Capsule.position


func _refresh() -> void:
    var test: bool=sample.kind=="pulse"
    $Capsule.visible=test
    $Terminal0.visible=test
    $Terminal1.visible=test
    var current: float
    if test:
        current=float(study.parts[0])
        _triggered=study.parts[0] and not study.parts[1] and _old_pressure>=0
    else:
        for i in 3:
            _turn[i]=0 if _last[i]<0 else _last[i]-study.parts[i]
            _last[i]=study.parts[i]
        current=.12+.44*study.pressure() if not study.parts[1] else 0.0
    _change=0.0 if _old_pressure<0 else _old_pressure-current
    _old_pressure=current


func animate(stroke: float) -> void:
    super(stroke)
    if $Capsule.visible:
        $Capsule.position=_home+Vector2(0,plunger_travel*study.parts[0]*(1.0-impulse if _triggered else 1.0))


func hit(at: Vector2) -> int:
    if sample.kind=="joints":
        for i in 3:
            var joint: Control=get_node("Joint%d"%i)
            if rect(joint).grow_individual(0,30,0,pipe_depth+30).has_point(at):
                study.focus=i
                return KEY_F
    else:
        if over($Capsule,at) or over($Switch,at): return KEY_F
        for i in 2:
            if over(get_node("Terminal%d"%i),at):
                study.contact(i)
                return KEY_NONE
    return KEY_NONE


func _paint() -> void:
    if sample.kind=="joints": _manifold()
    else: _relay()


func _pipe(a: Vector2,b: Vector2,r: float) -> void:
    var normal:=(b-a).normalized().orthogonal()
    ink.draw_line(a,b,black,r*2+5,true)
    ink.draw_line(a,b,shadow,r*2,true)
    ink.draw_line(a+normal*r*.13,b+normal*r*.13,copper,r*1.57,true)
    ink.draw_line(a+normal*r*.28,b+normal*r*.28,brass,r*.88,true)
    ink.draw_line(a+normal*r*.39,b+normal*r*.39,cream,r*.17,true)


func _meter(at: Vector2,r: float) -> void:
    var fraction:=clampf(_old_pressure+_change*impulse*impulse,0.0,1.0)
    for layer in [[1.0,shadow],[.94,brass],[.87,copper],[.81,black],[.76,cream]]:
        ink.draw_circle(at,r*layer[0],layer[1],true,-1,true)
    ink.draw_arc(at,r*.62,-.99,-.30,18,Color("498b7d"),r*.16,true)
    for i in 21:
        var n:=Vector2.from_angle(lerpf(-2.8,-.34,i/20.0))
        ink.draw_line(at+n*r*.69,at+n*r*(.47 if i%5==0 else .57),shadow,2.8 if i%5==0 else 1.2,true)
    var axis:=Vector2.from_angle(lerpf(-2.8,-.45,fraction))
    ink.draw_line(at-axis*12,at+axis*r*.64,red,5.0,true)
    bolt(at,7.0)
    ink.draw_arc(at,r*.53,.66,2.39,17,Color(copper,.8),1.8,true)


func _manifold() -> void:
    var base:=rect($Pipe)
    var top:=base.get_center().y
    var gauge:=rect($Meter)
    _pipe(Vector2(base.position.x,top),gauge.get_center(),base.size.y*.32)
    for i in 3:
        var at:=center("Joint%d"%i)
        var radius:=wheel_radius
        var open: bool=not study.parts[i]
        var vent:=at+Vector2(0,radius+pipe_depth)
        if i!=1:
            _pipe(at,vent,11.0)
            _pipe(vent-Vector2(18,0),vent+Vector2(18,0),7.0)
            if open:
                for k in range(-1,2):
                    var line:=PackedVector2Array()
                    for step in 13:
                        var phase:=float(step)/12.0
                        var x:=k*(11+phase*15)+sin(phase*TAU+k+impulse*3)*4
                        line.append(vent+Vector2(x,12+phase*(46-absf(k)*10)))
                    ink.draw_polyline(line,Color(cream,.86),4.0,true)
            else:
                ink.draw_line(vent+Vector2(-13,7),vent+Vector2(13,7),black,7,true)
        if study.focus==i:
            glow(at,radius*2.3,Color(blue,.59))
            ink.draw_circle(at,radius+11,cream,false,3,true)
        var angle: float=(study.parts[i]+_turn[i]*impulse*impulse)*PI*.5
        ink.draw_circle(at,radius+6,shadow,true,-1,true)
        ink.draw_circle(at,radius,red,true,-1,true)
        ink.draw_circle(at,radius*.77,black,true,-1,true)
        ink.draw_circle(at,radius,brass,false,2,true)
        for j in 6:
            var arm:=Vector2.from_angle(angle+TAU*j/6.0)
            ink.draw_line(at,at+arm*radius*.84,copper,7,true)
            ink.draw_line(at,at+arm*radius*.84,brass,2,true)
        var bar:=Vector2.from_angle(angle)*radius*.85
        ink.draw_line(at-bar,at+bar,black,16,true)
        ink.draw_line(at-bar,at+bar,cream,9,true)
        bolt(at,9)
        var upper:=at-Vector2(0,radius+40)
        caption("열림" if open else "잠김",upper,106,20,cream if open else brass,note)
    _meter(gauge.get_center(),gauge.size.x*.49)


func _circuit(track: PackedVector2Array, live: bool) -> void:
    ink.draw_polyline(track,shadow,13,true)
    ink.draw_polyline(track,copper,8,true)
    ink.draw_polyline(track,brass,2,true)
    if not live: return
    var travel:=0.0
    for i in range(1,track.size()):
        travel+=track[i-1].distance_to(track[i])
    var remaining:=travel*(1.0-impulse if _triggered else 1.0)
    for i in range(1,track.size()):
        var a:=track[i-1]
        var b:=track[i]
        var step:=a.distance_to(b)
        var c:=a.move_toward(b,remaining)
        ink.draw_line(a,c,blue,5,true)
        if remaining<=step+.01:
            glow(c,33,blue)
            break
        remaining-=step


func _relay() -> void:
    var origin:=center("Switch")
    var y:=center("Branch").y
    var head:=center("Capsule")
    var hot: bool=study.parts[0]!=0
    var wire: int=sample.marks[0]
    for i in 2:
        var pad:=rect(get_node("Terminal%d"%i))
        var dest:=Vector2(pad.get_center().x,pad.position.y-9)
        var start:=origin+Vector2(34,0)
        var corner:=Vector2(rect($Branch).position.x-16*i,origin.y)
        var elbow:=Vector2(corner.x,y-35*i)
        var bend:=Vector2(dest.x,elbow.y)
        var active:=hot and i==wire
        _circuit(PackedVector2Array([start,corner,elbow,bend,dest if i==wire else dest-Vector2(0,29)]),active)
        if i!=wire: bolt(dest-Vector2(0,29),6)
        bolt(dest,9)
        if active:
            glow(dest,39,blue)
            ink.draw_circle(dest,15,cream,false,3,true)
            for d in [-1,1]:
                var p:=dest+Vector2(d*30,0)
                ink.draw_line(p,p+Vector2(d*13,0),cream,3,true)
                ink.draw_line(p+Vector2(0,-6),p+Vector2(d*10,-14),cream,3,true)
        var selected: bool=study.parts[1]==i+1
        var footer:=Vector2(dest.x,pad.end.y-41)
        var band:=Rect2(footer-Vector2(75,24),Vector2(150,48))
        if selected:
            ink.draw_rect(band,brass)
        elif hot:
            focus_box(band,Color(cream,.5),1.8)
        caption(sample.labels[i],footer,142,21,black if selected else cream,note)
    _pipe(Vector2(origin.x,head.y+53),origin,16)
    _pipe(Vector2(origin.x-47,head.y+53),Vector2(origin.x+47,head.y+53),8)
    _meter(origin,rect($Switch).size.x*.47)
    caption("빈 캡슐",Vector2(origin.x,49),159,22,brass,note)
