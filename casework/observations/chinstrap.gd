@tool
extends "res://casework/observations/insert.gd"
## The original slip has a 136 x 100 viewbox. Follow the punched edge
## directly so the clipped tip stays in register even at a larger UI scale.
@export var stride:=Vector2(39,43)
@export var leather:=Color("7d412f")
@export var stitch:=Color("ffe4a5")
var _prior:=0
var _turn:=false


func _refresh() -> void:
    $Leather.position=center("Paper")-$Leather.size*.5+Vector2(study.parts[0]-2,study.parts[1]-1)*stride
    _turn=_prior!=study.parts[2]
    _prior=study.parts[2]


func can_drag(at: Vector2) -> bool:
    return over($Leather,at)


func hit(at: Vector2) -> int:
    if over($Flip,at): return KEY_F
    for i in 4:
        if over(get_node(["Left","Right","Up","Down"][i]),at):
            return [KEY_A,KEY_D,KEY_W,KEY_S][i]
    return KEY_NONE


func _paint() -> void:
    var pos:=center("Leather")
    var flip:=absf(1.0-2.0*impulse) if _turn else 1.0
    var direction: int=1 if study.parts[2] else -1
    if _turn and impulse>.5: direction*=-1
    ink.draw_set_transform(pos,0.0,Vector2(maxf(flip,.025),1.0))
    var area:=Rect2(-$Leather.size*.5,$Leather.size)
    var dark:=Color(black,.8)
    ink.draw_rect(area,Color(leather,.57))
    ink.draw_rect(area,dark,false,4,true)
    for side in [-1,1]:
        var start:=Vector2(-141,side*56)
        ink.draw_dashed_line(start,start+Vector2(282,0),stitch,2,6,true,true)
        var p:=Vector2(70*side,0)
        var ring:=PackedVector2Array([p+Vector2(-45,0)])
        if side==direction:
            ring.append(p+Vector2(-20,-29))
            ring.append(p+Vector2(20,-29))
        else:
            ring.append(p+Vector2(0,-47.5))
        ring.append(p+Vector2(45,0))
        ring.append(p+Vector2(0,45))
        ring.append(ring[0])
        ink.draw_polyline(ring,black,7,true)
        ink.draw_polyline(ring,blue,3,true)
        ink.draw_circle(ring[1],5,cream,true,-1,true)
        bolt(Vector2(134*side,0),6)
    ink.draw_set_transform(Vector2.ZERO)
    for i in 4:
        var button:=rect(get_node(["Left","Right","Up","Down"][i]))
        var unit: Vector2=[Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN][i]
        var a:=button.get_center()
        var tip:=a+unit*12
        focus_box(button,brass,1.5)
        ink.draw_line(a-unit*13,tip,cream,3,true)
        var arm:=unit.orthogonal()*9
        ink.draw_polyline(PackedVector2Array([a+arm,tip,a-arm]),cream,3,true)
    focus_box(rect($Flip),brass,2)
    caption("턱끈 뒤집기",center("Flip"),137,20,brass,note)
