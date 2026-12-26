@tool
extends "res://casework/observations/insert.gd"
@export var cart: Texture2D
@export_range(1,8) var border:=2.4
@export var slate:=Color("314b5a")


func strip(row: int) -> Rect2:
    return rect(get_node("Strip%d"%row))


func column(row: int,i: int) -> Rect2:
    var slot:=strip(row)
    slot.size.x/=6
    slot.position.x+=i*slot.size.x
    return slot


func hit(at: Vector2) -> int:
    if over($Play,at): return KEY_R
    for row in 2:
        var pin: Control=get_node("Pin%d"%row)
        if over(pin,at):
            study.pin_sound(row,study.parts[row])
            return KEY_NONE
        for i in 6:
            if column(row,i).has_point(at):
                study.pin_sound(row,i)
                return KEY_NONE
    return KEY_NONE


func _refresh() -> void:
    for row in 2:
        var pin: Control=get_node("Pin%d"%row)
        pin.visible=study.parts[row]!=6
        if pin.visible: pin.position=column(row,study.parts[row]).position-Vector2(4,11)


func _paint() -> void:
    var button:=rect($Play)
    focus_box(button,brass,1.6)
    var mark:=button.get_center()+Vector2(-63,0)
    if study.running:
        for x in [-5,3]: ink.draw_rect(Rect2(mark+Vector2(x,-9),Vector2(4,18)),cream)
    else:
        ink.draw_colored_polygon(PackedVector2Array([mark+Vector2(-5,-10),mark+Vector2(-5,10),mark+Vector2(10,0)]),brass)
    caption("정지" if study.running else "재생",button.get_center()+Vector2(15,0),128,20,cream,note)
    for row in 2:
        var track:=strip(row)
        var active: bool=study.focus==row
        var pen:=brass if active else blue
        var heading: String=sample.labels[row]
        if row==0 and sample.face=="treads" and (study.parts[2]==5 or study.solved()):
            heading="하역표  ·  유리 온실행"
        caption(heading,track.position+Vector2(132,-24),258,21,pen,note)
        if active: ink.draw_line(track.position+Vector2(18,-7),track.position+Vector2(246,-7),brass,1.9,true)
        for i in 6:
            var box:=column(row,i).grow(-1.8)
            var focus: bool=study.parts[2]==i and active
            var pinned: bool=study.parts[row]==i
            var tint:=black if focus else cream
            ink.draw_rect(box,cream if focus else slate if i==study.parts[2] else Color(black,.86))
            if focus or pinned: focus_box(box,brass if focus else blue,border)
            var mid:=box.get_center()-Vector2(0,11)
            if sample.face=="treads": _loads(row,i,mid,tint)
            else: _glance(row,i,mid,tint)
            caption(sample.labels[2+row*6+i],mid+Vector2(0,48),box.size.x-6,17,tint)
            if pinned: ink.draw_circle(box.position+Vector2(10,8),5,red,true,-1,true)


func picture(tex: Texture2D, at: Vector2, span: float) -> void:
    var fit:=tex.get_size()*(span/maxf(tex.get_width(),tex.get_height()))
    ink.draw_texture_rect(tex,Rect2(at-fit*.5,fit),false)


func _loads(row: int,i: int,mid: Vector2,tint: Color) -> void:
    if row==0:
        if i==2: picture(cart,mid,61)
        else: picture(sample.frames[i],mid,59)
        return
    var depth: float=sample.rule[i]
    var rim:=mid-Vector2(0,17)
    var points:=PackedVector2Array()
    for j in 39:
        var x: float=(j-19)*2
        var h: float=depth*smoothstep(14.0,6.0,absf(absf(x)-17))
        points.append(rim+Vector2(x,h))
    ink.draw_dashed_line(rim+Vector2(-39,36),rim+Vector2(39,36),Color(tint,.6),1,4,true,true)
    ink.draw_polyline(points,tint,3,true)
    ink.draw_line(rim+Vector2(0,4),rim+Vector2(0,depth),tint,1.8,true)


func _glance(row: int,i: int,mid: Vector2,tint: Color) -> void:
    if row==0:
        if i==1:
            picture(sample.frames[i],mid+Vector2(-11,-10),45)
            picture(cart,mid+Vector2(12,13),49)
        elif i<2 or i==5: picture(sample.frames[i],mid,60)
        else:
            ink.draw_rect(Rect2(mid-Vector2(30,22),Vector2(60,44)),Color(tint,.2),false,1.5)
            for j in 5:
                var a:=mid+Vector2(9*j-29,-19)
                ink.draw_line(a,a+Vector2(19,38),Color(tint,.3),2,true)
        return
    ink.draw_line(mid-Vector2(41,0),mid+Vector2(41,0),Color(tint,.7),1.8,true)
    if i in [2,3,4]: return
    for j in 21:
        var x:=mid+Vector2((j-10)*3.5,0)
        var h:=Vector2(0,(1.0-j*.035 if i==5 else .7)*(12.0+10*cos(j*2.3+i)*sin(j*1.3)))
        ink.draw_line(x-h,x+h,tint,2,true)
