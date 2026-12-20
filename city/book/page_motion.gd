extends Node
## 수첩의 내용과 입력은 Book에서 즉시 바뀐다. 여기는 표시 중인 종이와 잉크만 움직인다.

@export_range(0.06, 0.5, 0.01, "suffix:s") var open_time := 0.18
@export_range(0.06, 0.35, 0.01, "suffix:s") var ink_time := 0.12
@export_range(0.08,0.32,0.01,"suffix:s") var insert_time := 0.16
@export var pull_from := Vector2(-24,46)
@export_range(0.0, 3.0, 0.1, "suffix:°") var tilt := 1.5
@export_range(0.0, 2.0, 0.1, "suffix:°") var photo_tilt := 1.2
@export_range(0.8, 4.0, 0.1, "suffix:s") var pulse_time := 1.8

@onready var turn_leaf := $"../Turn"
var notes: Control
var route: Control
var snapshot: Control
var stamp: Control
var insert: Control
var halo: Control
var illustration: Control
var marker: Control

var _enabled := false
var _unlocked := false
var _entry: Tween
var _leaf: Tween
var _slip: Tween
var _pulse: Tween
var _photo_angle := 0.0
var _insert_origin := Vector2.ZERO


func _ready() -> void:
    turn_leaf.motion_changed.connect(_reading_motion)
    get_parent().visibility_changed.connect(_visibility)


func bind_notes(page: Control) -> void:
    notes = page
    snapshot = page.get_node("Case/Snapshot")
    stamp = page.get_node("Case/Stamp")
    marker = page.get_node("Case/Line")
    illustration = page.get_node("Record/Marginalia")
    insert = page.get_node("Insert")
    _photo_angle = snapshot.rotation
    _insert_origin = insert.position


func bind_route(page: Control) -> void:
    route = page
    halo = page.get_node("Signal")


func _reading_motion() -> void:
    var active: bool = _unlocked and not turn_leaf.reduced
    if active == _enabled:
        return
    _enabled = active
    if not get_parent().visible:
        return
    if not active:
        reset()
    elif notes and notes.visible:
        turn_leaf.prime()


func _visibility() -> void:
    if not get_parent().visible:
        reset()


func reset() -> void:
    turn_leaf.release()
    for tween in [_entry, _leaf, _slip, _pulse]:
        if tween:
            tween.kill()
    if route:
        route.scale = Vector2.ONE
        route.modulate.a = 1.0
        halo.hide()
    if not notes:
        return
    for item in [notes, stamp, marker, insert, illustration]:
        item.scale = Vector2.ONE
        item.modulate.a = 1.0
    notes.rotation = 0.0
    insert.position = _insert_origin
    snapshot.rotation = _photo_angle
    insert.rotation = 0.0


func open_page(on_map: bool, active: bool, pin: Control) -> void:
    reset()
    _unlocked = active
    _enabled = active and not turn_leaf.reduced
    if not _enabled:
        return
    var page := route if on_map else notes
    page.scale = Vector2(0.86, 1.0) if on_map else Vector2.ONE * 0.94
    page.rotation = 0.0 if on_map else deg_to_rad(-tilt)
    page.modulate.a = 0.12
    _entry = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    _entry.tween_property(page, "scale", Vector2.ONE, open_time)
    _entry.tween_property(page, "rotation", 0.0, open_time)
    _entry.tween_property(page, "modulate:a", 1.0, open_time * 0.85)
    if on_map:
        # 행선지를 옮겨도 파동은 승차할 역 주위에 남는다.
        halo.position = route.get_global_transform().affine_inverse() * pin.get_global_rect().get_center()
        halo.position += Vector2(0, -7) - halo.size * 0.5
        halo.show()
        _pulse = create_tween().set_loops()
        _pulse.tween_method(_ring, 0.0, 1.0, pulse_time)
    else:
        turn_leaf.prime()
        _entry.finished.connect(turn_leaf.refresh)
        illustration.scale = Vector2.ONE * 0.91
        _entry.tween_property(illustration, "scale", Vector2.ONE, open_time).set_delay(0.035)
        _ink()


func _ring(value: float) -> void:
    halo.scale = Vector2.ONE * lerpf(0.46, 1.12, value)
    halo.modulate.a = sin(PI * value) * 0.84


func turn(direction: int, ledger := false) -> bool:
    if not _enabled or direction == 0 or not notes.visible:
        return false
    # The old and new spreads share a stationary desk and spine, even on the first keystroke.
    if _entry and _entry.is_running():
        # An unfinished entrance is shifted and translucent. Never print that pose.
        turn_leaf.prime()
    for tween in [_entry,_leaf]:
        if tween:
            tween.kill()
    notes.rotation = 0.0
    notes.scale = Vector2.ONE
    notes.modulate.a = 1.0
    marker.scale.x = 1.0
    stamp.scale = Vector2.ONE
    stamp.modulate.a = 1.0
    illustration.scale = Vector2.ONE
    snapshot.rotation = _photo_angle
    turn_leaf.begin(direction,ledger)
    return true


func _ink() -> void:
    marker.scale.x = 0.05
    snapshot.rotation = _photo_angle + deg_to_rad(photo_tilt)
    stamp.scale = Vector2.ONE * 1.24
    stamp.modulate.a = 0.0
    _leaf = create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    _leaf.tween_property(snapshot, "rotation", _photo_angle, open_time)
    _leaf.tween_property(marker, "scale:x", 1.0, open_time).set_delay(ink_time * 0.3)
    _leaf.tween_property(stamp, "modulate:a", 1.0, ink_time * 0.45).set_delay(ink_time * 0.6)
    _leaf.tween_property(stamp, "scale", Vector2.ONE, ink_time).set_delay(ink_time * 0.6)


func details(active: bool) -> void:
    turn_leaf.cancel()
    insert.position = _insert_origin
    if _slip:
        _slip.kill()
    insert.scale = Vector2.ONE
    insert.rotation = 0.0
    insert.modulate.a = 1.0
    if not active or not _enabled:
        return
    insert.position = _insert_origin + pull_from
    insert.rotation = deg_to_rad(tilt)
    insert.scale = Vector2.ONE * 0.92
    insert.modulate.a = 0.16
    _slip = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    _slip.tween_property(insert, "position", _insert_origin, insert_time)
    _slip.tween_property(insert, "rotation", 0.0, insert_time)
    _slip.tween_property(insert, "scale", Vector2.ONE, insert_time)
    _slip.tween_property(insert, "modulate:a", 1.0, ink_time)
