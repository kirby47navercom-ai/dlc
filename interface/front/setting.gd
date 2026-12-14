@tool
extends Button
## The caption, key and arrow controls are separate editable parts of a row.
@export var caption := "창 크기":
    set(value):
        caption = value
        if is_node_ready():
            $Name.text = value
@export var setting := "size":
    set(value):
        setting = value
        if is_node_ready():
            _layout()


func _ready() -> void:
    $Name.text = caption
    _layout()


func _layout() -> void:
    var slider := setting in ["volume","music","effects"]
    $Less.visible = not slider
    $More.visible = not slider
    $Value.visible = not slider
    $Level.visible = slider
    $Percent.visible = slider
