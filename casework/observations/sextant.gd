@tool
extends "res://casework/observations/insert.gd"
## A solid exterior ray and a dashed dome ray share the rotating mirror scale.
@export_range(45,76) var arc_degrees := 75.0
@export_range(54,88) var arm := 79.0
var _last := Vector2i(-1,-1)
var _travel := Vector2.ZERO


func _refresh() -> void:
    for i in 2:
        _travel[i] = 0.0 if _last[i]<0 else float(_last[i]-study.parts[i])
        _last[i] = study.parts[i]
        var locked := bool(study.parts[2] & (1<<i))
        get_node("Lock%d"%i).write("각도 풀기" if locked else "각도 고정")


func pivot(i: int) -> Vector2:
    return center("Vent" if i==0 else "Dome")


func direction(mark: float) -> Vector2:
    return Vector2.UP.rotated(deg_to_rad(lerpf(-arc_degrees,arc_degrees,mark/(study.sample.rule[0]-1))))


func notch(i: int, mark: int) -> Vector2:
    return pivot(i)+direction(mark)*(arm+17)


func _beam(pos: Vector2, dir: Vector2, solid: bool) -> void:
    var a := pos+dir*(arm+11)
    var b := pos-dir*(arm+14)
    ink.draw_line(a,b,Color(black,.66),10.0,true)
    if solid:
        ink.draw_line(a,b,blue,5.0,true)
        ink.draw_line(a,b,cream,1.6,true)
    else:
        ink.draw_dashed_line(a,b,cream,5.0,10.0,true,true)
    glow(a,24,blue if solid else brass)


func _paint() -> void:
    for i in 2:
        var pos := pivot(i)
        var selected: bool = study.focus==i
        var locked := bool(study.parts[2] & (1<<i))
        var tint := brass if selected else Color(cream,.6)
        ink.draw_circle(pos,104,tint,false,4.0 if selected else 1.7,true)
        for j in sample.rule[0]:
            var end := notch(i,j)
            var rad := direction(j)
            ink.draw_line(end+rad*10,end-rad*4,black,6,true)
            ink.draw_line(end+rad*10,end-rad*4,brass,2.5,true)
        _beam(pos,direction(sample.marks[i]),i==0)
        if i==1 and study.parts[2]==3:
            _beam(pos,direction(study.parts[0]),true)
        var vector := direction(study.parts[i]+_travel[i]*impulse*impulse)
        var tip := pos+vector*arm
        var normal := vector.orthogonal()*6
        ink.draw_line(pos,tip,black,12.0,true)
        ink.draw_line(pos,tip,brass,7.0,true)
        ink.draw_line(pos+vector*14,tip-vector*6,black,1.6,true)
        ink.draw_colored_polygon(PackedVector2Array([tip+normal,tip-normal,tip+vector*12]),cream)
        bolt(pos,13)
        if locked: ink.draw_circle(pos,18,cream,false,2.3,true)
        if locked:
            var degrees := roundi(rad_to_deg(direction(study.parts[i]).angle_to(Vector2.UP)))
            caption("%d°" % absi(degrees), pos + Vector2(0,55), 94, 24, cream)
        var lock_box := rect(get_node("Lock%d"%i))
        ink.draw_rect(lock_box,tint,false,2.6 if selected else 1.4,true)
        if locked: bolt(lock_box.position+Vector2(lock_box.size.x*.5,0),5)
        if selected:
            var tab := rect(get_node("Title%d"%i))
            var p := Vector2(tab.get_center().x,tab.end.y)
            ink.draw_line(p-Vector2(52,0),p+Vector2(52,0),brass,2.3,true)


func hit(at: Vector2) -> int:
    for i in 2:
        if over(get_node("Title%d"%i),at): return KEY_A if i==0 else KEY_D
        var offset := at-pivot(i)
        if over(get_node("Lock%d"%i),at) or offset.length()<34:
            study.focus=i
            return KEY_F
        if over(get_node("TurnLeft%d"%i),at):
            study.focus=i
            return KEY_W
        if over(get_node("TurnRight%d"%i),at):
            study.focus=i
            return KEY_S
        if offset.length()>118: continue
        study.focus=i
        for j in sample.rule[0]:
            if offset.normalized().dot(direction(j))>cos(deg_to_rad(arc_degrees/(sample.rule[0]-1))):
                study.aim(j)
                break
        break
    return KEY_NONE
