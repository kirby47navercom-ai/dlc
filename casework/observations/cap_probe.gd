@tool
extends "res://casework/observations/insert.gd"
## Gold trim, crown and brim all have generous touch areas as well as tabs.
@export_range(0,20) var lift := 13.0
@export_range(0,8) var tilt_degrees := 4.0
@export_range(25,70) var stand_off := 35.0
var _last := -1
var _slide := Vector2.ZERO
var _rest: Vector2
var _held := false
var _approach := false


func _ready() -> void:
    super()
    _rest=$Cap.position


func emulsion(cut: Material) -> void:
    $Cap.material=cut
    $Magnet.material=cut


func hit(at: Vector2) -> int:
    for i in 3:
        if over(get_node("Tab%d"%i),at) or over(get_node("Spot%d"%i),at):
            study.examine(i)
            return KEY_NONE
    if over($Magnet,at): return KEY_F
    if over($Cap,at):
        var best:=0
        for i in range(1,3):
            if at.distance_squared_to(_point(i))<at.distance_squared_to(_point(best)): best=i
        study.examine(best)
    return KEY_NONE


func _point(index: int) -> Vector2:
    return center("Spot%d"%index)


func _refresh() -> void:
    var engaged: bool=study.parts[0]!=0
    _approach=engaged and (not _held or _last!=study.focus)
    _slide=_point(_last)-_point(study.focus) if _last>=0 and _last!=study.focus else Vector2.ZERO
    _last=study.focus
    _held=engaged


func animate(stroke: float) -> void:
    super(stroke)
    var weight := impulse*impulse
    var reaction := (1.0-weight+sin(impulse*PI)*.22) if _approach else 1.0
    var held := reaction if _held else 0.0
    var pulled := held if study.solved() else 0.0
    $Cap.rotation=-deg_to_rad(tilt_degrees)*pulled
    $Cap.position=_rest-Vector2(0,lift*pulled)
    var tip:=_point(study.focus)+_slide*weight-Vector2(0,stand_off*(1.0-held)+7+pulled*lift*1.7)
    $Magnet.position=tip-$Magnet.pivot_offset
    $Magnet.rotation=deg_to_rad(-12.0+12.0*held)


func _paint() -> void:
    var current: int=study.focus
    var pull: bool=study.solved()
    for i in 3:
        var chosen := i==current
        var probed: bool=bool(study.parts[1] & (1<<i))
        var tint := brass if chosen else cream
        var anchor:=_point(i)
        if i==sample.marks[0] and pull: anchor.y-=lift*2
        var tab:=rect(get_node("Tab%d"%i))
        ink.draw_rect(tab,brass if chosen else Color(black,.93))
        if not chosen: focus_box(tab,Color(cream,.47),1.4)
        caption(sample.labels[i],tab.get_center(),tab.size.x-25,23,black if chosen else cream,note)
        var r:=12.0 if chosen else 7.0
        ink.draw_circle(anchor,r+2.5,black,true,-1,true)
        ink.draw_circle(anchor,r,tint,false,2.0,true)
        if probed:
            ink.draw_circle(anchor,r*.46,tint,true,-1,true)
            ink.draw_circle(tab.position+Vector2(12,tab.size.y*.5),3.5,black if chosen else cream,true,-1,true)
        if not chosen: continue
        ink.draw_arc(anchor,r+6,0,TAU,48,Color(cream,.85),2.0,true)
        if pull:
            glow(anchor,69,Color(blue,.64))
            for sign_x in [-1,1]:
                for j in 3:
                    var p:=anchor+Vector2(sign_x*(28+6*j),9-10*j)
                    ink.draw_line(p,p+Vector2(5*sign_x,-8),black,5,true)
                    ink.draw_line(p,p+Vector2(5*sign_x,-8),cream,2,true)
