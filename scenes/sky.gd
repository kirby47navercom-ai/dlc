extends Sprite2D

@export_range(0, 1) var depth := 0.235
@onready var start := position


func _process(_delta: float) -> void:
    var scroll := -get_viewport().canvas_transform.origin.x
    position.x = start.x + scroll * (1.0 - depth)
