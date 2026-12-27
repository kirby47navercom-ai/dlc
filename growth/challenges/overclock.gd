extends Control
## 발판은 다른 필드와 같은 World2D를 공유하지 않도록 이 장면의 좌표로 착지 판정한다.
signal completed(success: bool, errors: int)
## The goal is met. Leaving through any door keeps the reward.
signal accepted(errors: int)
signal sound(id: StringName)

const PanelMotion := preload("res://city/machines/panel_motion.gd")
const Bindings := preload("res://interface/keys/bindings.gd")
const Pointer := preload("res://interface/keys/pointer.gd")
const MINT := Color(0.51, 0.988, 0.816)
const BRASS := Color(1, 0.839, 0.518)
const CORAL := Color(1, 0.65, 0.54)

@export_group("편집기")
@export var dot_sky: Material
@export_range(10.0, 180.0, 1.0) var duration := 60.0
@export var deliveries := PackedInt32Array([2, 3, 4, 5, 6])
@export var flight_seconds := PackedFloat32Array([2.40, 2.18, 1.96, 1.74, 1.52])
@export var recovery_seconds := PackedFloat32Array([1.80, 1.59, 1.38, 1.17, 0.96])
@export var gold_seconds := PackedFloat32Array([0.85, 0.78, 0.71, 0.64, 0.57])
@export_group("발판 이동")
@export var speed := 526.0
@export var gravity := 2240.0
@export var impulse := 920.0
@export var edge_grace := 0.085
@export var jump_buffer := 0.12

@export_group("반사 효과")
@export_range(0.1, 0.6, 0.01) var pulse_duration := 0.32

@export_group("오버클럭 등장과 회중시계")
@export_range(0.0, 0.4, 0.01, "suffix:s") var entry_time := 0.18
@export_range(0.0, 48.0, 1.0, "suffix:px") var entry_lift := 24.0
@export_range(0.0, 0.25, 0.01, "suffix:s") var hud_time := 0.14
@export_range(0.0, 24.0, 1.0, "suffix:px") var hud_drop := 12.0
@export_range(0.0, 1.5, 0.1, "suffix:°") var clock_swing := 0.8
@export_range(0.8, 4.0, 0.1, "suffix:s") var clock_period := 1.8

@onready var _card_angle: float = $Modal/Card/Clock.rotation
@onready var _watch_angle: float = $Status/Watch.rotation
@onready var _pads := $Pads.get_children()
@onready var _actor := $Player
@onready var _bolt := $Bolt
@onready var _bonus: String = $Modal/Book/Bonus.text

var motion_enabled := true
var _intro := PanelMotion.new()
var _age := 0.0
var _running := false
var _rank := 0
var _needed := 0
var _time := 0.0
var _score := 0
var _errors := 0
var _goal := 0
var _charged := false
var _pixel := false
var _held := {}
var _floor := 0
var _safe_pad := 0
var _grace := 0.0
var _jump := 0.0
var _window := 0.0
var _recovery := 0.0
var _travel := 0.0
var _launch_x := 0.0
var _returning := false
var _ricochet := Vector2.ZERO
var _notice := 0.0
var _last_tenth := -1
var _pulse_age := 0.0


func _ready() -> void:
    _actor.set_physics_process(false)
    add_to_group(&"binding_caps")
    refresh_key()
    Pointer.bind_action($Response/Button, _click.bind(KEY_X))
    Pointer.bind_action($Bolt/Seal, _click.bind(KEY_X))
    Pointer.bind_action($Target, _finish_course)
    _response(false)
    for control in [$Modal/Start, $Modal/Play, $Mode, $Pads/P1/Switch, $Pads/P3/Switch]:
        Pointer.bind_action(control, _click.bind(KEY_E))
    for control in [$Modal/Cancel, $Modal/Retreat]:
        Pointer.bind_action(control, _click.bind(KEY_ESCAPE))


func refresh_key() -> void:
    $Response/Button/X.write(Bindings.pad_name(KEY_X) if Bindings.using_pad else Bindings.keyboard_name(KEY_X))
    _switch_labels()


