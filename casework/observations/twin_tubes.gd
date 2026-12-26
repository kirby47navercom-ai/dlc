@tool
extends "res://casework/observations/insert.gd"
## The capsules swap tubes. Both gauges use the same pressure.
@export var pipe:=Color("bd8050")
@export_range(46.0,104.0) var rise:=87.0
var _last:=0
var _swap:=false


func _refresh() -> void:
    _swap=_last!=study.focus
    _last=study.focus


func line(i: int) -> Rect2:
    return rect(get_node("Line%d"%i))


func animate(stroke: float) -> void:
    super(stroke)
    var active: bool=study.focus==study.parts[1]-1
    for i in 2:
        var item: TextureRect=get_node("Load%d"%i)
        var centre:=line(i).get_center()
        var weight: bool=study.focus==i
        var delta:=0.0
        if active and not weight: delta=rise*(1-impulse)
        item.position=centre-item.size*.5+Vector2(0,40-delta)
        if weight:
            var previous:=line(1-i).get_center()
            var drag: float=impulse if _swap else 0.0
            $Ballast.position=item.position+Vector2(24,-11)+(previous-centre)*drag-Vector2(0,29*sin(drag*PI))


func hit(at: Vector2) -> int:
    if over($Swap,at): return KEY_D
    if over($Push,at) or over($Line0,at) or over($Line1,at): return KEY_F
    return KEY_NONE


func _paint() -> void:
    var live: bool=study.focus==study.parts[1]-1
    for i in 2:
        var a:=line(i)
        var at:=a.get_center()
        caption(sample.labels[i],Vector2(at.x,29),197,18,brass,note)
        for side in [-1,1]:
            var p:=at+Vector2(77*side,0)
            ink.draw_line(p-Vector2(0,88),p+Vector2(0,88),black,21,true)
            ink.draw_line(p-Vector2(0,88),p+Vector2(0,88),pipe,15,true)
            ink.draw_line(p-Vector2(2,88),p+Vector2(-2,88),brass,3,true)
            for h in [-94,94]:
                var end:=at+Vector2(0,h)
                ink.draw_line(end,end+Vector2(92*side,0),pipe,12,true)
                bolt(end+Vector2(76*side,0))
        caption("8 kg" if i==study.focus else "빈 통",at+Vector2(0,121),146,18,blue)
        if live and i!=study.focus:
            for n in 3:
                var up:=at+Vector2(0,7+24*n)
                ink.draw_polyline(PackedVector2Array([up+Vector2(-16,9),up,up+Vector2(16,9)]),blue,3,true)
    for i in 2:
        var btn:=rect($Push if i else $Swap)
        focus_box(btn,brass if i else blue,2.1)
        caption("압력 보내기" if i else "통 바꾸기",btn.get_center(),208,21,cream,note)
