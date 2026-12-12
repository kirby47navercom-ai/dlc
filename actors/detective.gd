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
var boost := false
var wind := 0.0
var _dash_time := 0.0
var _dash_wait := 0.0
var _kick_time := 0.0
var _kick_velocity := 0.0
var _wall_ready := true
@export var dash_speed := 1130.0
@export var dash_duration := 0.21


var _boost_time := 0.0
var _model
var _tuned := 1.0
var _agile := false
var _combo := false
var _landing := 0.0
var _still := false
var _roll: Tween


func configure(model) -> void:
    _model = model
    _tuned = 1.0 + model.tune("OC_SPEED")*0.03
    _agile = model.has("MOV_AGILE")
    boost = model.has("MOV_DASH")
    mobility = model.has("MOV_BASE")
    _still = not mobility
    $Dust.visible = mobility
    $Wake.visible = boost


func arrive() -> void:
    _boost_time = 3.0 if _model and _model.has("ACH_CASE1") else 0.0
    _combo = false
    _dash_time = 0
    _kick_time = 0


func wire_release() -> void:
    _combo = _model and _model.has("MOV_FLOW")


func _physics_process(delta: float) -> void:
    if can_move:
        _boost_time = maxf(0.0, _boost_time - delta)
    _landing = maxf(0.0, _landing - delta)
    var can_step := can_move and _landing <= 0.0
    var direction := Input.get_axis(left_action, right_action) if can_step else 0.0
    var running := mobility and Input.is_action_pressed(&"sprint")
    crouched = can_move and mobility and is_on_floor() and Input.is_action_pressed(&"crouch")
    if crouched:
        direction = 0.0
    if is_on_floor():
        _grace = 0.085
        _wall_ready = true
    else:
        _grace -= delta
        velocity.y += gravity * delta
    _jump_buffer -= delta
    if not can_move or not mobility:
        _jump_buffer = 0
    elif Input.is_action_just_pressed(&"jump"):
        _jump_buffer = 0.115
    _dash_time -= delta
    _dash_wait -= delta
    _kick_time -= delta
    if not can_move:
        _dash_time = 0.0
        _kick_time = 0.0
    if boost and can_move and _dash_wait <= 0 and Input.is_action_just_pressed(&"sprint"):
        _dash_time = dash_duration
        _dash_wait = 0.39 if _model and _model.has("MOV_FLOW") else 0.60
    if boost and _wall_ready and is_on_wall_only() and _jump_buffer > 0:
        _wall_ready = false
        _kick_time = 0.20
        _kick_velocity = get_wall_normal().x * run_speed
        _dash_time = 0.0
        _grace = 0.01
    if _combo and _jump_buffer > 0:
        _combo = false
        _grace = 0.08
        $Wake.restart()
    if _jump_buffer > 0 and _grace > 0:
        _jump_buffer = 0
        _grace = 0
        velocity.y = -jump_speed
        jumped.emit()
    var pace := run_speed if running else walk_speed
    if not running and _model and _model.rank() >= 3:
        pace *= 1.1
    if _agile:
        pace *= 1.15
        if not is_on_floor() and not running:
            pace *= 1.09
    if _boost_time > 0:
        pace *= 1.1
    velocity.x = direction * (pace * _tuned if mobility else stripped_speed)
    if not is_zero_approx(direction):
        facing = signf(direction)
        art.transform = Transform2D(Vector2(facing, 0), Vector2.DOWN, Vector2.ZERO)
    if _kick_time > 0:
        velocity.x = _kick_velocity
    elif _dash_time > 0:
        velocity.x = facing * dash_speed * _tuned
    elif can_move and not is_on_floor():
        velocity.x += wind
    var landing_speed := velocity.y
    move_and_slide()
    $Dust.emitting = mobility and is_on_floor() and absf(velocity.x)>2
    $Wake.emitting = boost and _dash_time > 0
    art.skew = (-0.115 * facing if running and _agile and absf(velocity.x)>1 else 0.0)
    if landing_speed > 1130 and is_on_floor() and _model and mobility:
        if _model.has("ACH_ROOF"):
            if _roll: _roll.kill()
            _roll = create_tween()
            _roll.tween_property(art,"scale:y",0.77,0.06)
            _roll.tween_property(art,"scale:y",1.0,0.14).set_trans(Tween.TRANS_BACK)
            $Dust.restart()
        else:
            _landing = 0.10
    if is_on_floor() and not Input.is_action_pressed(&"jump") and _combo and landing_speed > 50:
        _combo = false
    $Shadow.visible = is_on_floor()
    if _still:
        _play($Art/Idle, &"idle")
        clip.pause()
        clip.frame = 0
    elif not is_on_floor():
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
        if not _still and not clip.is_playing(): clip.play(animation)
        return
    clip.stop()
    clip.hide()
    clip = next
    clip.show()
    clip.play(animation)
    if clip == $Art/Pose:
        clip.offset.y = -clip.sprite_frames.get_frame_texture(animation, 0).get_height()