func _switch_labels() -> void:
    var key := Bindings.pad_name(KEY_E) if Bindings.using_pad else Bindings.keyboard_name(KEY_E)
    $Pads/P1/Switch/Name.write("도트" if _pixel else key)
    $Pads/P3/Switch/Name.write(key if _pixel else "선화")


func _response(active: bool) -> void:
    $Response.visible = active
    Pointer.enable($Bolt/Seal, active)


func _click(code: Key) -> void:
    handle_key(code, true)
    if code != KEY_ESCAPE:
        handle_key(code, false)


func begin(stage: int, synergy: bool) -> void:
    _running = false
    _held.clear()
    _rank = clampi(stage, 1, 5) - 1
    _needed = deliveries[_rank]
    _window = gold_seconds[_rank] * (1.15 if synergy else 1.0)
    _errors = 0
    _score = 0
    _goal = _pads.size() - 1
    _charged = false
    _time = duration
    _last_tenth = -1
    _safe_pad = 0
    _jump = 0.0
    _recovery = 0.95
    _travel = 0.0
    _notice = 0.0
    _returning = false
    _bolt.hide()
    _response(false)
    $Pulse.hide()
    _place_actor()
    _actor.get_node("Art").transform = Transform2D.IDENTITY
    _actor._play(_actor.get_node("Art/Idle"), &"idle")
    _actor.art.present(0.0, 0.0, true, 0.0, false, false, _actor.film_stage() < 0)
    _set_pixel(false)
    _update_goal()
    _countdown()
    _show_controls(false)
    $Modal/Book/Tag.write("태양 편집실     /     오버클럭     /     %d단계" % (_rank + 1))
    $Modal/Book/Heading.write("%d초 안에 렌즈 %d회 충전" % [duration, _needed])
    $Modal/Book/Bonus.write(_bonus + ("    ·    반사 시간 +15%" if synergy else ""))
    $Modal.show()
    _intro.begin(self, entry_time if motion_enabled else 0.0)
    for part in [$Modal/Backing, $Modal/Card, $Modal/Book, $Modal/Start, $Modal/Play, $Modal/Cancel, $Modal/Retreat]:
        _intro.reveal(part, Vector2.DOWN * entry_lift)


func stop_motion() -> void:
    _intro.reset()
    _age = 0.0
    $Modal/Card/Clock.rotation = _card_angle
    $Status/Watch.rotation = _watch_angle


func _show_controls(active: bool) -> void:
    $Status.visible = active
    $Mode.visible = active
    $Pads/P1/Switch.visible = active
    $Pads/P3/Switch.visible = active


func handle_key(code: Key, pressed: bool) -> void:
    if code == KEY_ESCAPE and pressed:
        _running = false
        completed.emit(_score >= _needed, _errors)
        return
    if _needed>0 and _score>=_needed:
        return
    _held[code] = pressed
    if not _running:
        if pressed and code in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
            _running = true
            $Modal.hide()
            _show_controls(true)
            _intro.begin(self, hud_time if motion_enabled else 0.0)
            _intro.reveal($Status, Vector2.UP * hud_drop)
            _intro.reveal($Mode, Vector2.UP * hud_drop)
            sound.emit(&"reveal")
        return
    if not pressed:
        return
    match code:
        KEY_SPACE:
            _jump = jump_buffer
        KEY_T, KEY_E:
            _set_pixel(not _pixel)
            sound.emit(&"select")
        KEY_X:
            if _travel > 0.0 and _travel <= _window:
                _reflect()
            elif _travel > _window:
                _flash("반사 대기   ·   금빛일 때 X", CORAL, 0.42)


func _set_pixel(enabled: bool) -> void:
    _pixel = enabled
    $Sky.material = dot_sky if enabled else null
    $Mode/Dot.visible = enabled
    $Mode/Line.visible = not enabled
    $Mode/Phase.text = "도트" if enabled else "선화"
    $Mode/Phase.add_theme_color_override("font_color", MINT if enabled else BRASS)
    for i in _pads.size():
        var pad: Node2D = _pads[i]
        var active := _exists(i)
        pad.get_node("Plank").modulate.a = 1.0 if active else 0.23
        pad.get_node("Edge").modulate.a = 1.0 if active else 0.24
        if pad.has_node("Switch"):
            pad.get_node("Switch").modulate.a = 1.0 if active else 0.81
    _switch_labels()
    if _floor >= 0 and not _exists(_floor):
        _floor = -1


