@tool
extends Control
@export var fixed_labels := false
@export var keys := "A D":
    set(value):
        keys = value
        if is_node_ready():
            _draw_keys()
@export var caption := "이동 · 선택 변경":
    set(value):
        caption = value
        if is_node_ready():
            $Name.text = value


func _ready() -> void:
    $Name.text = caption
    _draw_keys()


func _draw_keys() -> void:
    var codes := keys.split(" ")
    $Keys/First.gamepad_legend = fixed_labels
    $Keys/Second.gamepad_legend = fixed_labels
    $Keys/First.legend = codes[0]
    $Keys/Second.visible = codes.size() > 1
    if codes.size() > 1:
        $Keys/Second.legend = codes[1]
