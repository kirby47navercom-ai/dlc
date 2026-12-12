extends CharacterBody2D

signal jumped
signal stepped

@export_group("이동")
@export var left_action: StringName = &"left"
@export var right_action: StringName = &"right"
@export_range(1, 1200, 1, "suffix:px/s") var walk_speed := 320.0
@export_range(1, 1200, 1, "suffix:px/s") var run_speed := 565.0
@export var stripped_speed := 227.0
@export var gravity := 2250.0
@export var jump_speed := 1025.0

@onready var art: Node2D = $Art
@onready var clip: AnimatedSprite2D = $Art/Idle
var can_move := true
var mobility := true
var crouched := false
var examining := false
var facing := 1.0
var _grace := 0.0
var _jump_buffer := 0.0
var _pace := 0.0


func _physics_process(delta: float) -> void:
    var direction := Input.get_axis(left_action, right_action) if can_move else 0.0
    var running := mobility and Input.is_action_pressed(&"sprint")
    crouched = can_move and mobility and is_on_floor() and Input.is_action_pressed(&"crouch")
    if crouched:
        direction = 0.0
    if is_on_floor():
        _grace = 0.085
    else:
        _grace -= delta
        velocity.y += gravity * delta
    _jump_buffer -= delta
    if not can_move or not mobility:
        _jump_buffer = 0
    elif Input.is_action_just_pressed(&"jump"):
        _jump_buffer = 0.115
    if _jump_buffer > 0 and _grace > 0:
        _jump_buffer = 0
        _grace = 0
        velocity.y = -jump_speed
        jumped.emit()
    var pace := run_speed if running else walk_speed
    velocity.x = direction * (pace if mobility else stripped_speed)
    if not is_zero_approx(direction):
        facing = signf(direction)
        art.transform = Transform2D(Vector2(facing, 0), Vector2.DOWN, Vector2.ZERO)
    move_and_slide()
    $Shadow.visible = is_on_floor()
    if not is_on_floor():
        _play($Art/Pose, &"up" if velocity.y < 0 else &"down")
    elif examining or crouched:
        _play($Art/Pose, &"crouch" if crouched else &"look")
    elif absf(velocity.x) > 1:
        if running:
            _play($Art/Run, &"run")
        else:
            _play($Art/Walk, &"walk")
            clip.speed_scale = 1.0 if mobility else 0.72
        _pace += absf(velocity.x) * delta
        if _pace >= 137:
            _pace = 0
            stepped.emit()
    else:
        _play($Art/Idle, &"idle")


func _play(next: AnimatedSprite2D, animation: StringName) -> void:
    if next == clip and clip.animation == animation:
        return
    clip.stop()
    clip.hide()
    clip = next
    clip.show()
    clip.play(animation)
    if clip == $Art/Pose:
        clip.offset.y = -clip.sprite_frames.get_frame_texture(animation, 0).get_height()
