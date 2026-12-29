extends Control
## 압정 좌표를 부모 지면에서 직접 읽어 편집기 배치를 따른다.
@export var thread := Color("a33929")
@export var verified := Color("21665e")
@export var graphite := Color("263952")
@export_range(6.0, 19.0) var slash := 11.0
var board
var notes := {}
var _stretch := 1.0
var _latest := -1
var _loose := Vector2.INF


func pull(point := Vector2.INF) -> void:
    var end := get_global_transform_with_canvas().affine_inverse() * point if point.is_finite() else Vector2.INF
    if end != _loose:
        _loose = end
        queue_redraw()


func show_links(value, marks := {}) -> void:
    board = value
    notes = marks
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
    return get_global_transform().affine_inverse() * (anchor.get_global_transform() * (anchor.size * Vector2(.5,.36)))


func _draw() -> void:
    if not board:
        return
    # 확정된 실 위에 현재 잡은 실을 마지막으로 그린다.
    var notches := []
    for layer in board.claims.size()+int(board.inking):
        var preview: bool = layer==board.claims.size()
        var i: int = board.row if preview else layer
        if not preview and board.inking and i==board.row:
            continue
        var j: int = board.target if preview else board.wire(i)
        if j<0:
            continue
        var a := _pin("Claims",i)
        var free_end := preview and _loose.is_finite()
        var b := _loose if free_end else _pin("Findings",j)
        var tint := Color("ba7325") if preview else thread
        if board.reviewed and not preview and board.correct(i):
            tint = verified
        if not preview and _latest==i and _stretch<1.0:
            b = a.lerp(b,1.0-pow(1.0-_stretch,3))
        var threadline := PackedVector2Array()
        for n in 25:
            var u := n/24.0
            threadline.append(a.lerp(b,u)+Vector2(0,sin(u*PI)*(8+(i%3)*4)))
        if preview:
            var accent: Color = thread if not free_end and board.occupied() else verified
            draw_polyline(threadline,Color("fff4d9db"),6.0,true)
            for n in range(0,24,2):
                draw_line(threadline[n],threadline[n+1],accent,4.0,true)
            draw_arc(b,19.0,0,TAU,40,accent,3.0,true)
            draw_circle(a,5.2,accent,true,-1,true)
            continue
        draw_polyline(threadline,Color("4c1c1466"),6.0,true)
        draw_polyline(threadline,tint,3.7 if board.row==i else 2.4,true)
        draw_circle(a,5.2,tint,true,-1,true)
        draw_circle(b,5.2,tint,true,-1,true)
        if notes.has(i) and not board.reviewed:
            # Stay close to the left pin so crossing lines remain distinct.
            var along := (threadline[4]-a).normalized()
            notches.append([a + along * 33.0, along])
        if board.reviewed and not board.correct(i):
            # 색을 구분하기 어려워도 틀린 실을 찾게 가위표를 겹친다.
            var knot := threadline[12]
            for arm in [Vector2(9,9), Vector2(9,-9)]:
                draw_line(knot-arm,knot+arm,Color("fff4d9"),7.0,true)
                draw_line(knot-arm,knot+arm,tint,3.4,true)
    for notch in notches:
        var start: Vector2 = notch[0]
        var along: Vector2 = notch[1]
        var pen := along.rotated(-1.13) * slash
        for n in 2:
            var center := start + along * (n * 7.0)
            draw_line(center-pen,center+pen,Color("fff2cb"),6.2,true)
            draw_line(center-pen,center+pen,graphite,3.0,true)
