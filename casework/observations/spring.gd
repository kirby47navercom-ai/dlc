@tool
extends Node2D
## 감긴 스프링과 맞물린 황동 톱니를 노출하는 회중시계 뒷면.
@export var metal := Color("d39e54"):
    set(value):
        metal = value
        queue_redraw()
@export var steel := Color("244550"):
    set(value):
        steel = value
        queue_redraw()
@export_range(4,12,1) var coils := 9:
    set(value):
        coils = value
        queue_redraw()
const LIGHT := Color("ffe4a1")
const SHADE := Color("613820")
const INK := Color("131e28")


func _ring(p: Vector2, r: float, c: Color, thickness: float) -> void:
    draw_arc(p, r, 0, TAU, 88, c, thickness, true)


func _screw(p: Vector2, r: float) -> void:
    draw_circle(p + Vector2(1,2), r + 1, INK,true,-1,true)
    draw_circle(p, r, LIGHT,true,-1,true)
    draw_circle(p, r * .8, metal,true,-1,true)
    var d := Vector2(.59,-.48)*r
    draw_line(p-d,p+d,SHADE,1.9,true)


func _pinion(p: Vector2, r: float, count: int, phase: float) -> void:
    var teeth := PackedVector2Array()
    for i in count:
        for j in 4:
            var radius := r + (3.5 if j in [1,2] else -3.5)
            teeth.append(p + Vector2.RIGHT.rotated(phase + (i + j / 4.0) * TAU / count)*radius)
    teeth.append(teeth[0])
    draw_colored_polygon(teeth,metal)
    draw_polyline(teeth,LIGHT,1.1,true)
    _ring(p, r-7, SHADE, 3.0)
    draw_circle(p,r-8,steel,true,-1,true)
    for i in 6:
        var ray := Vector2.RIGHT.rotated(phase + i*PI/3.)
        draw_line(p,p+ray*(r-6),SHADE,6.5,true)
        draw_line(p,p+ray*(r-6),metal,4.5,true)
    _screw(p,r*.24)


func _draw() -> void:
    var origin := Vector2.ZERO
    draw_circle(Vector2(1,4),124,Color("12111999"),true,-1,true)
    draw_circle(origin,122,metal,true,-1,true)
    _ring(origin,120,LIGHT,2)
    _ring(origin,115,SHADE,3)
    draw_circle(origin,106,INK,true,-1,true)
    _ring(origin,102,steel,6)
    var hub := Vector2(-22,19)
    draw_circle(hub,68,SHADE,true,-1,true)
    _ring(hub,68,metal,4)
    _ring(hub,65,LIGHT,1.5)
    draw_circle(hub,61,INK,true,-1,true)
    var spring := PackedVector2Array()
    for i in coils*54 + 1:
        var t := float(i)/54.
        spring.append(hub + Vector2.LEFT.rotated(t*TAU) * lerpf(9,59,t/coils))
    spring.append(hub + Vector2(-59,-14))
    draw_polyline(spring,Color("7b9798"),4.2,true)
    draw_polyline(spring,Color("e5e4bf"),1.9,true)
    _screw(hub,8)
    _pinion(Vector2(43,-44),33,16,.0)
    _pinion(Vector2(72,6),24,12,.18)
    _pinion(Vector2(-8,-70),23,11,.27)
    for i in 6:
        _screw(Vector2.UP.rotated(i*PI/3.+.15)*110,4.5)
