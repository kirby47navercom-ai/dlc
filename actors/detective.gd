extends CharacterBody2D

signal jumped
signal stepped
signal dashed
signal struck_floor(at: Vector2)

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
            reset_motion_input()
var mobility := true:
    set(value):
        if mobility != value:
            mobility = value
            cancel_run()
            reset_motion_input()
@export_range(0.15, 0.45, 0.01, "suffix:s") var dash_double_tap := 0.24
var _run_mode := false
var _run_latched := false
var _tap_left := 0.0
var crouched := false
var examining := false
var facing := 1.0
var _stand_x := NAN
var _restored_pavement := Vector2.INF
var _grace := 0.0
var _jump_buffer := 0.0
var _blocked_until: Dictionary[StringName, int] = {}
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


func _ready() -> void:
    var prefs := get_tree().get_first_node_in_group(&"player_preferences")
    if prefs:
        prefs.changed.connect(_run_options.bind(prefs))
        prefs.movement_reset.connect(cancel_run)
        _run_options(prefs)


func _run_options(prefs: Node) -> void:
    var next: bool = prefs.values.run_mode == 1
    if next != _run_mode:
        _run_mode = next
        cancel_run()


func cancel_run() -> void:
    _run_latched = false
    _tap_left = 0.0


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


# Godot keeps the press edge until the physics tick, even when the desktop
# or a dialogue has already consumed and released the key.
func consume_motion_press(action: StringName) -> void:
    _blocked_until[action] = Engine.get_physics_frames() + 1


func motion_just_pressed(action: StringName) -> bool:
    return Input.is_action_just_pressed(action) and Engine.get_physics_frames() > _blocked_until.get(action, -1)


func reset_motion_input(clear_jump := true) -> void:
    _tap_left = 0.0
    for action: StringName in [&"jump", &"sprint", &"crouch"]:
        if Input.is_action_pressed(action) or Input.is_action_just_pressed(action):
            consume_motion_press(action)
            if action == &"jump":
                clear_jump = true
    if clear_jump:
        _grace = 0.0
        _jump_buffer = 0.0


## 조작 중 장치를 가리지 않도록 물리 이동과 기존 보행 원화를 그대로 사용한다.
func stand_at(marker: Node2D) -> void:
    await take_place(marker.global_position.x, 1.0)


## Keep a hand-to-hand exchange on the pavement, including a right-side approach.
func take_place(x: float, look: float) -> void:
    _stand_x = x
    # 입력 직전 떠올랐다면 착지까지 기다린다. 복귀 전에 원래 발판에 서 있어야 한다.
    var wait := absf(global_position.x - _stand_x) / run_speed + 2.0 * jump_speed / gravity
    while (absf(global_position.x - _stand_x) > 0.3 or not is_on_floor()) and wait > 0.0:
        await get_tree().physics_frame
        if can_process():
            wait -= get_physics_process_delta_time()
        if _stand_x != x:
            return
    if facing != look:
        facing = look
        if film_stage() >= 2:
            await get_tree().create_timer(art.turn_time, false, true).timeout
    if _stand_x == x:
        _stand_x = NAN


func positioning() -> bool:
    return is_finite(_stand_x)


## A verified sidewalk can be drawn (and paused) before move_and_slide
## has produced a floor contact. Never carry it into a jump or a new step.
func on_restored_pavement() -> bool:
    return position == _restored_pavement and velocity == Vector2.ZERO


## A pause freezes the last stride too. A requested save may keep those
## coordinates, but never a dash, a wall kick or a scripted walk.
func can_mark_pavement(player_save: bool) -> bool:
    if not is_on_floor() and not on_restored_pavement():
        return false
    if not is_physics_processing() or positioning() or _dash_time > 0 or _kick_time > 0:
        return false
    return can_move if player_save else absf(velocity.x) <= 1


func arrive(restored_pavement := false) -> void:
    _restored_pavement = position if restored_pavement else Vector2.INF
    _stand_x = NAN
    cancel_run()
    reset_motion_input()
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


func _physics_process(delta: float) -> void:
    _restored_pavement = Vector2.INF
    if can_move:
        _boost_time = maxf(0.0, _boost_time - delta)
    _precision_left = maxf(0.0, _precision_left - delta)
    _landing = maxf(0.0, _landing - delta)
    var can_step := can_move and _landing <= 0.0
    var direction := Input.get_axis(left_action, right_action) if can_step else 0.0
    var sprint_press := can_move and mobility and motion_just_pressed(&"sprint")
    var dash_press := sprint_press
    if _run_mode:
        _tap_left = maxf(0.0,_tap_left-delta)
        if sprint_press and is_on_floor():
            # Two grounded presses retain the old steam dash and leave the
            # previous gait intact. A single press responds on this tick.
            dash_press = boost and _tap_left > 0.0
            _run_latched = not _run_latched
            _tap_left = 0.0 if dash_press else dash_double_tap
        elif not is_on_floor():
            _tap_left = 0.0
    var running := mobility and (_run_latched if _run_mode else Input.is_action_pressed(&"sprint"))
    crouched = can_move and mobility and is_on_floor() and Input.is_action_pressed(&"crouch")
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
    if can_move and mobility and motion_just_pressed(&"jump"):
        _jump_buffer = jump_buffer_time
    _dash_time -= delta
    _dash_wait -= delta
    _kick_time -= delta
    if not can_move:
        _dash_time = 0.0
        _kick_time = 0.0
    var start_dash := boost and _dash_wait <= 0 and dash_press
    if start_dash:
        if traversal.steer(direction,dash_duration):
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
    $Wake.emitting = boost and _dash_time > 0
    if not grounded and landing_speed > 250 and is_on_floor() and _model and _model.has("ANI_03"):
        _precision_left = _model.CATALOG.landing_window
    if not grounded and is_on_floor() and traversal.plunging and can_move and mobility:
        struck_floor.emit(global_position)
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