func _exists(index: int) -> bool:
    var surface: String = _pads[index].get_meta("surface", "both")
    return surface == "both" or surface == ("dot" if _pixel else "line")


func _over_pad(index: int) -> bool:
    var pad: Node2D = _pads[index]
    var rail: Line2D = pad.get_node("Edge")
    var x: float = _actor.position.x - pad.position.x
    return x >= rail.points[0].x and x <= rail.points[1].x


func _place_actor() -> void:
    _floor = _safe_pad
    _grace = edge_grace
    _actor.position = _pads[_floor].position
    _actor.velocity = Vector2.ZERO
    _actor.get_node("Art").reset_motion()
    _actor.get_node("Shadow").show()


func _move(delta: float) -> void:
    var left: bool = _held.get(KEY_A, false) or _held.get(KEY_LEFT, false)
    var right: bool = _held.get(KEY_D, false) or _held.get(KEY_RIGHT, false)
    var direction := int(right) - int(left)
    var start_x: float = _actor.position.x
    var start_y: float = _actor.position.y
    var requested_dx := direction * speed * delta
    _actor.position.x = clampf(_actor.position.x + requested_dx, 55, size.x - 55)
    if direction:
        _actor.get_node("Art").transform = Transform2D(Vector2(direction, 0), Vector2.DOWN, Vector2.ZERO)
    if _floor >= 0:
        _grace = edge_grace
        if not _over_pad(_floor):
            _floor = -1
    else:
        _grace -= delta
    if _jump > 0 and _grace > 0:
        _actor.velocity.y = -impulse
        _jump = 0
        _grace = 0
        _floor = -1
    _jump -= delta
    if _floor == -1:
        _actor.velocity.y += gravity * delta
        _actor.position.y += _actor.velocity.y * delta
        if _actor.velocity.y > 0:
            for i in _pads.size():
                var y: float = _pads[i].position.y
                if start_y <= y and _actor.position.y >= y and _exists(i) and _over_pad(i):
                    _floor = i
                    _actor.position.y = y
                    _actor.velocity.y = 0.0
                    if _pads[i].get_meta("surface") == "both":
                        _safe_pad = i
                    break
        if _actor.position.y > size.y + 100:
            _miss("추락   ·   E로 발판 전환")
            _place_actor()
            start_x = _actor.position.x
    _actor.get_node("Shadow").visible = _floor >= 0
    _actor.get_node("Art").present(delta, _actor.position.x - start_x, _floor >= 0,
        _actor.velocity.y, true, false, false, requested_dx)


func _fly(delta: float) -> void:
    if _returning:
        _bolt.position += _ricochet * delta
        _bolt.rotation += 9.0 * delta
        if _bolt.position.y < -90:
            _bolt.hide()
            _returning = false
    if _recovery > 0:
        _recovery -= delta
        return
    if _travel <= 0:
        _travel = flight_seconds[_rank]
        _launch_x = -65.0 if _actor.position.x >= size.x * 0.5 else size.x + 65.0
        _bolt.rotation = 0.0
        _bolt.get_node("Flash").hide()
        _bolt.show()
    _travel = maxf(0.0, _travel - delta)
    var approach := 1.0 - _travel / flight_seconds[_rank]
    var origin := Vector2(_launch_x, 254.0)
    var contact: Vector2 = _actor.position - Vector2(0, 102)
    _bolt.position = origin.lerp(contact, approach)
    _bolt.rotation = 0.16 * sin(approach * TAU)
    if _travel <= _window:
        if not $Response.visible:
            sound.emit(&"reveal")
            _response(true)
            _bolt.get_node("Flash").show()
        $Response.position = Vector2(_bolt.position.x, maxf(_bolt.position.y - 95.0, 163.0))
        $Response/Remaining.value = _travel / _window
    if _travel <= 0:
        _bolt.hide()
        _response(false)
        _recovery = recovery_seconds[_rank]
        _miss("피격   ·   금빛일 때 X로 반사")


func _pulse(origin: Vector2, color: Color) -> void:
    _pulse_age = 0.0
    $Pulse.position = origin
    $Pulse.modulate = color
    $Pulse.scale = Vector2.ONE * 0.45
    $Pulse.show()


