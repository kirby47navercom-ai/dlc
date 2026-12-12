extends Control
## 압정 좌표를 부모 지면에서 직접 읽어 편집기 배치를 따른다.
@export var thread := Color("a33929")
@export var verified := Color("21665e")
var board
var _stretch := 1.0
var _latest := -1


func show_links(value) -> void:
    board = value
    queue_redraw()


func stitch(row: int) -> void:
    _latest = row
    _stretch = 0.0
    set_process(true)


func _process(delta: float) -> void:
    if not board:
        set_process(false)
        return
    if _stretch<1.0:
        _stretch = minf(1.0,_stretch+delta*6.0)
        queue_redraw()
    else:
        set_process(false)


func _pin(side: String, index: int) -> Vector2:
    var anchor: Control = get_parent().get_node("%s/Row%d/Pin" % [side,index])
    return anchor.global_position + anchor.size * Vector2(.5,.36) - global_position


func _draw() -> void:
    if not board:
        return
    for i in board.claims.size():
        var preview: bool = board.inking and board.row==i
        var j: int = board.target if preview else board.wire(i)
        if j<0:
            continue
        var a := _pin("Claims",i)
        var b := _pin("Findings",j)
        var tint := Color("ba7325") if preview else thread
        if board.reviewed and not preview and board.correct(i):
            tint = verified
        if _latest==i and _stretch<1.0:
            b = a.lerp(b,1.0-pow(1.0-_stretch,3))
        var threadline := PackedVector2Array()
        for n in 25:
            var u := n/24.0
            threadline.append(a.lerp(b,u)+Vector2(0,sin(u*PI)*(8+(i%3)*4)))
        draw_polyline(threadline,Color("4c1c1466"),6.0,true)
        draw_polyline(threadline,tint,3.7 if board.row==i else 2.4,true)
        draw_circle(a,5.2,tint,true,-1,true)
        draw_circle(b,5.2,tint,true,-1,true)
