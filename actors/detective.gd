extends CharacterBody2D

signal jumped
signal stepped
signal dashed

@export_group("이동")
@export var left_action: StringName = &"left"
@export var right_action: StringName = &"right"
@export_range(1, 1200, 1, "suffix:px/s") var walk_speed := 320.0
@export_range(1, 1200, 1, "suffix:px/s") var run_speed := 565.0
@export var stripped_speed := 227.0
@export var gravity := 2250.0
@export var jump_speed := 1025.0
@export_range(0.0, 0.25, 0.005, "suffix:s") var coyote_time := 0.10
@export_range(0.01, 0.25, 0.005, "suffix:s") var jump_buffer_time := 0.12

@onready var art: Node2D = $Art
@onready var clip: AnimatedSprite2D = $Art/Idle
@onready var traversal = $Traversal
var can_move := true:
    set(value):
        if can_move != value:
            can_move = value
            _stand_x = NAN
            _clear_jump()
var mobility := true:
    set(value):
        if mobility != value:
            mobility = value
            _clear_jump()
var crouched := false
var pointer_crouch := false
enum DashRequest { NONE, FORWARD, UP }
var _pointer_dash := DashRequest.NONE
var _pointer_direction := 0.0
var _pointer_time := 0.0
var _pointer_goal := NAN
@export_range(0.1, 0.5, 0.01) var pointer_step_seconds := 0.23
var examining := false
var facing := 1.0
var _stand_x := NAN
var _grace := 0.0
var _jump_buffer := 0.0
var _ignore_jump := false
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
var _precision_left := 0.0


func configure(model) -> void:
    _model = model
    $Traversal.proofs = model.research
    _tuned = 1.0 + model.tune("OC_SPEED")*0.03
    _agile = model.has("MOV_AGILE")
    boost = model.has("MOV_DASH")
    mobility = model.has("MOV_BASE")
    _still = not mobility
    $Dust.visible = mobility
    $Wake.visible = boost
    $DashSteam.visible = boost


func film_stage() -> int:
    return 4 if _model == null else _model.motion_stage()


# 실제로 바닥을 떠났을 때만 정점 보너스가 열린다. 평지에 서 있거나 문을 통과할 때는 제외한다.
func precision_pickup() -> bool:
    if not _model or not _model.has("ANI_03"):
        return false
    var high: bool = not is_on_floor() and clip.animation == &"apex" and absf(velocity.y) <= _model.CATALOG.apex_window_speed
    if _precision_left <= 0.0 and not high:
        return false
    _dash_wait = 0.0
    return true


func _clear_jump() -> void:
    cancel_pointer()
    _grace = 0.0
    _jump_buffer = 0.0
    _ignore_jump = Input.is_action_pressed(&"jump") or Input.is_action_just_pressed(&"jump")


## 조작 중 장치를 가리지 않도록 물리 이동과 기존 보행 원화를 그대로 사용한다.
func stand_at(marker: Node2D) -> void:
    _stand_x = marker.global_position.x
    # 입력 직전 떠올랐다면 착지까지 기다린다. 복귀 전에 원래 발판에 서 있어야 한다.
    var wait := absf(global_position.x - _stand_x) / run_speed + 2.0 * jump_speed / gravity
    while (absf(global_position.x - _stand_x) > 0.3 or not is_on_floor()) and wait > 0.0:
        await get_tree().physics_frame
        if can_process():
            wait -= get_physics_process_delta_time()
    if facing < 0.0:
        facing = 1.0
        if film_stage() >= 2:
            await get_tree().create_timer(art.turn_time, false, true).timeout
    _stand_x = NAN


func positioning() -> bool:
    return is_finite(_stand_x)


## A pause freezes the last stride too. A requested save may keep those
## coordinates, but never a dash, a wall kick or a scripted walk.
func can_mark_pavement(player_save: bool) -> bool:
    if not is_on_floor() or not is_physics_processing() or positioning() or _dash_time > 0 or _kick_time > 0:
        return false
    return can_move if player_save else absf(velocity.x) <= 1


