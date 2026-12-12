extends Node2D
## 그림의 발이 지나는 거리는 Walk/Run의 SpriteFrames 프레임 길이로 조정한다.
## Art의 원점과 좌우 반전은 이동 및 저해상도 연출이 관리하고 자세만 이곳에서 바꾼다.

# SpriteFrames에서 읽어 온 32비트 경계값과 보폭 누적값을 비교할 때 쓴다.
const PHASE_EPSILON := 0.0000001
const Film = preload("res://growth/film/frames.tres")

@export_group("발 디딤")
@export_range(24, 140, 0.5, "suffix:px") var walk_step := 64.0
@export_range(40, 180, 0.5, "suffix:px") var run_step := 96.0
@export var walk_soles := PackedFloat32Array([27, 24, 23, 17, 14, 8, -1, -4, -10, -15, -20, -22, 27, 26, 23, 18, 15, 7, 1, -4, -9, -12, -20, -22])
@export var run_soles := PackedFloat32Array([0, 0, 39, 24, 12, -3, -19, -36, -54, 0, 0, 39, 24, -7, -20, -36, -54, 0])
@export var shift_soles := PackedFloat32Array([28, 18, 5, -8, -39, 30, 0])
@export var ease_soles := PackedFloat32Array([0, 38, 12, -1, -8, 6, 28])
## 제자리 착지와 이동 착지 때 땅에 먼저 닿는 부츠의 위치.
@export var landing_soles := Vector2(0, 14)
@export_group("자세 전환")
@export_range(0.03, 0.2, 0.005, "suffix:s") var start_time := 0.07
@export_range(0.03, 0.2, 0.005, "suffix:s") var stop_time := 0.09
@export_range(0.03, 0.2, 0.005, "suffix:s") var turn_time := 0.10
@export_range(0.05, 0.2, 0.005, "suffix:s") var walk_brake_time := 0.10
@export_range(100, 500, 5, "suffix:px/s") var apex_speed := 280.0
@export_range(0.0, 4.0, 0.1, "suffix:°") var lean := 2.5

@onready var _actor = get_parent()
@onready var _dust: CPUParticles2D = $"../Dust"

# 접지한 발을 기준으로 한 주기. 첫 번째 부츠는 0, 반대쪽은 1에서 닿는다.
var _stage := 4
var _idle_at := 0.0
var _wind_time := 0.0
var _phase := 0.0
var _previous: StringName = &"idle"
var _direction := 1.0
var _moving := false
var _shift := 0.0
var _bank := 0.0
var _pose_progress := 0.0
var _turn_elapsed := -1.0
var _blend := 0.0
var _duration := 0.1
var _fast := false
var _cursor := 0.0
var _air_speed := 0.0
var _times: Dictionary[StringName, float] = {}
var _walk_marks := PackedFloat32Array()
var _run_marks := PackedFloat32Array()
var _marks_by_action: Dictionary[StringName, PackedFloat32Array] = {}


func _ready() -> void:
    _walk_marks = _marks($Walk.sprite_frames, &"walk", 0, 2.0)
    _run_marks = _marks($Run.sprite_frames, &"run", 2, 2.0)
    for sprite: AnimatedSprite2D in [$Idle, $Pose, $Turn, $Air, $Landing, $Pace, $Sky]:
        var bank := sprite.sprite_frames
        for action in bank.get_animation_names():
            _marks_by_action[action] = _marks(bank, action, 0, 1.0)


# SpriteFrames의 상대 길이를 보행 두 걸음 또는 회전 한 번의 진행률로 바꾼다.
func _marks(bank: SpriteFrames, anim: StringName, first: int, span: float) -> PackedFloat32Array:
    var marks := PackedFloat32Array()
    var count := bank.get_frame_count(anim)
    var distance := 0.0
    for i in count:
        distance += bank.get_frame_duration(anim, (first + i) % count)
        marks.append(distance)
    _times[anim] = distance / maxf(0.01, bank.get_animation_speed(anim))
    for i in count:
        marks[i] = span * marks[i] / distance
    return marks


func _frame_at(marks: PackedFloat32Array, progress: float) -> int:
    var index := 0
    while index + 1 < marks.size() and progress + PHASE_EPSILON >= marks[index]:
        index += 1
    return index


