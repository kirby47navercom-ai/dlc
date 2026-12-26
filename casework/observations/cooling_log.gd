@tool
extends "res://casework/observations/insert.gd"
@export var ruled := Color("cfa98a")
@export var trace := Color("973622")
@export var muted := Color("b5d2cf")
@export_range(0,10) var lift := 8


func piece(i: int) -> Rect2:
    return rect(get_node("Strip%d"%i))


func hit(at: Vector2) -> int:
    for i in 4:
        if piece(i).grow(0.8).has_point(at):
            study.pick(i)
            break
    return KEY_NONE


func _point(area: Rect2,x: float,heat: float) -> Vector2:
    return area.position+Vector2(x*area.size.x,(7-heat)*area.size.y/7.0)


func _paint() -> void:
    var left:=piece(0)
    var right:=piece(3)
    caption("어제 저녁",Vector2(left.get_center().x,34),159,20,brass)
    caption("현재 잔열",Vector2(right.get_center().x,34),159,20,brass)
    var old:=_point(left,0,sample.marks[0])
    var now:=_point(right,1,sample.marks[1])
    for side in [-1,1]:
        var tip:=old if side==-1 else now
        var p:=tip+Vector2(side*31,0)
        ink.draw_line(p,tip,brass,4,true)
        ink.draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(14*side,-8),tip+Vector2(14*side,8)]),brass)
        bolt(p,6)
    for i in 4:
        var card:=piece(i)
        if study.parts[4]==i:
            card.position.y-=lift
            glow(card.get_center(),128,brass)
        ink.draw_rect(card.grow(-1),Color("ffdfa0") if study.parts[4]==i else cream)
        for j in range(1,7):
            var heavy:=j==2
            ink.draw_line(_point(card,.02,j),_point(card,.98,j),Color("65787a") if heavy else ruled,2.0 if heavy else 1.2,true)
        for j in range(1,5):
            var x: float=j*.2
            ink.draw_line(_point(card,x,.1),_point(card,x,6.9),Color(ruled,.62),1,true)
        var id: int=study.parts[i]
        var from: float=sample.rule[2*id]
        var to: float=sample.rule[2*id+1]
        var curve:=PackedVector2Array()
        for j in 21:
            var t:=j/20.0
            var fraction:=t
            if id==0:
                fraction=smoothstep(.23,.81,t)
            elif from>to:
                fraction=1-pow(1-t,1.6)
            curve.append(_point(card,t,lerpf(from,to,fraction)))
        ink.draw_polyline(curve,trace,4.8,true)
        if id==0:
            ink.draw_dashed_line(_point(card,.23,1),_point(card,.23,5),black,1.6,5,true,true)
            caption("10:30",_point(card,.37,5.8),72,18,black)
        if study.focus==i: focus_box(card.grow(-2),red,2.6)
        if study.parts[4]==i: bolt(card.get_center()-Vector2(0,card.size.y*.5-5),7)
        if study.parts[4]==i or study.focus==i:
            caption("집은 조각" if study.parts[4]==i else "▼",Vector2(card.get_center().x,340),128,18,brass)
    if study.parts[4]==study.EMPTY:
        for i in 5:
            if not study.connected_end(i): continue
            var point:=now if i==4 else _point(piece(i),0,sample.rule[2*study.parts[i]])
            ink.draw_circle(point,7,black,true,-1,true)
            ink.draw_circle(point,4,brass,true,-1,true)
