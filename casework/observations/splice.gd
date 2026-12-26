@tool
extends "res://casework/observations/insert.gd"
## Direction and the cut edge matter. All four sound cues are also visible.
@export var tape := Color("365363")


func _refresh() -> void:
    for i in 4:
        var icon: TextureRect=get_node("Track%d/Icon"%i)
        var id: int=study.parts[i]
        icon.visible=id<4
        if icon.visible: icon.texture=get_node("Piece%d/Icon"%id).texture
    queue_redraw()


func _draw() -> void:
    if not study: return
    for i in 4:
        var area:=rect(get_node("Piece%d"%i))
        draw_rect(area,black)
        var slot:=rect(get_node("Track%d"%i))
        draw_rect(slot,Color(tape,.85))
        for j in 6:
            for dy in [-9,slot.size.y+3]:
                draw_rect(Rect2(slot.position+Vector2(j*18+3,dy),Vector2(8,6)),Color(cream,.75))


func hit(at: Vector2) -> int:
    for i in 4:
        if over(get_node("Piece%d"%i),at):
            study.place(i)
            break
        if over(get_node("Track%d"%i),at) and study.parts[i]<4:
            study.place(study.parts[i])
            break
    return KEY_NONE


func _paint() -> void:
    for i in 4:
        var card:=rect(get_node("Piece%d"%i))
        var pos:=card.get_center()
        var order: int=study.parts.find(i)
        var tint:=blue if order>=0 else cream
        var focused: bool=study.focus==i
        focus_box(card.grow(-1),brass if focused else Color(tint,.6),3.0 if focused else 1.4)
        if order>=0:
            var pin:=card.position+Vector2(15,17)
            ink.draw_circle(pin,14,blue,true,-1,true)
            caption(str(order+1),pin,25,17,black)
        caption(sample.labels[i],pos+Vector2(0,66),116,18,tint)
        var event: int=sample.marks.find(i)
        if event==0:
            for j in 5:
                var spark:=pos+Vector2(-20,2)
                var ray:=Vector2.LEFT.rotated(.28*j-.16)
                ink.draw_line(spark+ray*9,spark+ray*(23+(j%2)*11),brass,2.5,true)
        _wave(pos+Vector2(0,30),event)
        var cut:=rect(get_node("Track%d"%i))
        if study.parts[i]==4: caption(str(i+1),cut.get_center(),53,28,cream,note)
        if study.parts[i]==study.focus: focus_box(cut,brass)
        if i<3:
            var end:=cut.get_center()+Vector2(69,0)
            ink.draw_polyline(PackedVector2Array([end+Vector2(-5,-7),end+Vector2(3,0),end+Vector2(-5,7)]),brass,3,true)


func _wave(at: Vector2, event: int) -> void:
    for i in 34:
        var h:=0.0
        var f:=i/34.0
        match event:
            0: h=sin(f*2.7)*10 if f<.58 else 1
            1: h=3+7*pow(sin(f*PI*4),6)
            2: h=7+4*cos(f*13) if i<21 else 0.0
            3: h=12*(1-f)
        var p:=at+Vector2((i-16.5)*3,0)
        var off:=Vector2(0,1+h*(.72+.37*sin(i*1.47)))
        ink.draw_line(p-off,p+off,blue,1.9,true)
    if event==2:
        ink.draw_line(at+Vector2(4,14),at+Vector2(20,-14),black,7,true)
        ink.draw_line(at+Vector2(4,14),at+Vector2(20,-14),brass,2.6,true)
