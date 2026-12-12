extends Node2D
## 그림의 발이 지나는 거리는 Walk/Run의 SpriteFrames 프레임 길이로 조정한다.
## Art의 원점과 좌우 반전은 이동 및 저해상도 연출이 관리하고 자세만 이곳에서 바꾼다.

@export_group("발 디딤")
@export_range(24, 140, 0.5, "suffix:px") var walk_step := 64.0
@export_range(40, 180, 0.5, "suffix:px") var run_step := 96.0
@export var walk_soles := PackedFloat32Array([27, 2, -17, 30, 1, -18])
@export var run_soles := PackedFloat32Array([0, 6, -23, 0, -12, -36])
@export_group("자세 전환")
@export_range(0.03, 0.2, 0.005, "suffix:s") var start_time := 0.07
@export_range(0.03, 0.2, 0.005, "suffix:s") var stop_time := 0.09
@export_range(0.03, 0.2, 0.005, "suffix:s") var turn_time := 0.06
@export_range(0.01, 0.2, 0.005, "suffix:s") var apex_time := 0.105
@export_range(0.0, 4.0, 0.1, "suffix:°") var lean := 2.5
@export_range(0.5, 6, 0.1, "suffix:s") var breath_time := 2.8

@onready var _actor = get_parent()
@onready var _dust: CPUParticles2D = $"../Dust"

# 접지한 발을 기준으로 한 주기. 첫 번째 부츠는 0, 반대쪽은 1에서 닿는다.
var _phase := 0.0
var _previous: StringName = &"idle"
var _direction := 1.0
var _moving := false
var _has_stepped := false
var _shift := 0.0
var _bank := 0.0
var _breath := 0.0
var _blend := 0.0
var _duration := 0.1
var _apex := 0.0
var _walk_marks := PackedFloat32Array()
var _run_marks := PackedFloat32Array()


func _ready() -> void:
    _walk_marks = _contacts($Walk, 0)
    _run_marks = _contacts($Run, 1)


func _contacts(sprite: AnimatedSprite2D, first: int) -> PackedFloat32Array:
    var marks := PackedFloat32Array()
    var bank := sprite.sprite_frames
    var anim := sprite.animation
    var count := bank.get_frame_count(anim)
    var distance := 0.0
    for i in count:
        distance += bank.get_frame_duration(anim, (first + i) % count)
        marks.append(distance)
    for i in count:
        marks[i] = 2.0 * marks[i] / distance
    return marks


func reset_motion() -> void:
    _phase = 0.0
    _moving = false
    _direction = _actor.facing
    _has_stepped = false
    _blend = 0.0
    _apex = 0.0
    _breath = 0.0
    _previous = &"idle"
    _dust.emitting = false
    for pose: AnimatedSprite2D in get_children():
        pose.position = Vector2.ZERO
        pose.rotation = 0.0


func _sole(frame: int, running: bool) -> float:
    var soles := run_soles if running else walk_soles
    return soles[frame] if frame < soles.size() else 0.0


func _stride(dx: float, running: bool, heading: float) -> void:
    var sprite: AnimatedSprite2D = $Run if running else $Walk
    var marks := _run_marks if running else _walk_marks
    var start := int(running)
    var step := run_step if running else walk_step
    var previous_foot := floori(_phase)
    var changed := not _moving or heading != _direction
    if changed:
        # 정지와 회전 뒤에는 지나던 발을 먼저 내민다.
        _phase = float(1 - previous_foot) if _has_stepped else 0.0
    _phase = fposmod(_phase + absf(dx) / step, 2.0)
    var index := 0
    while index + 1 < marks.size() and _phase >= marks[index]:
        index += 1
    _actor._play(sprite, &"run" if running else &"walk")
    sprite.pause()
    sprite.frame = (index + start) % marks.size()
    _has_stepped = true
    var foot := floori(_phase)
    if changed or previous_foot != foot:
        var sole := _sole(sprite.frame, running)
        _dust.position.x = heading * sole
        _dust.restart()
        _actor.stepped.emit()


func _transition(action: StringName, heading: float, grounded: bool) -> void:
    var turned := heading != _direction
    var was_low := _previous in [&"crouch", &"look"]
    var was_fast := _previous == &"run"
    var entering := action in [&"crouch", &"look", &"run"]
    # 달리기·앉기 그림은 눈이 약 22px 더 앞에 있다. 발목을 축으로 기울여 경계를 잇는다.
    _duration = turn_time if turned else (start_time if entering else stop_time)
    _bank = 0.0
    _shift = 0.0
    if turned:
        _bank = -lean
        _shift = -5.0
    elif grounded:
        if entering and not was_low and not was_fast:
            _shift = -8.0
            _bank = -lean
        elif not entering and (was_low or was_fast):
            _shift = 8.0
            _bank = lean
        elif action == &"idle" and _moving:
            _bank = lean
        elif action == &"walk" and not _moving:
            _bank = -lean * 0.7
    _blend = _duration
    _previous = action
    _direction = heading


func present(dt: float, dx: float, grounded: bool, vertical_speed: float, running: bool, dash: bool, frozen: bool) -> void:
    if frozen:
        if _previous != &"still":
            reset_motion()
            _previous = &"still"
        _actor._play($Idle, &"idle")
        $Idle.pause()
        $Idle.frame = 0
        return
    var heading := signf(transform.x.x)
    var moving := false
    if not grounded:
        var up := vertical_speed < 0 or (_previous == &"up" and vertical_speed <= 90.0)
        _actor._play($Pose, &"up" if up else &"down")
    elif dash:
        # 대시 중 빠른 발 구르기 대신 두 발이 뜬 질주 자세를 유지한다.
        _actor._play($Run, &"run")
        $Run.pause()
        $Run.frame = 3 if _phase < 1.0 else 0
    elif _actor.examining or _actor.crouched:
        _actor._play($Pose, &"crouch" if _actor.crouched else &"look")
    elif absf(dx) > 0.05:
        _stride(dx, running, heading)
        moving = true
    else:
        _actor._play($Idle, &"idle")

    var sprite: AnimatedSprite2D = _actor.clip
    var action := sprite.animation
    if action != _previous or heading != _direction:
        if action == &"down" and _previous == &"up":
            _apex = apex_time
        _transition(action, heading, grounded)
    _moving = moving
    var weight := smoothstep(0.0, _duration, _blend)
    _blend = maxf(_blend - dt, 0.0)
    var angle := _bank * weight
    var offset_y := 0.0
    if action == &"idle":
        _breath = fposmod(_breath + dt, breath_time)
        angle += sin(TAU * _breath / breath_time) * 0.42
    elif action == &"up":
        # 두 장의 점프 그림 사이에서 어깨의 높이 차를 정점 앞뒤로 분산한다.
        offset_y = 8.0 * smoothstep(-190.0, 90.0, vertical_speed) + 7.0 * weight
        angle += lerpf(2.2, -1.0, smoothstep(-720.0, 90.0, vertical_speed))
    elif action == &"down":
        offset_y = -14.0 * smoothstep(0.0, apex_time, _apex)
        angle += lerpf(-1.0, 2.1, smoothstep(90.0, 820.0, vertical_speed))
    elif action == &"run":
        angle -= 2.0 if not dash else 0.0
    _apex = maxf(_apex - dt, 0.0) if not grounded else 0.0
    sprite.rotation = deg_to_rad(angle)
    if moving:
        # 기울기에 의해 현재 딛고 있는 발끝이 지면 아래로 빠지지 않게 한다.
        offset_y = -sin(sprite.rotation) * _sole(sprite.frame, running)
    sprite.position = Vector2(_shift * weight, offset_y)
