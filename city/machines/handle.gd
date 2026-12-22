extends Control
## A short click takes one step. A longer pull follows the lever or dial
## through its detents and releases without adding a final click.
signal stepped(direction: int)
signal center_pressed

@export var rotary := false
@export_range(16, 128, 1, "suffix:px") var notch := 60.0
@export_range(6, 24, 1, "suffix:px") var drag_start := 10.0
@export_range(12, 72, 1, "suffix:px") var hub_radius := 40.0
var _held := false
var _moved := false
var _origin: Vector2
var _previous: Vector2
var _carry := 0.0


func _ready() -> void:
    visibility_changed.connect(cancel)
    get_window().focus_exited.connect(cancel)


func _notification(what: int) -> void:
    if what == NOTIFICATION_PAUSED:
        cancel()


func cancel() -> void:
    _held = false


func _has_point(point: Vector2) -> bool:
    if rotary:
        return point.distance_to(size * 0.5) <= minf(size.x, size.y) * 0.5
    return Rect2(Vector2.ZERO, size).has_point(point)


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and _held:
        if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
            cancel()
            return
        _move(event.position)
        accept_event()
    if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
        return
    accept_event()
    if event.pressed:
        _held = true
        _moved = false
        _carry = 0.0
        _origin = event.position
        _previous = _origin
    elif _held:
        _held = false
        _move(event.position)
        if _moved or not _has_point(event.position):
            return
        if not rotary or _origin.distance_to(size * 0.5) <= hub_radius:
            center_pressed.emit()
        else:
            stepped.emit(-1 if _origin.x < size.x * 0.5 else 1)


func _move(point: Vector2) -> void:
    if not _moved and point.distance_to(_origin) < drag_start:
        return
    _moved = true
    if rotary:
        var a := _previous - size * 0.5
        var b := point - size * 0.5
        if minf(a.length(), b.length()) > hub_radius and a.dot(b) >= 0:
            _carry += a.angle_to(b) / (PI * 0.5)
    else:
        _carry += clampf((point.y - _previous.y) / notch, -2.0, 2.0)
    _previous = point
    # Cross just past halfway before switching to avoid chatter at a boundary.
    while absf(_carry) >= 0.6:
        var step := int(signf(_carry))
        _carry -= step
        stepped.emit(step)
