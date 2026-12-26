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
## 세 개의 흠집은 탁본 순서와 무관한 받침의 짝 표식이다.
const GROOVES := [2,3,1]
const PAPER := [2,0,1]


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


static func cut_mark(canvas: CanvasItem, at: Vector2, number: int, unit: float, color: Color) -> void:
    for i in GROOVES[number]:
        var dx: float = (i - (GROOVES[number]-1)*.5)*unit*1.2
        var rim := at+Vector2(dx,0)
        canvas.draw_polyline(PackedVector2Array([rim+Vector2(-.34,0.)*unit,
                rim+Vector2(0.,.64)*unit,rim+Vector2(.34,0.)*unit]),color,maxf(1.75,unit*.21),true)


func _draw() -> void:
    var marks := angles()
    var pitch := size.x / marks.size()
    var radius := minf(pitch*.405, size.y*.65)
    for i in marks.size():
        var slot: int = PAPER[i]
        var at := Vector2(pitch*(i+.5), size.y*.5 + radius*.35)
        impression(self, at, radius, 2, marks[slot], ink, chalk)
        cut_mark(self,at+Vector2(0,radius*.20),slot,clampf(radius*.28,6.0,14.0),ink)