func arrive() -> void:
    _stand_x = NAN
    _clear_jump()
    art.reset_motion()
    traversal.reset()
    _dash_wait = 0.0
    _precision_left = 0.0
    _landing = 0.0
    _boost_time = 3.0 if _model and _model.has("ACH_CASE1") else 0.0
    _combo = false
    _wall_ready = true
    _dash_time = 0
    _kick_time = 0


func ask_otto() -> bool:
    if not traversal.support():
        return false
    _kick_time = 0.0
    _dash_time = 0.0
    _jump_buffer = 0.0
    jumped.emit()
    return true


func wire_begin() -> void:
    # The cable replaces physics until arrival. Retire the old dash, wall kick
    # and dive now, before the next physics tick can be suspended.
    _dash_time = 0.0
    _kick_time = 0.0
    _combo = false
    velocity = Vector2.ZERO
    traversal.interrupt()
    $Wake.emitting = false
    set_physics_process(false)


func wire_release() -> void:
    set_physics_process(true)
    _combo = _model and _model.has("MOV_FLOW")


func cancel_pointer() -> void:
    pointer_crouch = false
    _pointer_dash = DashRequest.NONE
    _pointer_time = 0.0
    _pointer_direction = 0.0
    _pointer_goal = NAN


func prompt_step(code: int) -> void:
    if can_move:
        cancel_pointer()
        _pointer_direction = -1.0 if code == KEY_A else 1.0
        _pointer_time = pointer_step_seconds


func walk_to_x(target: float) -> void:
    if can_move:
        cancel_pointer()
        _pointer_goal = target


func prompt_jump(target := NAN) -> void:
    if can_move and mobility:
        pointer_crouch = false
        _jump_buffer = jump_buffer_time
        if is_finite(target):
            walk_to_x(target)


func prompt_movement(code: int, target := NAN, upward := false) -> bool:
    match code:
        KEY_A, KEY_D:
            prompt_step(code)
        KEY_SPACE when mobility:
            prompt_jump(target)
        KEY_S when mobility and can_move:
            var engage := not pointer_crouch
            cancel_pointer()
            pointer_crouch = engage
        KEY_SHIFT when mobility and can_move and boost:
            _pointer_dash = DashRequest.UP if upward else DashRequest.FORWARD
        _:
            return false
    return true