func reset_motion() -> void:
    _idle_at = 0.0
    _turn_elapsed = -1.0
    if _actor.clip != $Idle:
        _actor._play($Idle, &"idle")
    _phase = 0.0
    _moving = false
    _direction = _actor.facing
    _blend = 0.0
    _fast = false
    _cursor = 0.0
    _air_speed = 0.0
    _pose_progress = 0.0
    _previous = &"idle"
    _dust.emitting = false
    for pose: AnimatedSprite2D in get_children():
        pose.position = Vector2.ZERO
        pose.rotation = 0.0


func _sole(frame: int, running: bool) -> float:
    var soles := run_soles if running else walk_soles
    return soles[frame] if frame < soles.size() else 0.0


func _contact(x: float) -> void:
    _dust.position.x = x
    _dust.restart()
    _actor.stepped.emit()


func _sample(sprite: AnimatedSprite2D, action: StringName, progress: float) -> void:
    _actor._play(sprite, action)
    sprite.pause()
    var marks: PackedFloat32Array = _marks_by_action[action]
    sprite.frame = Film.sample(action, _frame_at(marks, progress), marks.size(), _stage)


# 에디터의 SpriteFrames 속도가 전체 시간을, 각 프레임 길이가 표시 비율을 정한다.
func _play_once(sprite: AnimatedSprite2D, action: StringName, dt: float, start := 0.0) -> bool:
    if action != _previous:
        var reversing := action in [&"shift", &"ease"] and _previous in [&"shift", &"ease"]
        _cursor = clampf(1.0 - _cursor, 0.0, 1.0) if reversing else start
    if _cursor >= 1.0 or is_equal_approx(_cursor, 1.0):
        return false
    var duration := _times[action]
    if action == &"brake" and not _fast:
        duration = walk_brake_time / (1.0 - start)
    var advance := dt / duration
    _sample(sprite, action, _cursor + advance * 0.5)
    _cursor += advance
    return true


# 가속·감속과 착지 동작 중에도 실제로 이동한 거리만큼 다음 보폭을 진행한다.
func _stride(dt: float, dx: float, running: bool, heading: float, landed: bool) -> void:
    var step := run_step if running else walk_step
    var previous_foot := floori(_phase)
    var changed := not _moving and _previous != &"land"
    if changed:
        # 정지·회전 후에는 어느 쪽이든 같은 접지 원화부터 시작한다.
        _phase = 0.0
    else:
        _phase += absf(dx) / step
        if absf(_phase - roundf(_phase)) < PHASE_EPSILON:
            _phase = roundf(_phase)
        _phase = fposmod(_phase, 2.0)
    var marks := _run_marks if running else _walk_marks
    # 강화 속도가 한 컷의 이동량을 넘겨도 접지 순간은 발소리와 같은 틱에 보여 준다.
    # 다음 틱은 누적한 실제 거리를 그대로 사용한다.
    var planted := changed or previous_foot != floori(_phase)
    var sample_phase := floorf(_phase) if planted else _phase
    var frame := (_frame_at(marks, sample_phase) + (2 if running else 0)) % marks.size()
    var shifting := _moving and _fast != running
    _fast = running
    var changing := false
    if landed or _previous == &"roll":
        changing = _play_once($Landing, &"roll", dt)
    elif shifting or _previous in [&"shift", &"ease"]:
        changing = _play_once($Pace, &"shift" if running else &"ease", dt)
    if not changing:
        var gait: AnimatedSprite2D = $Run if running else $Walk
        _actor._play(gait, &"run" if running else &"walk")
        gait.pause()
        gait.frame = Film.sample(gait.animation, frame, marks.size(), _stage)
    if planted:
        var sole := _sole(frame, running)
        if landed:
            sole = landing_soles.y
        elif _actor.clip == $Pace:
            var soles := shift_soles if running else ease_soles
            if $Pace.frame < soles.size():
                sole = soles[$Pace.frame]
        _contact(heading * sole)


func _wind_cycle(action: StringName, dt: float) -> void:
    if _previous != action:
        _wind_time = 0.0
    _sample($Sky, action, _wind_time/_times[action])
    _wind_time = fposmod(_wind_time + dt, _times[action])


