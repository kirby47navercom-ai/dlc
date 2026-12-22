extends Control
## Weights and evidence stay in their own scenes. A click selects one.
## Only a deliberate drop onto the matching receiver submits an answer.
const Pointer := preload("res://interface/keys/pointer.gd")
signal picked(index: int)
signal submitted

@export_range(6, 30, 1, "suffix:px") var drag_start := 12.0
@export var drop_tint := Color(0.74, 1.25, 1.18)
var drop_position := Vector2.INF
var _held: Control
var _receiver: Control
var _highlight: CanvasItem
var _origin: Vector2
var _pieces: Array[Control] = []
var _rest: Array[Vector2] = []
var _orders: Array[int] = []
var _moving := false
var _right := false
var _tint: Color


func _ready() -> void:
    for i in 3:
        var weight := get_node("Scale/Weight%d" % i)
        var loop := get_node("Scale/Loop%d" % i)
        var socket := get_node("Lens/Socket%d" % i)
        for source in [weight, loop, socket]:
            Pointer.enable(source, true)
            source.gui_input.connect(_pickup.bind(source, i, socket == source))
    for target in [$Scale/LeftTray, $Scale/RightTray, $Lens/Projection, $Press/Roller, $Press/Sheet]:
        Pointer.bind_action(target, submitted.emit)
    visibility_changed.connect(cancel)
    get_window().focus_exited.connect(cancel)


func use_right_tray(right: bool) -> void:
    _right = right
    Pointer.enable($Scale/LeftTray, not right)
    Pointer.enable($Scale/RightTray, right)


func _notification(what: int) -> void:
    if what == NOTIFICATION_PAUSED:
        cancel()


func holding() -> bool:
    return _held != null


func cancel() -> void:
    if not _held:
        return
    for i in _pieces.size():
        _pieces[i].position = _rest[i]
        _pieces[i].z_index = _orders[i]
    _highlight.self_modulate = _tint
    _held = null
    _moving = false
    _pieces.clear()
    _rest.clear()
    _orders.clear()


func _pickup(event: InputEvent, source: Control, index: int, lens: bool) -> void:
    if not $Instructions.visible or not event is InputEventMouse:
        return
    var at: Vector2 = source.get_global_transform_with_canvas() * event.position
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        source.accept_event()
        if event.pressed:
            cancel()
            picked.emit(index)
            _held = source
            _origin = at
            if lens:
                _receiver = $Lens/Projection
                _highlight = $Lens/Light
                _pieces.append(source.get_node("Item"))
            else:
                _receiver = $Scale/RightTray if _right else $Scale/LeftTray
                _highlight = $Scale/Pan1 if _right else $Scale/Pan0
                _pieces.append(get_node("Scale/Weight%d" % index))
                _pieces.append(get_node("Scale/Loop%d" % index))
            _tint = _highlight.self_modulate
            for part in _pieces:
                _rest.append(part.position)
                _orders.append(part.z_index)
        elif source == _held:
            var drop := _moving and Pointer.contains(_receiver, at)
            cancel()
            if drop:
                # Only the animation triggered by this drop starts at the cursor.
                drop_position = at
                submitted.emit()
                drop_position = Vector2.INF
    elif source == _held and event is InputEventMouseMotion:
        if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
            cancel()
            return
        if not _moving and at.distance_to(_origin) < drag_start:
            return
        _moving = true
        _highlight.self_modulate = drop_tint if Pointer.contains(_receiver, at) else _tint
        var parent: Control = _pieces[0].get_parent()
        var center := parent.get_global_transform_with_canvas().affine_inverse() * at
        var delta := center - (_rest[0] + _pieces[0].size * 0.5)
        for i in _pieces.size():
            _pieces[i].z_index = _orders[i] + 3
            _pieces[i].position = _rest[i] + delta
        source.accept_event()
