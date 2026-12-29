extends Node2D
## One mechanical brake per stroke. Only the press clock slows. The same
## control works anywhere on the dial, including the counterfeit mark.
@export_range(.1,.8,.01,"suffix:s") var hold := .4
@export_range(.05,.6,.01) var rate := .18
@export_range(120,260,1) var radius := 206.0
@export var printable: Material
@export var ink := Color("12393e")
@export var glint := Color("b1f5dc")
@export var tracing_ink := Color("ffefd1")
@export_range(116, 230, 1) var tracing_radius := 180.0
var tracking := false
@onready var reel: TextureRect = $"../Mechanism"
@onready var key = $"../../../Instructions/Brake"
@onready var _wash: Material = reel.material
@onready var _spacing: int = key.get_parent().get_theme_constant("separation")
var _enabled := false
var _calm := false
var _spent := false
var _held := false
var remaining := 0.0
var _bearing := 0.0
var _backward := false


func begin(enabled: bool, waiting: bool, calm: bool, trace := false) -> void:
    tracking = trace
    finish()
    _enabled = enabled
    _held = waiting
    _calm = calm
    _spent = false
    key.visible = enabled
    key.get_parent().add_theme_constant_override("separation",24 if enabled else _spacing)
    _update_key()


func _update_key() -> void:
    key.clickable = _enabled and not _held and not _spent
    key.modulate.a = 1.0 if key.clickable or remaining>0.0 else .58


func press() -> bool:
    if not _enabled or _spent or _held:
        return false
    _spent = true
    remaining = hold
    if not _calm:
        reel.material = printable
    show()
    _update_key()
    return true


func follow(needle: float, backward: bool) -> void:
    if remaining > 0 or tracking:
        _bearing = needle
        _backward = backward
        queue_redraw()


func motion(calm: bool) -> void:
    _calm = calm
    if remaining > 0.0:
        reel.material = _wash if calm else printable


func step(delta: float) -> float:
    if remaining <= 0.0:
        return delta
    var part := minf(delta,remaining)
    remaining -= part
    if remaining <= 0.00001:
        finish()
    return (delta-part) + part*rate


func turned() -> void:
    _spent = false
    finish()


func hold_at_gold(active: bool) -> void:
    _held = active
    finish()


func finish() -> void:
    remaining = 0.0
    visible = tracking
    queue_redraw()
    reel.material = _wash
    _update_key()


func stop() -> void:
    _enabled = false
    tracking = false
    finish()
    key.hide()
    key.get_parent().add_theme_constant_override("separation",_spacing)


func _draw() -> void:
    if not visible:
        return
    if tracking and not _held:
        var sign_ := -1 if _backward else 1
        var tip := Vector2.UP.rotated(_bearing)*tracing_radius
        var forward := tip.normalized().orthogonal() * -sign_
        for n in range(1, 6):
            var dot := Vector2.UP.rotated(_bearing - sign_ * n * .072) * tracing_radius
            draw_circle(dot,5.7,ink,true,-1,true)
            draw_circle(dot,3.2,tracing_ink,true,-1,true)
        var head := PackedVector2Array([tip - forward.rotated(.7)*21.0, tip, tip - forward.rotated(-.7)*21.0])
        draw_polyline(head,ink,10.0,true)
        draw_polyline(head,tracing_ink,5.2,true)
    if remaining <= 0:
        return
    var marks := 9 if _calm else ceili(9.0*remaining/hold)
    for i in marks:
        var angle := _bearing + (1 if _backward else -1) * (.09+.068*i)
        var at := (Vector2.UP.rotated(angle)*radius).snapped(Vector2.ONE*4.0)
        draw_rect(Rect2(at-Vector2.ONE*6.0,Vector2.ONE*12),ink)
        draw_rect(Rect2(at-Vector2.ONE*4.0,Vector2.ONE*8),glint)
