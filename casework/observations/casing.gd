@tool
extends "res://casework/observations/six_rubbings.gd"
## The surviving clasp and three inner surfaces remain flat under the soot.
@export var bronze := Color("b27754")
@export var lining := Color("c19877")


func _paint() -> void:
    _section()
    lamps($Raking,$Front,study.parts[0])
    for side in 2:
        var key:=rect($Raking if not side else $Front)
        var tint:=brass if study.parts[2]&(1<<side) else cream
        focus_box(key,Color(tint,.84),1.6)
        caption(raking_title if not side else front_title,key.get_center(),181,19,tint,note)
    for i in 6:
        var box:=rect(item(i))
        var marked: bool=study.parts[1]&(1<<i)!=0
        var burned: bool=sample.marks[i]==1
        var pivot:=box.get_center()
        if i<4 or i==5: pivot.y+=6
        if not study.parts[2]&1:
            for k in 17:
                var pos:=pivot+Vector2(sin(i+7.8*k)*19,cos(5.2*k)*13)
                ink.draw_circle(pos,6,Color("6f291e21"),true,-1,true)
        if study.parts[2]&2:
            var points:=PackedVector2Array()
            for k in 26:
                var dip:=float([0,0,2,9,3,1,0,0,2,13,10,4,0][k%13]) if burned else 0.0
                points.append(pivot+Vector2(2*k-25,dip))
            ink.draw_polyline(points,black,5,true)
            ink.draw_polyline(points,cream,2.1,true)
        var tint:=brass if study.focus==i else blue if marked else cream
        ink.draw_rect(box,Color(tint,.98 if marked or study.focus==i else .39),false,3.0 if study.focus==i else 1.5,true)
        var label:=box.get_center()
        label.y=box.end.y-10 if i==4 else box.position.y+13
        ink.draw_rect(Rect2(label-Vector2(box.size.x*.48,12),Vector2(box.size.x*.96,25)),black)
        caption(sample.labels[i],label,box.size.x-9,17,tint)
    caption("겉면",Vector2(143,345),214,21,brass,note)
    caption("안쪽 단면",Vector2(431,345),215,21,brass,note)


func _section() -> void:
    var a:=rect($Interior)
    var b:=a.grow_individual(-52,-44,-52,-50)
    ink.draw_rect(a,bronze)
    ink.draw_rect(a,brass,false,4,true)
    ink.draw_rect(b,lining)
    ink.draw_rect(b,Color("694337"),false,3,true)
    for sx in [0,1]:
        for sy in [0,1]:
            var edge:=Vector2(sx,sy)
            ink.draw_line(a.position+a.size*edge,b.position+b.size*edge,Color("75482c"),3,true)
    for i in 5:
        var tip:=b.get_center()+Vector2(-24+i*15,32-i*4)
        ink.draw_line(tip,tip+Vector2(25,-45),Color(cream,.27),3,true)