func _physics_process(delta: float) -> void:
    if can_move:
        _boost_time = maxf(0.0, _boost_time - delta)
    _precision_left = maxf(0.0, _precision_left - delta)
    _landing = maxf(0.0, _landing - delta)
    var can_step := can_move and _landing <= 0.0
    var direction := Input.get_axis(left_action, right_action) if can_step else 0.0
    if is_finite(_pointer_goal):
        # Keep the same collisions, acceleration modifiers and landing recovery as
        # keyboard play. An explicit direction or a solid wall ends the walk.
        var remaining := _pointer_goal - global_position.x
        if direction or not can_move or Input.is_action_pressed(&"crouch") or absf(remaining) < 0.5:
            cancel_pointer()
        elif can_step:
            direction = signf(remaining)
    if _pointer_direction:
        _pointer_time = maxf(0, _pointer_time - delta)
        if direction or not can_move or (_pointer_time <= 0 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
            cancel_pointer()
        elif can_step:
            direction = _pointer_direction
    var running := mobility and Input.is_action_pressed(&"sprint")
    if direction != 0.0 or Input.is_action_just_pressed(&"jump") or Input.is_action_pressed(&"crouch") or not is_on_floor():
        pointer_crouch = false
    crouched = can_move and mobility and is_on_floor() and (pointer_crouch or Input.is_action_pressed(&"crouch"))
    if crouched:
        direction = 0.0
    var grounded := is_on_floor()
    traversal.prime(delta,grounded,can_move and mobility,crouched)
    if grounded:
        _grace = coyote_time if can_move and mobility else 0.0
        _wall_ready = true
    else:
        velocity.y += gravity * delta
    _jump_buffer = maxf(0.0, _jump_buffer - delta)
    if _ignore_jump:
        _ignore_jump = Input.is_action_pressed(&"jump")
    elif can_move and mobility and Input.is_action_just_pressed(&"jump"):
        _jump_buffer = jump_buffer_time
    _dash_time -= delta
    _dash_wait -= delta
    _kick_time -= delta
    if not can_move:
        _dash_time = 0.0
        _kick_time = 0.0
    # Consume the click exactly once, including on cooldown. A missed upward
    # dash must not become a horizontal one on the ground.
    var upward := _pointer_dash == DashRequest.UP
    var requested := _pointer_dash != DashRequest.NONE
    _pointer_dash = DashRequest.NONE
    if upward and (grounded or traversal.aimed or not traversal.unlocked("roller")):
        requested = false
        upward = false
    var start_dash := boost and mobility and can_move and _dash_wait <= 0 and (requested or Input.is_action_just_pressed(&"sprint"))
    if start_dash:
        if traversal.steer(direction,dash_duration,upward):
            _kick_time = 0.0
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
    if _jump_buffer > 0 and (grounded or _grace > 0):
        _jump_buffer = 0
        _grace = 0
        velocity.y = -traversal.ground_jump(jump_speed,grounded)
        jumped.emit()
    elif _jump_buffer > 0.0 and not grounded and traversal.air_step():
        _jump_buffer = 0.0
        _dash_time = 0.0
        _kick_time = 0.0
        velocity.y = -traversal.step_speed
        jumped.emit()
    elif not grounded:
        # Test input before consuming the first airborne tick.
        _grace = maxf(0.0, _grace - delta)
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
    if is_finite(_pointer_goal):
        velocity.x = clampf((_pointer_goal - global_position.x) / delta, -absf(velocity.x), absf(velocity.x))
    if not is_zero_approx(direction):
        facing = signf(direction)
    if _kick_time > 0:
        velocity.x = _kick_velocity
        facing = signf(_kick_velocity)
    elif _dash_time > 0:
        velocity.x = facing * dash_speed * _tuned
        if start_dash:
            $DashSteam.direction = Vector2(-facing, -0.16)
            $DashSteam.restart()
            dashed.emit()
    elif can_move and not is_on_floor():
        velocity.x += wind
    if can_move and mobility:
        traversal.apply_air(delta,direction,_dash_time > 0)
    if not can_move and is_finite(_stand_x):
        var dx := _stand_x - global_position.x
        velocity.x = clampf(dx/delta, -run_speed, run_speed)
        if absf(dx) > 0.01:
            facing = signf(dx)
        running = true
    var requested_dx := velocity.x * delta
    var landing_speed := velocity.y
    move_and_slide()
    if is_finite(_pointer_goal) and is_on_floor() and is_on_wall() and is_zero_approx(velocity.x):
        cancel_pointer()
    $Wake.emitting = boost and _dash_time > 0
    if not grounded and landing_speed > 250 and is_on_floor() and _model and _model.has("ANI_03"):
        _precision_left = _model.CATALOG.landing_window
    if landing_speed > 1130 and is_on_floor() and _model and mobility and not _model.has("ACH_ROOF"):
        _landing = 0.10
    align_art()
    if is_on_floor() and not Input.is_action_pressed(&"jump") and _combo and landing_speed > 50:
        _combo = false
    $Shadow.visible = is_on_floor()
    art.present(delta, get_position_delta().x, is_on_floor(), velocity.y,
            running, _dash_time > 0.0, _still, requested_dx)


## 첫 화면이 물리 갱신보다 먼저 그려져도 저장한 방향을 보도록 한다.
func align_art() -> void:
    art.transform = Transform2D(Vector2(facing, 0), Vector2.DOWN, art.position)


func _play(next: AnimatedSprite2D, animation: StringName) -> void:
    if next == clip and clip.animation == animation:
        if animation == &"idle" and not _still and not clip.is_playing() and film_stage() == 4:
            clip.play(animation)
        return
    clip.stop()
    clip.position = Vector2.ZERO
    clip.rotation = 0.0
    clip.hide()
    clip = next
    clip.show()
    clip.play(animation)
