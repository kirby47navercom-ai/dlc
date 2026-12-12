extends CharacterBody2D

@export_group("이동")
@export var left_action: StringName = &"ui_left"
@export var right_action: StringName = &"ui_right"
@export_range(1.0, 1200.0, 1.0, "suffix:px/s") var walk_speed := 240.0

@onready var art: Node2D = $Art

var can_move := true


func _physics_process(delta: float) -> void:
    var direction := Input.get_axis(left_action, right_action) if can_move else 0.0
    velocity.x = direction * walk_speed
    if not is_zero_approx(direction):
        art.scale.x = absf(art.scale.x) * signf(direction)
    if not is_on_floor():
        velocity += get_gravity() * delta
    move_and_slide()
