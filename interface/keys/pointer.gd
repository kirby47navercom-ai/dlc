extends RefCounted
## Make existing artwork inside a Control respond to the same command as
## its keyboard shortcut. Standard Button nodes keep their native behavior.

static func bind_action(target: Control, action: Callable) -> void:
    enable(target, true)
    target.gui_input.connect(_press.bind(target, action))


static func enable(target: Control, enabled: bool) -> void:
    target.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
    target.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW


static func contains(target: Control, point: Vector2) -> bool:
    return target.is_visible_in_tree() and Rect2(Vector2.ZERO, target.size).has_point(
            target.get_global_transform_with_canvas().affine_inverse() * point)


static func _press(event: InputEvent, target: Control, action: Callable) -> void:
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        target.accept_event()
        if target.has_method("press"):
            target.press()
        action.call()


## A native slider can still be holding a press after the pointer left the
## window. Stop free motion before it changes the thumb or plays a sample.
static func guard_slider(event: InputEvent, slider: HSlider, interrupted: Callable) -> void:
    if event is InputEventMouseMotion and not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
        slider.accept_event()
        interrupted.call()


static func wheel(event: InputEvent) -> int:
    if event is InputEventMouseButton and event.pressed:
        if event.button_index == MOUSE_BUTTON_WHEEL_UP:
            return -1
        if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            return 1
    return 0
