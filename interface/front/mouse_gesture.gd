@tool
extends Control
## An illustrated row in the controls folio. All lettering and shapes are
## editable in the scene, including the active button and direction marks.
enum Gesture { LEFT, DRAG, WHEEL, RIGHT }
@export var gesture := Gesture.LEFT:
    set(value):
        gesture = value
        if is_node_ready(): _paint()
@export var title := "":
    set(value):
        title = value
        if is_node_ready(): $Title.text = title
@export_multiline var example := "":
    set(value):
        example = value
        if is_node_ready(): $Example.text = example
@export var ink := Color("163e45")
@export var press := Color("ad3d26")
@export_range(0.1, 0.45, 0.01, "suffix:s") var motion_seconds := 0.23
var _motion: Tween
var _home: Vector2


func _ready() -> void:
    $Title.text = title
    $Example.text = example
    _paint()
    if not Engine.is_editor_hint():
        _home = $Diagram.position
        mouse_entered.connect(_demonstrate)


func _paint() -> void:
    $Diagram/Left.self_modulate = press if gesture in [Gesture.LEFT, Gesture.DRAG] else ink
    $Diagram/Right.self_modulate = press if gesture == Gesture.RIGHT else ink
    $Diagram/Wheel.self_modulate = press if gesture == Gesture.WHEEL else ink
    $Slide.visible = gesture == Gesture.DRAG
    $Spin.visible = gesture == Gesture.WHEEL


func _demonstrate() -> void:
    var prefs := get_tree().get_first_node_in_group(&"player_preferences")
    if prefs and prefs.values.motion: return
    if _motion: _motion.kill()
    var movement := Vector2(0, 4)
    if gesture == Gesture.DRAG: movement = Vector2(14, 0)
    if gesture == Gesture.WHEEL: movement = Vector2(0, -5)
    _motion = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    _motion.tween_property($Diagram, "position", _home + movement, motion_seconds)
    _motion.tween_property($Diagram, "position", _home, motion_seconds)
