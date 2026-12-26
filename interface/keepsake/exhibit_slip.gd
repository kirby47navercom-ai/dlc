@tool
extends Control
## 수첩에서 복구한 시간표와 네 조각의 냉각 기록을 증거 고리에도 같은 형태로 찍는다.
@export_enum("time","cool") var paper := "time":
    set(next):
        paper = next
        queue_redraw()
@export var blue := Color("195568")
@export var red := Color("a13022")
@export var paper_tone := Color("fff2cc")
@export var numbers: Font = preload("res://interface/press/number.tres")


func _draw() -> void:
    if not paper or size.x<=0.0 or size.y<=0.0:
        return
    var unit := minf(size.x/196.0,size.y/154.0)
    draw_set_transform(size*.5,-.071,Vector2.ONE*unit)
    var edge := PackedVector2Array([Vector2(-89,-63),Vector2(92,-63),Vector2(90,-37),Vector2(85,-32),
            Vector2(92,-26),Vector2(91,22),Vector2(86,30),Vector2(90,34),Vector2(91,62),
            Vector2(-89,62),Vector2(-90,11),Vector2(-83,5),Vector2(-89,2),Vector2(-88,-39),Vector2(-89,-63)])
    draw_colored_polygon(edge,paper_tone)
    draw_polyline(edge,Color("885737"),3,true)
    for i in 10:
        draw_circle(Vector2(-74+i*16,52),3.1,Color("9e7047"),true,-1,true)
    var face := Rect2(-78,-51,156,91)
    draw_rect(face,blue,false,3.,true)
    if paper=="time":
        draw_rect(Rect2(-78,-51,156,23),blue)
        for i in 4:
            draw_rect(Rect2(-65+i*18,-45,11,10),paper_tone)
        draw_string(numbers,Vector2(-76,20),"10:20",HORIZONTAL_ALIGNMENT_CENTER,152,42,blue)
        draw_line(Vector2(24,-39),Vector2(60,-39),paper_tone,4.,true)
        draw_polyline(PackedVector2Array([Vector2(53,-46),Vector2(62,-39),Vector2(53,-32)]),paper_tone,3.,true)
    else:
        for i in range(1,6):
            draw_line(Vector2(-78+i*26,-50),Vector2(-78+i*26,40),Color(blue,.34),1.9)
        for i in range(1,4):
            draw_line(Vector2(-78,-51+i*23),Vector2(78,-51+i*23),Color(blue,.34),1.9)
        draw_line(Vector2(-8,-51),Vector2(-8,39),blue,2.3)
        draw_polyline(PackedVector2Array([Vector2(-76,-24),Vector2(-39,1),Vector2(-5,26),
                Vector2(30,-38),Vector2(76,-12)]),red,5.3,true)
        draw_circle(Vector2(30,-38),6.4,red,true,-1,true)
        if size.x>120:
            draw_string(numbers,Vector2(4,31),"10:30",HORIZONTAL_ALIGNMENT_LEFT,-1,23,blue)