func _reflect() -> void:
    _pulse(_bolt.position, Color.WHITE)
    _charged = true
    _travel = 0
    _recovery = recovery_seconds[_rank]
    _returning = true
    _ricochet = Vector2(signf(_launch_x - _bolt.position.x) * 1120, -1350)
    _response(false)
    sound.emit(&"success")
    _notice = 0.0
    _update_goal()


func _miss(reason: String) -> void:
    if _actor.position.y < size.y:
        _pulse(_actor.position - Vector2(0, 92), Color("ea7250"))
    _errors += 1
    sound.emit(&"error")
    _flash(reason, CORAL, 1.15)
    $Status/Faults.text = "실수  %d" % _errors


func _flash(line: String, color: Color, seconds: float) -> void:
    _notice = seconds
    $Target.show()
    $Target/Goal.write(line)
    $Target/Goal.add_theme_color_override("font_color", color)


func _finish_course() -> void:
    if _running and _score >= _needed:
        handle_key(KEY_ESCAPE,true)


func _update_goal() -> void:
    Pointer.enable($Target,_score>=_needed)
    for index in [0, _pads.size() - 1]:
        var active: bool = index == _goal and _score < _needed
        var pad: Node2D = _pads[index]
        pad.get_node("Lens").modulate = Color.WHITE if active else Color(0.61, 0.69, 0.68)
        pad.get_node("Light").visible = active and _charged
        pad.get_node("Mark").visible = active
    $Status/Score.write("렌즈  %d / %d" % [_score, _needed])
    $Status/Faults.text = "실수  %d" % _errors
    var target := "왼쪽" if _goal == 0 else "오른쪽"
    if _score >= _needed:
        _held.clear()
        _returning = false
        _travel = 0.0
        _bolt.hide()
        _response(false)
        $Mode.hide()
        for i in [1,3]:
            _pads[i].get_node("Switch").hide()
        _flash("충전 완료   ·   Esc   도전 마치기", MINT, 0.0)
    elif _charged:
        _flash("%s 렌즈로 빛 운반" % target, BRASS, 0.0)
    else:
        $Target.hide()


func _countdown() -> void:
    var tenth := ceili(_time * 10 - 0.00001)
    if _last_tenth == tenth:
        return
    _last_tenth = tenth
    $Status/Deadline.scale.x = clampf(_time / duration, 0.0, 1.0)
    $Status/Time.text = "%.1f초" % (tenth / 10.0)
    $Status/Time.add_theme_color_override("font_color", CORAL if _time <= 10.0 else Color.WHITE)


func tick(delta: float) -> void:
    if motion_enabled:
        _age += delta
        var angle := deg_to_rad(clock_swing) * sin(TAU * _age / clock_period)
        if _running:
            $Status/Watch.rotation = _watch_angle + angle
        else:
            $Modal/Card/Clock.rotation = _card_angle + angle
    if not _running:
        return
    if $Pulse.visible:
        _pulse_age += delta
        var progress := minf(_pulse_age / pulse_duration, 1.0)
        $Pulse.scale = Vector2.ONE * lerpf(0.45, 1.35, 1.0 - pow(1.0 - progress, 2))
        $Pulse.modulate.a = 1.0 - progress
        if progress >= 1.0:
            $Pulse.hide()
    if _score >= _needed:
        return
    _time -= delta
    if _time <= 0.00001:
        _running = false
        completed.emit(false, _errors)
        return
    _countdown()
    _move(delta)
    _fly(delta)
    if _charged and _floor == _goal and _score < _needed:
        _pulse(_pads[_goal].position - Vector2(0, 105), MINT)
        _score += 1
        _charged = false
        _goal = _pads.size() - 1 if _goal == 0 else 0
        _update_goal()
        sound.emit(&"success")
        if _score == _needed:
            accepted.emit(_errors)
        if _score < _needed:
            _flash("렌즈 충전  +1", MINT, 0.8)
    if _notice > 0:
        _notice -= delta
        if _notice <= 0:
            _update_goal()
    _pads[_goal].get_node("Mark").position.y = 8.0 * sin(_time * 4.5)
