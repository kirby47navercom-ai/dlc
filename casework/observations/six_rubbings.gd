@tool
extends "res://casework/observations/insert.gd"
## The light controls and pin locations are shared by the six-sample plates.
@export var raking_title := "옆빛"
@export var front_title := "정면 빛"


func item(i: int) -> Control:
    return get_node("Record%d"%i)


func _refresh() -> void:
    for i in 6:
        get_node("Pin%d"%i).visible=study.parts[1]&(1<<i)!=0


func hit(at: Vector2) -> int:
    if over($Raking,at): return KEY_W
    if over($Front,at): return KEY_S
    for i in 6:
        if over(item(i),at) or over(get_node("Pin%d"%i),at):
            study.focus=i
            return KEY_F
    return KEY_NONE


func _paint() -> void:
    lamps($Raking,$Front,study.parts[0])
    for side in 2:
        var box:=rect($Raking if side==0 else $Front)
        var tint:=brass if side+1==study.parts[0] else cream
        focus_box(box,Color(tint,.7),1.6)
        caption(raking_title if side==0 else front_title,box.get_center(),box.size.x-14,21,tint,note)
    for i in 6:
        var card:=rect(item(i))
        var marked: bool=study.parts[1]&(1<<i)!=0
        var tint:=blue if marked else cream
        if study.focus==i: focus_box(card,brass)
        elif marked: focus_box(card,blue,1.6)
        else: ink.draw_rect(card,Color(cream,.3),false,1.0)
        caption(sample.labels[i],card.get_center()+Vector2(0,45),card.size.x-18,19,tint)
        _print_sample(i,card.grow(-6).grow_individual(0,10,0,-38))


func _print_sample(_i: int,_area: Rect2) -> void:
    pass
