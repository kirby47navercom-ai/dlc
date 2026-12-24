@tool
extends Control
## 탁본, 수첩과 테라스가 같은 시료의 홈을 읽는다. 오른쪽 수평부터 반시계 방향.
const SAMPLE := preload("res://casework/observations/key_marks.tres")
@export var ink := Color("163847"):
    set(value):
        ink = value
        queue_redraw()
@export var chalk := Color("9f3323"):
    set(value):
        chalk = value
        queue_redraw()
@export_range(-1,2) var active := -1:
    set(value):
        active = value
        queue_redraw()


static func angles() -> PackedInt32Array:
    var turns := PackedInt32Array()
    for i in SAMPLE.marks.size():
        if SAMPLE.rule[0] & (1 << i):
            turns.append(SAMPLE.rule[i+1])
    return turns


static func radial(step: float) -> Vector2:
    return Vector2.RIGHT.rotated(-step * PI / 4.0)


static func impression(page: CanvasItem, base: Vector2, radius: float, arcs: int, wedge: float, line: Color, fill: Color) -> void:
    var weight := maxf(1.8, radius * 0.052)
    if arcs > 0:
        for i in arcs:
            page.draw_arc(base, radius * (1.0 - i * 0.17), PI, TAU, 45, line, weight, true)
        page.draw_line(base + Vector2.LEFT * radius, base + Vector2.RIGHT * radius, line, weight, true)
        for i in range(1,4):
            var d := radial(i) * radius
            page.draw_line(base + d * (.69 if i == 2 else .76), base + d, line, weight, true)
    if wedge >= 0.0:
        var direction := radial(wedge)
        var axis := direction * radius
        var edge := direction.orthogonal() * radius * .115
        page.draw_colored_polygon(PackedVector2Array([base + axis * .85, base + axis * .13 + edge, base + axis * .13 - edge]), fill)
        page.draw_circle(base, radius * .135, fill, true, -1, true)


func _draw() -> void:
    var marks := angles()
    var pitch := size.x / marks.size()
    var radius := minf(pitch*.405, size.y*.68)
    for i in marks.size():
        var at := Vector2(pitch*(i+.5), size.y*.5 + radius*.415)
        impression(self, at, radius, 2, marks[i], ink, chalk)
        if i == active:
            draw_line(at + Vector2(-radius, radius*.27), at + Vector2(radius, radius*.23), chalk, 3.0, true)
            draw_line(at + Vector2(-radius*.65, radius*.35), at + Vector2(radius*.95, radius*.31), chalk, 1.5, true)
