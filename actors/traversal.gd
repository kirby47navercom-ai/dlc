extends Node2D
## 규칙을 얻은 뒤에도 수첩 열기·장면 이동·착지는 서로 다른 동작이다.
## 해금은 수사 기록에서 읽고 한 번 쓸 수 있는 공중 동작만 여기서 관리한다.
@export_group("기송관 · 무게")
@export var plunge_speed := 1530.0
@export var charge_time := 0.34
@export var charge_grace := 0.15
@export var launch_speed := 1420.0
@export_group("중앙역 · 두 번째 발판")
@export var step_speed := 970.0
@export var buffer_height := 58.0
@export_group("주물 공장 · 상승 기류")
@export var current_speed := 838.0
@export var current_exit := 675.0
@export_group("유리 온실 · 활공")
@export var drift_speed := 522.0
@export var sink_speed := 118.0
@export_range(0,110,1,"suffix:px/s") var thermal_sink := 13.0
@export_range(0,200,1,"suffix:px/s") var thermal_push := 94.0
var thermals: Node2D
var sailing := false
@export_group("인쇄소 · 전향")
@export var jet_speed := 1430.0
@export var jet_exit := 844.0
@export_group("수로 · 오토")
@export var wing_speed := 1168.0
@export var assist_time := 0.44
var assisted := false
var wing_left := 0.0
@onready var actor: CharacterBody2D = get_parent()
var proofs
var charge := 0.0
var reserve := 0.0
var stepped := false
var step_left := 0.0
var aimed := false
var plunging := false
var riding := false
var floating := false
var vector := Vector2.ZERO
var _jet_left := 0.0


func unlocked(id: String) -> bool:
    return proofs != null and proofs.proved(id)


func reset(landed := false) -> void:
    stepped = false
    step_left = 0.0
    assisted = false
    wing_left = 0.0
    aimed = false
    plunging = false
    riding = false
    floating = false
    sailing = false
    _jet_left = 0.0
    vector = Vector2.ZERO
    if not landed:
        release()
        $Burst.emitting = false
        $Coast.emitting = false


func release() -> void:
    charge = 0.0
    reserve = 0.0
    $Valve.emitting = false


func interrupt() -> void:
    # End active forces without refunding airborne steps or Otto's assistance.
    release()
    _jet_left = 0.0
    vector = Vector2.ZERO
    plunging = false
    riding = false
    floating = false
    sailing = false
    $Coast.emitting = false


func prime(delta: float, grounded: bool, enabled: bool, crouching: bool) -> void:
    wing_left = maxf(0.0,wing_left-delta)
    step_left = maxf(0.0,step_left-delta)
    if grounded:
        if plunging:
            burst(Vector2.UP)
        reset(true)
    if not enabled:
        interrupt()
        return
    reserve = maxf(0.0, reserve - delta)
    if not crouching or not unlocked("weight"):
        charge = 0.0
        $Valve.emitting = reserve > 0.0
        return
    var prior := charge
    charge = minf(charge_time,charge+delta)
    if charge >= charge_time:
        reserve = charge_grace
        if prior < charge_time:
            burst(Vector2.UP)
    $Valve.emitting = true
    $Valve.speed_scale = 0.5 + 1.9 * charge / charge_time


func ground_jump(speed: float, grounded: bool) -> float:
    if not grounded or reserve <= 0.0:
        return speed
    release()
    burst(Vector2.DOWN)
    return launch_speed


func air_step() -> bool:
    if stepped or not unlocked("rails"):
        return false
    # 착지에 맞춘 입력은 바닥 점프 버퍼에 남긴다.
    if actor.velocity.y > 0 and actor.test_move(actor.global_transform,Vector2.DOWN * buffer_height):
        return false
    stepped = true
    step_left = 0.31
    plunging = false
    _jet_left = 0.0
    vector = Vector2.ZERO
    burst(Vector2.DOWN)
    return true


func steer(horizontal: float, duration: float) -> bool:
    if aimed or actor.is_on_floor() or not unlocked("roller"):
        return false
    var vertical := Input.get_axis(&"up",&"crouch")
    if is_zero_approx(vertical):
        return false
    vector = Vector2(horizontal,vertical).normalized()
    aimed = true
    plunging = false
    _jet_left = duration
    burst(-vector)
    return true


func support() -> bool:
    if assisted or actor.is_on_floor() or not actor.can_move or not actor.mobility or not unlocked("wing"):
        return false
    assisted = true
    wing_left = assist_time
    plunging = false
    _jet_left = 0.0
    vector = Vector2.ZERO
    actor.velocity.y = -wing_speed
    burst(Vector2.DOWN)
    return true


func wing_blend() -> float:
    if wing_left <= 0.0:
        return 0.0
    var t := 1.0 - wing_left / assist_time
    return smoothstep(0.0,0.18,t) * (1.0 - smoothstep(0.44,1.0,t))


func burst(direction: Vector2) -> void:
    $Burst.direction = direction
    $Burst.restart()


func _inside_steam() -> Node2D:
    if wing_left > 0.0 or not unlocked("cool") or not Input.is_action_pressed(&"up"):
        return null
    for current in get_tree().get_nodes_in_group(&"steam_columns"):
        if current.contains(actor.global_position):
            return current
    return null


func _warm_air() -> bool:
    if not is_instance_valid(thermals) or not thermals.is_visible_in_tree() or not unlocked("cool"):
        return false
    for draft in thermals.get_children():
        if draft.carry(actor.global_position):
            return true
    return false


func apply_air(delta: float, horizontal: float, dashing: bool) -> void:
    var previous_ride := riding
    var was_gliding := floating
    var was_sailing := sailing
    sailing = false
    riding = false
    floating = false
    var steam := _inside_steam() if not dashing else null
    if _jet_left > 0.0 and dashing:
        actor.velocity = vector * jet_speed
        _jet_left -= delta
        if _jet_left <= 0.0:
            actor.velocity.y = vector.y * jet_exit
            vector = Vector2.ZERO
    elif steam:
        riding = true
        plunging = false
        var lift: Vector2 = steam.push(current_speed)
        actor.velocity.y = lift.y
        actor.velocity.x += lift.x
        if not previous_ride:
            burst(Vector2.DOWN)
    elif not actor.is_on_floor():
        if previous_ride:
            actor.velocity.y = maxf(actor.velocity.y,-current_exit)
        if not dashing and actor.motion_just_pressed(&"crouch") and unlocked("trail"):
            plunging = true
            burst(Vector2.UP)
        if plunging:
            actor.velocity.y = plunge_speed
        elif not dashing and actor.velocity.y > 0.0 and unlocked("glass") and Input.is_action_pressed(&"jump"):
            floating = true
            sailing = _warm_air()
            var speed := drift_speed + (thermal_push if sailing else 0.0)
            actor.velocity.y = minf(actor.velocity.y,thermal_sink if sailing else sink_speed)
            actor.velocity.x += horizontal * maxf(0.0,speed - absf(actor.velocity.x))
    $Coast.emitting = riding or floating or plunging or _jet_left > 0.0
    if floating:
        $Coast.direction = Vector2(-actor.facing,0.3)
        if sailing and not was_sailing:
            burst(Vector2.DOWN)
        elif not was_gliding:
            burst(Vector2(-actor.facing,0.8))
    else:
        $Coast.direction = -actor.velocity.normalized()
    actor.velocity.y = minf(1580.0,actor.velocity.y)