func _air(dt: float, speed: float) -> void:
    var flight = _actor.traversal
    if flight.plunging:
        if not _play_once($Sky, &"plunge", dt):
            _sample($Sky, &"plunge",1.0)
        return
    if flight.riding or flight.vector.y < 0.0:
        _wind_cycle(&"rise",dt)
        return
    if flight.floating:
        _wind_cycle(&"sail",dt)
        return
    if flight.step_left>0.0 or flight.wing_left>0.0:
        if _play_once($Sky,&"airstep",dt):
            return
    if speed < -apex_speed and _previous in [&"rise",&"airstep"]:
        _sample($Pose,&"up",1.0)
        return
    # 발판에서 그냥 떨어질 때는 이륙과 정점을 건너뛴다.
    if speed < -apex_speed:
        if _previous != &"up" and _play_once($Air, &"launch", dt):
            return
        var start_speed: float = -_actor.jump_speed + _actor.gravity * _times[&"launch"]
        var rising := inverse_lerp(minf(start_speed, -apex_speed - 1.0), -apex_speed, speed)
        _sample($Pose, &"up", rising)
    elif speed <= apex_speed and _previous in [&"launch", &"up", &"apex"]:
        _sample($Air, &"apex", inverse_lerp(-apex_speed, apex_speed, speed))
    else:
        _sample($Pose, &"down", inverse_lerp(apex_speed, maxf(apex_speed + 1.0, _actor.jump_speed), speed))


# 손을 내리고 일어날 때도 같은 원화를 거꾸로 재생한다. 새 이동 입력이 항상 우선한다.
func _inspect(action: StringName, dt: float, returning := false) -> void:
    if _previous != action:
        _pose_progress = 0.0
    var step: float = dt / _times[action]
    _pose_progress = move_toward(_pose_progress, 0.0 if returning else 1.0, step)
    _sample($Pose, action, _pose_progress)


func _rest(dt: float, landed: bool, heading: float) -> void:
    if landed or _previous in [&"land", &"roll"]:
        if _play_once($Landing, &"land", dt):
            if landed:
                _phase = 0.0
                _contact(heading * landing_soles.x)
            return
    elif _moving or _previous == &"brake":
        if _play_once($Pace, &"brake", dt, 0.0 if _fast else 0.25):
            return
    _actor._play($Idle, &"idle")


# 판정은 즉시 새 방향을 향한다. Turn 원화는 오른쪽에서 왼쪽으로 돈다.
# Art는 이미 반전됐으므로 Turn의 flip_h를 켜 두 방향에서 같은 원화를 쓴다.
func _turn(dt: float, heading: float) -> bool:
    if heading != _direction:
        _direction = heading
        if _turn_elapsed < 0.0:
            var action := &"turn"
            if _moving:
                action = &"pivot" if _fast else &"walk_turn"
            _actor._play($Turn, action)
            $Turn.pause()
            _previous = action
            _moving = false
            _turn_elapsed = 0.0
            _blend = 0.0
        elif _turn_elapsed < turn_time * 0.5:
            # 시선이 넘어가기 전 원래 방향으로 다시 누르면 바로 복귀한다.
            _turn_elapsed = -1.0
        else:
            _turn_elapsed = turn_time - _turn_elapsed
    if _turn_elapsed < 0.0:
        return false
    if _turn_elapsed >= turn_time or is_equal_approx(_turn_elapsed, turn_time):
        _turn_elapsed = -1.0
        return false
    var progress := (_turn_elapsed + dt * 0.5) / turn_time
    var marks: PackedFloat32Array = _marks_by_action[_previous]
    $Turn.frame = Film.sample(_previous, _frame_at(marks, progress), marks.size(), _stage)
    _turn_elapsed += dt
    return true


func _transition(action: StringName, heading: float, grounded: bool) -> void:
    var turned := heading != _direction
    var was_fast := _previous in [&"run", &"pivot"]
    var entering := action == &"run"
    # 달리기 그림은 눈이 더 앞에 있다. 발목을 축으로 기울여 경계를 잇는다.
    _duration = turn_time if turned else (start_time if entering else stop_time)
    _bank = 0.0
    _shift = 0.0
    if _actor.clip in [$Pose, $Air, $Landing, $Pace, $Sky] or _previous in [&"roll", &"shift", &"ease", &"brake", &"look", &"crouch"]:
        # 그려진 체중 이동 위에 기울기와 위치 보정을 두 번 더하지 않는다.
        _blend = 0.0
        _previous = action
        _direction = heading
        return
    if turned:
        _bank = -lean
        _shift = -5.0
    elif grounded:
        if entering and not was_fast:
            _shift = -8.0
            _bank = -lean
        elif not entering and was_fast:
            _shift = 8.0
            _bank = lean
        elif action == &"idle" and _moving:
            _bank = lean
        elif action == &"walk" and not _moving:
            _bank = -lean * 0.7
    _blend = _duration
    _previous = action
    _direction = heading


