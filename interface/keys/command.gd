@tool
extends HBoxContainer
## 한 동작당 한 쌍까지 키캡을 넣는다. 그림과 눌림은 Keycap 씬에서 고친다.
signal activated(code: int)
@export var keys := "E":
    set(value):
        if keys == value: return
        keys = value
        if is_node_ready(): _update_caps()
@export var caption := "확인":
    set(value):
        if caption == value: return
        caption = value
        if is_node_ready(): _update_caption()
@export var arrows := true:
    set(value):
        if arrows == value: return
        arrows = value
        if is_node_ready(): _update_caps()
## Keep a non-interactive key from shifting later links in the same row.
@export var reserve_device_width := false:
    set(value):
        if reserve_device_width == value: return
        reserve_device_width = value
        if is_node_ready(): _update_caps()
@export var clickable := false:
    set(value):
        if clickable == value: return
        clickable = value
        if is_node_ready(): _update_caps()
@export var light := false:
    set(value):
        if light == value: return
        light = value
        if is_node_ready(): _update_ink()
@export_range(16,32) var point_size := 21:
    set(value):
        if point_size == value: return
        point_size = value
        if is_node_ready(): $Caption.add_theme_font_size_override("font_size",point_size)


func _ready() -> void:
    for cap in $Caps.get_children():
        cap.gui_input.connect(_click.bind(cap))
    $Caption.gui_input.connect(_caption_input)
    _update_caps()
    _update_caption()
    $Caption.add_theme_font_size_override("font_size",point_size)
    _update_ink()


func _update_caps() -> void:
    var labels := keys.replace(" ","").split("/",false,1)
    $Caps.visible = not labels.is_empty()
    var active := clickable and not labels.is_empty()
    mouse_filter = Control.MOUSE_FILTER_STOP if active else Control.MOUSE_FILTER_IGNORE
    mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if active else Control.CURSOR_ARROW
    $Caption.mouse_filter = Control.MOUSE_FILTER_STOP if active else Control.MOUSE_FILTER_IGNORE
    $Caption.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if active else Control.CURSOR_ARROW
    for i in 2:
        var cap := $Caps.get_child(i) as Control
        # Switching from a pad to the pointer must not move the neighbour
        # under the cursor before the click reaches this key.
        cap.reserve_device_width = reserve_device_width or clickable
        cap.visible = i < labels.size()
        if cap.visible:
            cap.arrows = arrows
            cap.legend = labels[i]
            cap.mouse_filter = Control.MOUSE_FILTER_STOP if clickable else Control.MOUSE_FILTER_IGNORE
            cap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if clickable else Control.CURSOR_ARROW


func _update_caption() -> void:
    $Caption.text = caption
    $Caption.visible = not caption.is_empty()


func _update_ink() -> void:
    $Caption.add_theme_color_override("font_color",Color("fff1ce") if light else Color("432b1b"))
    $Caption.add_theme_constant_override("outline_size",4 if light else 0)
    $Caption.add_theme_color_override("font_outline_color",Color("1c1816"))


func assign(binding: String, verb: String) -> void:
    if keys != binding: keys = binding
    if caption != verb: caption = verb


func _caption_input(event: InputEvent) -> void:
    # The printed verb is part of the button. Paired arrows retain their
    # individual targets and use the forward action on the caption.
    _click(event, $Caps/Second if $Caps/Second.visible else $Caps/First)


func _gui_input(event: InputEvent) -> void:
    if clickable and $Caps.visible:
        _caption_input(event)


func _click(event: InputEvent, cap: Control) -> void:
    if not clickable or not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
        return
    cap.press()
    accept_event()
    activated.emit(cap.keycode())
