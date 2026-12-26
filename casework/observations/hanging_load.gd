@tool
extends "res://casework/observations/insert.gd"
@export_range(18.0,86.0) var lift:=58.0
@export_range(8.0,28.0) var cable:=18.0
var _previous := 1
var _shift:=0.0


func bay(i: int) -> Rect2:
    return rect(get_node("Station%d"%i))


func _refresh() -> void:
    _shift=bay(_previous).get_center().x-bay(study.focus).get_center().x
    _previous=study.focus


func animate(stroke: float) -> void:
    super(stroke)
    var centre:=bay(study.focus).get_center()
    var working: bool=study.focus==study.parts[1]-1
    $Magnet.position.x=centre.x-$Magnet.size.x*.5+_shift*impulse
    $Magnet.position.y=21.0+(sin(impulse*PI)*cable if working else 0.0)
    for i in 3:
        var item: TextureRect=get_node("Load%d"%i)
        var armed: bool=working and study.focus==i
        var rise:=0.0
        if armed: rise=lift*(1-impulse) if study.sample.rule[i]==0 else 4*sin(impulse*PI)
        item.position.y=bay(i).end.y-79-item.size.y-rise


func hit(at: Vector2) -> int:
    if over($Magnet,at): return KEY_F
    for i in 3:
        if bay(i).has_point(at) or over(get_node("Load%d"%i),at):
            study.test_with(i)
            break
    return KEY_NONE


func _paint() -> void:
    var top:=center("Magnet").x
    ink.draw_line(Vector2(44,27),Vector2(545,27),black,13,true)
    ink.draw_line(Vector2(44,27),Vector2(545,27),brass,5,true)
    ink.draw_line(Vector2(top,27),Vector2(top,$Magnet.position.y+9),brass,6,true)
    bolt(Vector2(top,27),8)
    for i in 3:
        var lane:=bay(i)
        var base:=lane.get_center()+Vector2(0,36)
        if study.focus==i: focus_box(lane,brass,2)
        ink.draw_line(base-Vector2(66,0),base+Vector2(66,0),black,14,true)
        ink.draw_line(base-Vector2(66,0),base+Vector2(66,0),brass,4,true)
        caption(sample.labels[i],base+Vector2(0,26),148,19,cream,note)
        var seen: bool=study.checked(i)
        var holds: bool=sample.rule[i]==0
        var pos:=base+Vector2(0,55)
        if seen:
            caption("들림" if holds else "제자리",pos,135,18,blue if holds else brass)
        else: caption("· · ·",pos,135,17,cream)
