@tool
extends "res://casework/observations/insert.gd"
## The docket on the page is the same editable slip shown at the hearing.
@export var rail := Color("9c7c5e")
@export var dust := Color("ffdfac")
@export_range(5.0,14.0) var axle_half := 9.0


func column(index: int) -> Rect2:
    return rect(get_node("Slip/"+["SecondTime","SecondLoad","SecondSeal"][index])).grow(2)


func _refresh() -> void:
    $Slip.visible=study.parts[1]!=0
    $Cart.visible=not $Slip.visible
    for i in 3:
        var pin: Control=get_node("Pin%d"%i)
        pin.visible=$Slip.visible and study.parts[2]&(1<<i)!=0
        if pin.visible: pin.position=column(i).get_center()+Vector2(-12,36)
    queue_redraw()


func _draw() -> void:
    if not study or not $Slip.visible: return
    var paper:=rect($Paper)
    draw_rect(paper.grow(4),Color(black,.8))
    draw_rect(paper,cream)
    draw_rect(paper.grow(-7),Color(rail,.8),false,2)
    for i in 3:
        if study.parts[2]&(1<<i): draw_rect(column(i),Color("fbd49b"))


func hit(at: Vector2) -> int:
    if $Slip.visible:
        for i in 3:
            if column(i).grow_individual(2,64,2,11).has_point(at) or over(get_node("Pin%d"%i),at):
                study.select(i)
                return KEY_F
    else:
        for i in 3:
            if over(get_node("Exit%d"%i),at):
                study.select(i)
                return KEY_NONE
        if over($Lever,at): return KEY_F
    return KEY_NONE


func _paint() -> void:
    if $Slip.visible:
        caption("하차 통로에서 찾은 전표",Vector2(295,41),460,24,brass,note)
        for i in 3:
            var box:=column(i)
            var picked: bool=study.parts[2]&(1<<i)!=0
            if study.focus==i: focus_box(box.grow(-1),red,2.5)
            if picked:
                ink.draw_line(box.position+Vector2(7,box.size.y-5),box.end-Vector2(6,5),red,3,true)
            caption(sample.labels[i],Vector2(box.get_center().x,348),box.size.x+12,19,brass if picked else cream)
        return
    var origin:=center("Fork")
    var left:=Vector2(28,origin.y)
    for pass_idx in 2:
        for i in 3:
            var active: bool=i==study.focus
            if active!=(pass_idx==1): continue
            var port:=rect(get_node("Exit%d"%i))
            var dest:=Vector2(port.position.x,port.get_center().y)
            var points:=PackedVector2Array([left,origin])
            for j in range(1,21):
                points.append(origin.bezier_interpolate(origin+Vector2(105,0),dest-Vector2(104,0),dest,j/20.0))
            points.append(dest+Vector2(port.size.x-5,0))
            ink.draw_polyline(points,black,47,true)
            ink.draw_polyline(points,rail if active else Color(rail,.38),40,true)
            ink.draw_polyline(points,Color("263843"),34,true)
            if active:
                _prints(points)
                focus_box(port,Color("ff9878") if study.parts[3] else brass,2.6)
                glow(origin,41,brass)
            else: ink.draw_rect(port,Color(cream,.36),false,1.7)
            caption(["가","나","다"][i],port.get_center()-Vector2(0,34),90,17,brass if active else cream,note)
            # Fixed wheel prints at the three exits have different spacing.
            for side in [-1,1]:
                var offset: float=side*axle_half+(sample.rule[i] if side==1 else 0)
                var start:=dest+Vector2(0,offset)
                _rub(start,start+Vector2(port.size.x-8,0))
    var lever:=rect($Lever)
    ink.draw_rect(lever,black)
    focus_box(lever,Color("ff9878") if study.parts[3] else brass,2)
    caption("전환기 내리기",lever.get_center()+Vector2(26,0),191,20,cream)
    var peg:=lever.position+Vector2(30,44)
    var handle:=peg+Vector2(14,-26+impulse*15)
    ink.draw_line(peg,handle,brass,6,true)
    bolt(peg,7)
    ink.draw_circle(handle,12,red,true,-1,true)
    ink.draw_circle(handle-Vector2(3,4),3,cream,true,-1,true)
    caption("2번 선로",Vector2(80,253),134,19,cream,note)


func _prints(points: PackedVector2Array) -> void:
    for side in [-1,1]:
        for i in range(1,points.size()-1):
            var step:=Vector2(0,axle_half*side)
            _rub(points[i-1]+step,points[i]+step)


func _rub(a: Vector2,b: Vector2) -> void:
    ink.draw_line(a,b,dust,3.3,true)
    ink.draw_dashed_line(a+Vector2(0,3),b+Vector2(0,3),Color(dust,.6),1.5,5,true,true)
