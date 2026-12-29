@tool
extends Control
## A soft two-stroke pencil cross, drawn in the margin rather than through the text.
@export var pigment := Color("a13120")
@export_range(.06,.48,.01,"suffix:s") var duration := .18
@export_range(1.0,6.0,.25) var thickness := 3.0
var _amount := 1.0:
    set(value):
        _amount = value
        queue_redraw()
var _stroke: Tween


func _ready() -> void:
    if not Engine.is_editor_hint():
        hide()


func note(inked: bool, animate: bool) -> void:
    if visible == inked:
        return
    if _stroke:
        _stroke.kill()
    visible = inked
    _amount = 1.0
    if inked and animate:
        _amount = 0
        _stroke = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        _stroke.tween_property(self, "_amount", 1.0, duration)


func _draw() -> void:
    for i in 2:
        var f := clampf(_amount * 2 - i, 0, 1)
        if f <= 0:
            return
        var p := (Vector2(.09,.22) if not i else Vector2(.91,.12)) * size
        var q := (Vector2(.86,.87) if not i else Vector2(.12,.91)) * size
        var bend := (Vector2(.46,.49) if not i else Vector2(.53,.54)) * size
        var line := PackedVector2Array([p, p.lerp(bend, minf(f * 2, 1.0))])
        if f > .5:
            line.append(bend.lerp(q, f * 2 - 1))
        draw_polyline(line, Color("ffeed4c6"), thickness + 3.0, true)
        draw_polyline(line, pigment, thickness, true)
        draw_line(p + Vector2(2,-3), p.lerp(q, f), Color(pigment, .52), 1.25, true)
