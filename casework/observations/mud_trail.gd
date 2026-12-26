@tool
extends "res://casework/observations/insert.gd"
## One plan, four contacts. Toe shape and alternating tread remain visible
## without colour. Keep the trail under the grating and away from the labels.
@export var mud:=Color("613d2d")
@export var water:=Color("7fadb0")


func hit(at: Vector2) -> int:
    for i in 4:
        if over(get_node("Piece%d"%i),at):
            study.place(i)
            break
    return KEY_NONE


func _paint() -> void:
    var puddle:=center("Piece3")-Vector2(0,13)
    var edge:=PackedVector2Array()
    for i in 32:
        edge.append(puddle+Vector2.RIGHT.rotated(i*TAU/32)*Vector2(76+sin(5*i)*8,34+sin(3*i)*7))
    ink.draw_colored_polygon(edge,water)
    edge.append(edge[0])
    ink.draw_polyline(edge,black,2,true)
    for i in 3:
        var point:=puddle+Vector2(29,6)
        ink.draw_set_transform(point,0,Vector2(1,.49))
        ink.draw_arc(Vector2.ZERO,10+10*i,-.7,2.9,20,cream,2.7,true)
        ink.draw_set_transform(Vector2.ZERO)
    var ladder:=center("Piece1")-Vector2(0,15)
    ink.draw_rect(Rect2(ladder-Vector2(52,46),Vector2(104,88)),black)
    for i in 4:
        var end:=ladder+Vector2(-33,i*20-31)
        ink.draw_line(end,end+Vector2(66,0),brass,8,true)
        if i<2: ink.draw_circle(end+Vector2(19+27*i,0),6,mud,true,-1,true)
    for side in [-1,1]:
        var pole:=ladder+Vector2(33*side,0)
        ink.draw_line(pole-Vector2(0,42),pole+Vector2(0,42),brass,6,true)
    for i in 7:
        var boot: Control=get_node("Print%d"%i)
        ink.draw_set_transform(rect(boot).get_center(),boot.rotation,Vector2(-.78 if i%2 else .78,.82))
        _boot(Color(mud,.99-i*.096))
        ink.draw_set_transform(Vector2.ZERO)
    for i in 4:
        var region:=rect(get_node("Piece%d"%i))
        var index: int=study.parts.find(i)
        var tag:=region.get_center()
        tag.y=region.end.y-15
        ink.draw_rect(Rect2(tag-Vector2(72,16),Vector2(144,32)),black)
        caption(sample.labels[i],tag,140,18,brass if study.focus==i else cream)
        if study.focus==i: focus_box(region,red,2.7)
        if index>=0:
            var pin:=region.position+Vector2(9,10)
            ink.draw_circle(pin,16,red,true,-1,true)
            caption(str(index+1),pin,25,18,cream)


func _boot(tint: Color) -> void:
    var shape:=PackedVector2Array([Vector2(-12,8),Vector2(-16,-8),Vector2(-14,-20),Vector2(-9,-25),Vector2(4,-28),Vector2(12,-24),Vector2(15,-11),Vector2(11,4),Vector2(6,7)])
    ink.draw_colored_polygon(shape,tint)
    ink.draw_rect(Rect2(-10,12,22,14),tint)
    for j in 3:
        var at:=Vector2(-10,-14+j*7)
        ink.draw_polyline(PackedVector2Array([at,at+Vector2(10,-4),at+Vector2(21,1)]),Color(cream,.72),2.1,true)
