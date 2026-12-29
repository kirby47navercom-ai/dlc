@tool
extends Node2D
## Same rubbing in the street and on the desk. Leave unknown halves blank.
@export var wheel: Texture2D
@export var boots: Texture2D
@export var tube: Texture2D
@export var slug: Texture2D
@export var digits: Font
@export var paper := Color("ffefc4")
@export var ink := Color("183f45")
@export var wax := Color("a84026")
@export_enum("rails","cool","draft") var study := "rails"
@export_range(0,1) var half := 0
var _developed := true
var _pinned := false
var _press := 0.0


func present(id: String, side: int, clear: bool, pinned: bool, press := 0.0) -> void:
    if id==study and side==half and _developed==clear and _pinned==pinned and _press==press:
        return
    study=id
    half=side
    _developed=clear
    _pinned=pinned
    _press=press
    queue_redraw()


func _item(art: Texture2D, frame: Rect2) -> void:
    if not art: return
    var size := art.get_size()
    size *= minf(frame.size.x/size.x,frame.size.y/size.y)
    draw_texture_rect(art,Rect2(frame.get_center()-size*.5,size),false)


func _number(reading: String, at: Vector2, point: int, color: Color) -> void:
    if not digits: return
    draw_string(digits,at-Vector2(66,0),reading,HORIZONTAL_ALIGNMENT_CENTER,132,point,color)


func _draw() -> void:
    var card:=Rect2(-87,-56,174,112)
    draw_rect(card.grow(4),Color("122b33"))
    draw_rect(card,paper if _developed else Color("27464e"))
    draw_rect(card.grow(-5),ink if _developed else paper,false,1.6)
    for edge in [-1,1]:
        for n in 5:
            draw_circle(Vector2(edge*87,-34+n*17),3.5,ink,true,-1,true)
    if _developed:
        match study:
            "rails":
                _item(wheel if half==0 else boots,Rect2(-68,-40,75,79))
                _number("10:21" if half==0 else "10:27",Vector2(36,3),24,ink)
                draw_line(Vector2(6,11),Vector2(66,11),ink,1.5,true)
                # Same perforation and approval mark on both halves.
                draw_arc(Vector2(38,28),12,0,TAU,28,wax,2.8,true)
                draw_line(Vector2(30,32),Vector2(46,24),wax,3,true)
                draw_line(Vector2(35,21),Vector2(40,36),wax,2,true)
            "cool":
                var rising := half==1
                var color := wax if rising else ink
                for row in 5:
                    draw_line(Vector2(-65,-12+13*row),Vector2(65,-12+13*row),Color(ink,.25),1)
                _number("10:30",Vector2(-10 if rising else 10,-22),21,ink)
                var sign_at:=Vector2(43 if rising else -43,-30)
                draw_line(sign_at-Vector2(13,0),sign_at+Vector2(13,0),ink,2.6,true)
                for y in [-6,6]:
                    draw_line(sign_at+Vector2(13,0),sign_at+Vector2(5,y),ink,2.6,true)
                var a := Vector2(-44,36 if rising else 13)
                var b := Vector2(44,-12 if rising else 36)
                draw_line(a,b,color,4,true)
                draw_circle(a,5,color,true,-1,true)
                draw_circle(b,5,color,true,-1,true)
                _number("1" if rising else "3",a+Vector2(-17,6),20,color)
                _number("6" if rising else "1",b+Vector2(17,6),20,color)
            "draft":
                _item(tube if half==0 else slug,Rect2(-52,-42,104,61))
                for i in 6:
                    var mark := Rect2(-66+i*23,26,17,13)
                    if i==2+half: draw_rect(mark,wax)
                    else: draw_rect(mark,ink,false,2)
    else:
        # A closed diaphragm, without exposing the comparison.
        for i in 6:
            var v:=Vector2.from_angle(i*TAU/6.)
            draw_line(v*12,v.rotated(.51)*31,paper,3,true)
        draw_arc(Vector2.ZERO,30,0,TAU,36,paper,1.6,true)
    if _pinned:
        var at:=Vector2(76,-46)
        draw_circle(at,14,ink,true,-1,true)
        draw_circle(at,11,paper,true,-1,true)
        draw_circle(at,8,wax,true,-1,true)
        draw_circle(at-Vector2(2,3),2,paper,true,-1,true)
        if _press>0:
            draw_arc(at,16+(1.-_press)*30,0,TAU,40,Color(paper,_press),3,true)