func present(dt: float, dx: float, grounded: bool, vertical_speed: float, running: bool, dash: bool, frozen: bool, requested_dx := 0.0) -> void:
    if frozen:
        if _previous != &"still":
            reset_motion()
            _previous = &"still"
        _actor._play($Idle, &"idle")
        $Idle.pause()
        $Idle.frame = 0
        return
    _stage = _actor.film_stage()
    var heading := signf(transform.x.x)
    var moving := false
    var landed := grounded and _air_speed > 250.0
    _air_speed = 0.0 if grounded else vertical_speed
    var can_turn: bool = (_actor.can_move or _actor.positioning()) and not (dash or _actor.examining or _actor.crouched)
    if grounded and can_turn and not landed and _previous != &"still":
        if _turn(dt, heading):
            return
    else:
        _turn_elapsed = -1.0
    if not grounded:
        _air(dt, vertical_speed)
    elif dash:
        # 대시 중 빠른 발 구르기 대신 두 발이 뜬 질주 자세를 유지한다.
        _actor._play($Run, &"run")
        $Run.pause()
        $Run.frame = 9 if _phase < 1.0 else 0
    elif _actor.crouched and _actor.traversal.reserve > 0.0:
        _wind_cycle(&"spring",dt)
        _pose_progress = 1.0
    elif _actor.examining or _actor.crouched:
        _inspect(&"crouch" if _actor.crouched else &"look", dt)
    elif not _actor.can_move and not _actor.positioning():
        _actor._play($Idle, &"idle")
    elif absf(dx) > 0.05:
        # float32 월드 좌표를 뺄 때 생기는 좌우 오차만 없앤다. 벽에 막히면 실측 거리를 쓴다.
        var distance := requested_dx if absf(dx - requested_dx) < 0.001 else dx
        _stride(dt, distance, running, heading, landed)
        moving = true
    elif not landed and _previous == &"spring":
        _previous = &"crouch"
        _inspect(_previous,dt,true)
    elif not landed and _previous in [&"crouch", &"look"] and _pose_progress > 0.0:
        _inspect(_previous, dt, true)
    else:
        _rest(dt, landed, heading)

    var sprite: AnimatedSprite2D = _actor.clip
    var action := sprite.animation
    if action == &"idle" and _stage < 4:
        if _previous != action:
            _idle_at = 0.0
        _idle_at = fposmod(_idle_at + dt, _times[&"idle"])
        _sample($Idle, &"idle", _idle_at / _times[&"idle"])
    if action != _previous or heading != _direction:
        _transition(action, heading, grounded)
    _moving = moving
    var weight := smoothstep(0.0, _duration, _blend)
    _blend = maxf(_blend - dt, 0.0)
    var angle := _bank * weight
    var offset_y := 0.0
    if action == &"launch":
        # 첫 이륙 순간 부츠가 땅을 통과하지 않는 범위에서 몸을 편다.
        offset_y = minf(12.0, absf(vertical_speed) * _times[action] * _cursor) * maxf(0.0, 1.0 - _cursor)
    elif action == &"up":
        angle += lerpf(1.3, 0.0, smoothstep(-860.0, -apex_speed, vertical_speed))
    elif action == &"down":
        angle += 1.6 * smoothstep(apex_speed, 820.0, vertical_speed)
    elif action == &"run":
        angle -= 2.0 if not dash else 0.0
    sprite.rotation = deg_to_rad(angle)
    if moving and action in [&"walk", &"run"]:
        # 기울기에 의해 현재 딛고 있는 발끝이 지면 아래로 빠지지 않게 한다.
        offset_y = -sin(sprite.rotation) * _sole(sprite.frame, running)
    sprite.position = Vector2(_shift * weight, offset_y)
