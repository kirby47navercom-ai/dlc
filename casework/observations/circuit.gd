@tool
extends "res://casework/observations/insert.gd"
## Both circuits store the whole record. The cords distribute their power load.
@export var copper := Color("e38749")
@export_range(2,8) var cable_width := 4.5
@export_range(1,23) var zero_frame := 14
@export_range(0,22) var full_frame := 0
@export var routes := PackedStringArray(["미연결","오토","분배관"])
var _previous := Vector2i(-1,-1)
var _loads := Vector2i.ZERO
var _capacity := 1


func _refresh() -> void:
    _capacity = sample.rule[0]
    for contacts in sample.marks: _capacity+=contacts
    for i in 2:
        var load_value: int = study.load_on(i+1)
        _previous[i] = load_value if _previous[i]<0 else _loads[i]
        _loads[i] = load_value
        get_node("Rail%d/Load"%(i+1)).text=str(load_value)
    for i in 3:
        var plug := get_node("Plug%d"%i)
        plug.get_node("Name").write(sample.labels[i])
        plug.get_node("To").write(routes[study.parts[i]])
        plug.self_modulate = Color.WHITE if study.focus==i else Color("dfd6bd")


func animate(stroke: float) -> void:
    super.animate(stroke)
    for i in 2:
        var meter: Sprite2D=get_node("Rail%d/Gauge"%(i+1))
        var draw_now := lerpf(_loads[i],_previous[i],impulse*impulse)
        # The atlas is one continuous sweep, so do not wrap on overload.
        meter.frame=roundi(lerpf(zero_frame,full_frame,draw_now/_capacity))


func socket(side: int,i: int) -> Vector2:
    var rail := rect(get_node("Rail%d"%side))
    return Vector2(rail.get_center().x+(i-1)*55,rail.end.y)


func _cord(start: Vector2, end: Vector2, side: int) -> void:
    var color := blue if side==1 else copper
    var drop := Vector2(0,41)
    var curve := PackedVector2Array()
    for j in 29:
        curve.append(start.bezier_interpolate(start+drop,end-drop,end,float(j)/28.0))
    ink.draw_polyline(curve,black,cable_width+3.5,true)
    ink.draw_polyline(curve,color,cable_width,true)
    if side==2:
        for j in range(3,28,4):
            ink.draw_circle(curve[j],2.1,cream,true,-1,true)
    bolt(start,6)
    glow(end,23,color)
    bolt(end,6)


func _paint() -> void:
    for side in [1,2]:
        var rail := rect(get_node("Rail%d"%side))
        var selected: bool = study.parts[study.focus]==side
        ink.draw_rect(rail,brass if selected else Color(cream,.55),false,2.6 if selected else 1.2,true)
        for i in 3:
            ink.draw_circle(socket(side,i),6.5,black,true,-1,true)
            ink.draw_circle(socket(side,i),5.0,cream,false,1.6,true)
    var p := (center("Rail1/Load")+center("Rail2/Load"))*.5
    if study.solved(): glow(p,42,blue)
    caption("=" if _loads.x==_loads.y else ">" if _loads.x>_loads.y else "<",p,31,30,cream)
    for i in 3:
        var plug := rect(get_node("Plug%d"%i))
        var side: int=study.parts[i]
        var n: int=sample.marks[i]
        var at := center("Plug%d/Contact"%i)
        if study.focus==i:
            focus_box(plug.grow(1),brass)
            ink.draw_line(plug.position+Vector2(22,5),plug.position+Vector2(plug.size.x-22,5),red,2,true)
        for j in n:
            var point := plug.get_center()+Vector2((j-(n-1)*.5)*22,0)
            ink.draw_circle(point,8.2,black,true,-1,true)
            bolt(point,6.1)
        if side: _cord(socket(side,i),at,side)


func hit(at: Vector2) -> int:
    for i in 3:
        var plug := get_node("Plug%d"%i)
        if over(plug,at) or over(plug.get_node("Contact"),at):
            if study.focus==i: return KEY_F
            study.focus=i
            return KEY_NONE
    for side in [1,2]:
        for i in 3:
            if at.distance_to(socket(side,i))<=13:
                study.focus=i
                return KEY_W if side==1 else KEY_S
        if over(get_node("Rail%d"%side),at):
            return KEY_W if side==1 else KEY_S
    return KEY_NONE
