extends Node
## 수첩의 내용과 입력은 Book에서 즉시 바뀐다. 여기는 표시 중인 종이와 잉크만 움직인다.

@export_range(0.06, 0.5, 0.01, "suffix:s") var open_time := 0.18
@export_range(0.06, 0.35, 0.01, "suffix:s") var flip_time := 0.12
@export_range(0.0, 3.0, 0.1, "suffix:°") var tilt := 1.5
@export_range(0.0, 2.0, 0.1, "suffix:°") var photo_tilt := 1.2
@export_range(0.8, 4.0, 0.1, "suffix:s") var pulse_time := 1.8

@onready var notes: Control = $"../Notes"
@onready var route: Control = $"../Route"
@onready var sheet: Control = $"../Notes/Case"
@onready var snapshot: Control = $"../Notes/Case/Snapshot"
@onready var stamp: Control = $"../Notes/Case/Stamp"
@onready var insert: Control = $"../Notes/Insert"
@onready var halo: Control = $"../Route/Signal"
@onready var illustration: Control = $"../Notes/Record/Marginalia"
@onready var marker: Control = $"../Notes/Case/Line"

var _enabled := false
var _entry: Tween
var _leaf: Tween
var _slip: Tween
var _pulse: Tween
var _photo_angle := 0.0
var _rest := Vector2.ZERO


func _ready() -> void:
    _photo_angle = snapshot.rotation
    _rest = sheet.position
    get_parent().visibility_changed.connect(_visibility)


func _visibility() -> void:
    if not get_parent().visible:
        reset()


func reset() -> void:
    for tween in [_entry, _leaf, _slip, _pulse]:
        if tween:
            tween.kill()
    for item in [notes, route, sheet, stamp, marker, insert, illustration]:
        item.scale = Vector2.ONE
        item.modulate.a = 1.0
    notes.rotation = 0.0
    sheet.position = _rest
    snapshot.rotation = _photo_angle
    insert.rotation = 0.0
    halo.hide()


func open_page(on_map: bool, active: bool, pin: Control) -> void:
    reset()
    _enabled = active
    if not active:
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
        illustration.scale = Vector2.ONE * 0.91
        _entry.tween_property(illustration, "scale", Vector2.ONE, open_time).set_delay(0.035)
        turn(0)


func _ring(value: float) -> void:
    halo.scale = Vector2.ONE * lerpf(0.46, 1.12, value)
    halo.modulate.a = sin(PI * value) * 0.84


func turn(direction: int) -> void:
    if not _enabled:
        return
    if _leaf:
        _leaf.kill()
    sheet.position = _rest + Vector2(direction * 22.0, 0.0)
    sheet.modulate.a = 0.46 if direction else 1.0
    marker.scale.x = 0.05
    snapshot.rotation = _photo_angle + deg_to_rad(photo_tilt) * (-1 if direction < 0 else 1)
    stamp.scale = Vector2.ONE * 1.24
    stamp.modulate.a = 0.0
    _leaf = create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    _leaf.tween_property(sheet, "position", _rest, flip_time)
    _leaf.tween_property(sheet, "modulate:a", 1.0, flip_time)
    _leaf.tween_property(snapshot, "rotation", _photo_angle, open_time)
    _leaf.tween_property(marker, "scale:x", 1.0, open_time).set_delay(flip_time * 0.3)
    _leaf.tween_property(stamp, "modulate:a", 1.0, flip_time * 0.45).set_delay(flip_time * 0.6)
    _leaf.tween_property(stamp, "scale", Vector2.ONE, flip_time).set_delay(flip_time * 0.6)


func details(active: bool) -> void:
    if _slip:
        _slip.kill()
    insert.scale = Vector2.ONE
    insert.rotation = 0.0
    insert.modulate.a = 1.0
    if not active or not _enabled:
        return
    insert.rotation = deg_to_rad(tilt)
    insert.scale = Vector2.ONE * 0.92
    insert.modulate.a = 0.16
    _slip = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    _slip.tween_property(insert, "rotation", 0.0, open_time)
    _slip.tween_property(insert, "scale", Vector2.ONE, open_time)
    _slip.tween_property(insert, "modulate:a", 1.0, flip_time)
