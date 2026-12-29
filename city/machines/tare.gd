extends Node2D
## Follow the arm through its existing animation, including failed weighings.
## The long baseline marks the balance point, not the required mass.
@export_range(36, 112, 2) var span := 81.0
@export var ink := Color("f4d090")
@export var accent := Color("ee6f48")
@export var paper := Color("ffe9b6")
@onready var beam := $"../Balance"
var _reading := -1.0


func _ready() -> void:
    visibility_changed.connect(_sync)
    _sync()


func _sync() -> void:
    set_process(is_visible_in_tree())
    _reading = -1.0


func _process(_delta: float) -> void:
    if not is_equal_approx(beam.progress,_reading):
        _reading = beam.progress
        queue_redraw()


func _draw() -> void:
    var p := Vector2(0,span*(beam.progress*2.0-1.0))
    draw_line(Vector2(0,-span),Vector2(0,span),ink,2.0,true)
    for n in range(-6,7):
        var y := span*n/6.0
        var w := 17 if n == 0 else 11 if n%2 == 0 else 6
        draw_line(Vector2(-w,y),Vector2(w,y),ink,3.0 if n == 0 else 1.6,true)
    if absf(p.y) > 3.0:
        draw_dashed_line(Vector2(-24,0),p-Vector2(24,0),accent,2.4,6.0)
    draw_colored_polygon(PackedVector2Array([p-Vector2(18,0),p+Vector2(6,-10),p+Vector2(6,10)]),paper)
    draw_colored_polygon(PackedVector2Array([p-Vector2(13,0),p+Vector2(4,-7),p+Vector2(4,7)]),Color("9e3322"))
