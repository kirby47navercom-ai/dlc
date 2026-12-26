@tool
extends "res://casework/observations/insert.gd"
## The pans move by an equal distance in opposite directions. The ledger
## does not acquire additional fields when the player tries another caption.
@export_range(12.0,42.0) var tilt:=27.0
@export var walnut:=Color("764223")
@export var faded:=Color("b7936b")
var _before:=0.0
var _tilt:=0.0
var _angle:=0.0


func _refresh() -> void:
    _before=_angle
    _tilt=signf(study.load_on(1)-study.load_on(2))*tilt


func animate(stroke: float) -> void:
    super(stroke)
    _angle=lerpf(_tilt,_before,impulse*impulse)
    var weight: float=study.load_on(1)
    $Load0.size=Vector2(68,79)*sqrt(weight/6.0)
    for i in 2:
        var item: Control=get_node("Load%d"%i)
        var point:=_anchor(i)
        item.position=point+Vector2(-item.size.x*.5,133-item.size.y)


func _anchor(i: int) -> Vector2:
    return center("Pivot%d"%i)+Vector2(0,_angle if i==0 else -_angle)


func hit(at: Vector2) -> int:
    for i in 3:
        if over(get_node("Choice%d"%i),at): study.weigh(i)
        if over(get_node("Word%d"%i),at): study.column(i)
    if over($Load0,at): return KEY_D
    return KEY_NONE


func _paint() -> void:
    var base:=center("Fulcrum")
    ink.draw_line(base,base+Vector2(0,194),walnut,23,true)
    ink.draw_line(base,base+Vector2(0,194),brass,5,true)
    for i in 2:
        var hook:=_anchor(i)
        var plate:=hook+Vector2(0,128)
        ink.draw_line(base,hook,black,16,true)
        ink.draw_line(base,hook,brass,9,true)
        for side in [-1,1]:
            var lip:=plate+Vector2(54*side,0)
            ink.draw_line(hook,lip,Color(brass,.75),1.7,true)
            ink.draw_line(lip,plate+Vector2(31*side,14),brass,4,true)
        ink.draw_line(plate+Vector2(-32,14),plate+Vector2(32,14),brass,4,true)
        ink.draw_line(plate-Vector2(58,0),plate+Vector2(58,0),brass,5,true)
        bolt(hook,7)
    ink.draw_arc(base,40,-2.3,-.84,24,cream,2,true)
    for i in range(-2,3):
        var hand:=Vector2.UP.rotated(i*.3)
        ink.draw_line(base+hand*33,base+hand*40,cream,3,true)
    ink.draw_line(base,base+Vector2(0,-44).rotated(-_angle/tilt*.6),Color("fd8961"),5,true)
    bolt(base,11)
    ink.draw_line(base+Vector2(-46,195),base+Vector2(46,195),brass,9,true)
    caption("표준추",Vector2(81,265),112,20,brass,note)
    caption("납덩이",Vector2(294,265),112,20,cream,note)
    var card:=rect($Sheet)
    var top:=card.get_center()-Vector2(0,119)
    caption("감사 장부",top,162,22,red,note)
    var heading: String=sample.labels[study.parts[1]-1] if study.parts[1] else "?"
    caption(heading,top+Vector2(0,38),142,19,black)
    ink.draw_line(top+Vector2(-70,56),top+Vector2(70,56),faded,2,true)
    caption("8 kg",top+Vector2(0,76),150,22,black,note)
    for i in 3:
        var pick:=rect(get_node("Choice%d"%i))
        var word:=rect(get_node("Word%d"%i))
        var tint:=brass if study.parts[0]==i else cream
        ink.draw_rect(pick,black)
        focus_box(pick,tint,3 if study.parts[0]==i else 1.4)
        caption("%d kg"%sample.rule[i],pick.get_center(),85,21,tint)
        if study.parts[1]==i+1: ink.draw_rect(word,Color(red,.18))
        focus_box(word,red if i==study.focus else faded,2.4 if i==study.focus else 1.0)
        caption(sample.labels[i],word.get_center(),136,19,black)
