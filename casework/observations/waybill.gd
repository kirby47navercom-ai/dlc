@tool
extends "res://casework/observations/insert.gd"
## The ink is legible by shape even without color. Looking away leaves a
## small copy of every line the player has already read on the original.
@export_range(32,78) var beam_radius := 58.0
@export_range(6,22) var tooth := 11.0
@export var walnut := Color("6b4937")
var _last := Vector2(-1,-1)
var _drag := Vector2.ZERO
var _previous := -1
var _shift := 0.0
var _pressed := false


func _refresh() -> void:
    var lamps_on: bool=sample.kind=="lamps"
    if lamps_on:
        for i in 2:
            _drag[i]=0.0 if _last[i]<0 else _last[i]-study.parts[i]
            _last[i]=study.parts[i]
    else:
        _shift=0.0 if _previous<0 else _row(_previous).get_center().y-_row(study.focus).get_center().y
        _previous=study.focus
        _pressed=bool(study.parts[0])
    $Seal.self_modulate.a=(.21 if study.solved() else .95) if lamps_on else .13


func _row(i: int) -> Rect2:
    return rect(get_node("Record%d"%i))


func _rail(i: int) -> Rect2:
    return rect(get_node("Guide%d"%i))


func stop(i: int, position: float) -> Vector2:
    var rail:=_rail(i)
    return Vector2(rail.position.x+rail.size.x*(position+.5)/5.0,rail.get_center().y)


func hit(at: Vector2) -> int:
    if sample.kind=="lamps":
        for i in 2:
            var track:=_rail(i)
            if track.has_point(at):
                study.direct(i,floori((at.x-track.position.x)*5.0/track.size.x))
                return KEY_NONE
        if over($Paper,at):
            var i: int=study.focus
            var track:=_rail(i)
            study.direct(i,floori((at.x-track.position.x)*5.0/track.size.x))
    else:
        # The loupe overlaps the next line vertically. Its rim never
        # selects the record behind it.
        var rim:=rect($Loupe)
        var glass:=Vector2(rim.get_center().x,_row(study.focus).get_center().y)
        if at.distance_to(glass)<=minf(rim.size.x*.39,83.0)+10: return KEY_F
        for i in 3:
            if _row(i).grow_individual(8,1,0,1).has_point(at):
                study.examine(i)
                return KEY_NONE
    return KEY_NONE


func _paint() -> void:
    for i in 3:
        var line:=_row(i)
        var y:=line.get_center().y
        var a:=Vector2(line.position.x,y)
        ink.draw_line(a+Vector2(0,25),Vector2(line.end.x+54,y+25),Color(walnut,.47),1.5,true)
        ink.draw_line(a+Vector2(46,-29),a+Vector2(46,26),Color(red,.55),1.6,true)
        caption("%02d"%(i+1),a+Vector2(20,0),36,22,walnut,note)
        if sample.kind=="address" and (study.parts[1] & (1<<i)):
            caption(sample.labels[i],a+Vector2(115,0),119,18,black)
        else:
            _type(a+Vector2(59,-8),i,sample.kind=="lamps" and study.solved())
    if sample.kind=="lamps":
        _beams()
    else:
        _lens()


func _type(at: Vector2, i: int, clean: bool) -> void:
    var length: int=[6,11,8][i]
    var radius:=tooth*.75
    for j in length:
        var p:=at+Vector2(tooth*j,0)
        var h:=8+(j*7+i*5)%9
        ink.draw_rect(Rect2(p,Vector2(radius,h)),Color(black,.86 if clean else .44))
        if not clean:
            ink.draw_line(p+Vector2(-5,h),p+Vector2(12,2),Color(red,.25),7,true)
    if clean:
        var start:=Vector2(rect($Seal).get_center().x-58,at.y+7)
        ink.draw_line(start,start+Vector2(116,0),black,2.8,true)
        for j in range(3+i):
            var a:=start+Vector2(9+j*18,-9)
            ink.draw_line(a,a+Vector2(-3,15),black,4,true)


