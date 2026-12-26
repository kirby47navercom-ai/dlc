@tool
extends "res://casework/observations/insert.gd"
## Compare the same asymmetric relief that is stamped across the alley waybill.
@export var thermal := Color("ff8562")
@export var cold := Color("6abbc6")
@export_range(21.0,52.0) var step := 40.0
var _slide := 0.0
var _flip := false
var _lift := false
var _to := 0.0
var _was := false


func _refresh() -> void:
    _lift=not $Cast.visible and study.parts[1]!=0
    $Cast.visible=study.parts[1]!=0
    var target: float=$Original.position.x+(study.parts[2]-1)*step
    _slide=$Cast.position.x-target
    _to=target
    _was=$Cast.flip_h
    $Cast.flip_h=study.parts[3]!=0
    _flip=_was!=$Cast.flip_h


func animate(stroke: float) -> void:
    super(stroke)
    if not $Cast.visible: return
    $Cast.position.x=_to+(_slide if not _lift else -238.0)*impulse*impulse
    $Cast.scale.x=absf(1-2.0*impulse) if _flip else 1.0
    $Cast.flip_h=_was if _flip and impulse>.5 else study.parts[3]!=0
    $Cast.self_modulate.a=.55


func hit(at: Vector2) -> int:
    if over($Print,at): return KEY_F
    var prefix: String="Stop" if study.parts[1] else "Probe"
    for i in 3:
        if over(get_node(prefix+str(i)),at): study.position_lens(i)
    return KEY_NONE


func _paint() -> void:
    var level: int=sample.rule[study.parts[0]]
    var tint:=cold.lerp(thermal,(level-1)/4.0)
    caption("주형",Vector2(144,38),195,24,brass,note)
    caption("골목 송장",Vector2(425,38),227,24,cream,note)
    var probe:=center("Probe%d"%study.parts[0])
    for i in 3:
        var point:=center("Probe%d"%i)
        if i!=study.parts[0]:
            ink.draw_circle(point,10,black,true,-1,true)
            bolt(point,5)
    glow(probe,36+level*9,Color(tint,.45))
    ink.draw_circle(probe,52,black,false,6,true)
    ink.draw_circle(probe,52,tint,false,3,true)
    ink.draw_line(probe+Vector2(36,36),probe+Vector2(68,68),black,12,true)
    ink.draw_line(probe+Vector2(36,36),probe+Vector2(68,68),brass,6,true)
    if not study.parts[1]:
        for p in [Vector2(-18,0),Vector2(18,0)]:
            ink.draw_line(probe+p,probe+p*.43,cream,2.2,true)
    var gauge:=rect($Counter)
    for i in 5:
        var high: float=12+4.0*i
        var block:=Rect2(gauge.position+Vector2(i*35,gauge.size.y-high),Vector2(27,high))
        ink.draw_rect(block,Color(black,.67))
        if i<level: ink.draw_rect(block,tint)
        else: ink.draw_rect(block,Color(cream,.45),false,1.6)
    caption(sample.labels[study.parts[0]],Vector2(gauge.get_center().x,344),199,20,tint)
    var button:=rect($Print)
    ink.draw_rect(button,black)
    focus_box(button,brass,2)
    caption("본 뒤집기" if study.parts[1] else "문양 본뜨기",button.get_center(),213,21,cream,note)
    if study.parts[1]:
        for i in 3:
            var p:=center("Stop%d"%i)+Vector2(0,77)
            ink.draw_circle(p,6,black,true,-1,true)
            ink.draw_circle(p,5,blue if study.focus==i else Color(cream,.67),true,-1,true)
        var mid:=center("Cast")
        var rim: float=56.0*$Cast.scale.x
        ink.draw_circle(mid,rim+8,blue,false,3,true)