func _beams() -> void:
    var line:=rect($Seal).get_center()
    for i in 2:
        var active: bool=study.focus==i
        var tint:=brass if i==0 else blue
        var p:=stop(i,study.parts[i]+_drag[i]*impulse*impulse)
        var end:=Vector2(p.x,line.y)
        var edge:=Vector2(beam_radius,0)
        var near:=Vector2(14,0)
        ink.draw_colored_polygon(PackedVector2Array([p-near,p+near,end+edge,end-edge]),Color(tint,.36))
        for d in [-1,1]:
            ink.draw_line(p+near*d,end+edge*d,Color(black,.36),3.5,true)
            ink.draw_line(p+near*d,end+edge*d,tint,1.8,true)
        var r:=beam_radius-6*i
        ink.draw_circle(end,r+1.0,Color(black,.73),false,4.8,true)
        ink.draw_circle(end,r,tint,false,3.2,true)
        if study.solved(): glow(end,beam_radius*2,Color(brass,.27))
        ink.draw_line(stop(i,0),stop(i,4),black,10,true)
        ink.draw_line(stop(i,0),stop(i,4),Color(cream,.82),2.5,true)
        for j in 5:
            var slot:=stop(i,j)
            bolt(slot,6.0)
            if j==2: ink.draw_circle(slot,11,cream,false,1.4,true)
        if active:
            glow(p,45,tint)
            ink.draw_circle(p,25,cream,false,3,true)
        ink.draw_circle(p,20,black,true,-1,true)
        ink.draw_circle(p,18,brass,false,4,true)
        ink.draw_circle(p,12,tint,true,-1,true)
        ink.draw_circle(p+Vector2(-4,-4),5,cream,true,-1,true)
        for d in [-1,1]:
            if study.parts[i]+d not in range(5): continue
            var q:=p+Vector2(d*37,0)
            ink.draw_polyline(PackedVector2Array([q+Vector2(-6*d,-9),q+Vector2(2*d,0),q+Vector2(-6*d,9)]),cream if active else Color(cream,.46),3.0,true)


func _lens() -> void:
    var rim:=rect($Loupe)
    var line:=_row(study.focus)
    var y:=line.get_center().y+_shift*impulse*impulse
    var glass:=Vector2(rim.get_center().x,y)
    var r:=minf(rim.size.x*.39,83.0)
    var span:=line.size.x*.54
    var p:=Vector2(line.position.x,y)
    var x:=glass.x-r
    focus_box(Rect2(p+Vector2(-6,-25),Vector2(span,50)),red,2)
    var tip:=Vector2(x-12,y)
    ink.draw_line(p+Vector2(span-7,0),tip,walnut,3,true)
    var axis:=Vector2(.84,.54 if study.focus<2 else -.54)
    var start:=glass+axis*(r+5.0)
    var end:=start+axis*58
    for spec in [[27.0,black],[21.0,walnut],[11.0,red]]:
        ink.draw_line(start,end,spec[1],spec[0],true)
        ink.draw_circle(end,spec[0]*.5,spec[1],true,-1,true)
    for tick in [0,7,43,55]:
        var b: Vector2=start+axis*tick
        ink.draw_line(b-axis.orthogonal()*11,b+axis.orthogonal()*11,brass,4.0,true)
    ink.draw_circle(glass+Vector2(2,4),r+10,Color(black,.32),true,-1,true)
    for spec in [[10,black],[7,brass],[3,walnut],[0,Color("eff6e7")]]:
        ink.draw_circle(glass,r+spec[0],spec[1],true,-1,true)
    ink.draw_arc(glass,r-8,3.58,4.77,30,Color.WHITE,5,true)
    ink.draw_arc(glass,r-7,.16,1.24,30,Color(blue,.73),4,true)
    if _pressed:
        caption(sample.labels[study.focus],glass,r*1.91,29,black)
        ink.draw_line(glass+Vector2(-34,22),glass+Vector2(37,20),red,2,true)
    else:
        _type(glass-Vector2([6,11,8][study.focus]*tooth*.5,7),study.focus,false)
