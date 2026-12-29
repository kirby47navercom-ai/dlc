extends Control
## The individual slugs read in reverse. Only the impression reads as a headline.
signal pulled
signal picked(slot: int)

const Pointer := preload("res://interface/keys/pointer.gd")

@export_range(.6,1.8,.01,"suffix:s") var print_time := 1.13
@export_range(0.,.30,.01,"suffix:s") var drop_time := .14
@export_range(6,44,1,"suffix:px") var travel := 26.0
@onready var press: Control = get_parent()
@onready var sheet: Control = press.get_node("Sheet")
@onready var ink: Label = sheet.get_node("Facsimile")
@onready var die: TextureRect = $Handle/Die
@onready var _home: Vector2 = $Bed.position
@onready var _paper := sheet.position
@onready var _margin: float = $Bed/Block2.position.x
@onready var _gap: float = $Bed/Block1.position.x-$Bed/Block2.get_rect().end.x
@export var idle := Color(.72,.7,.68)
@export var held := Color(1.22,1.16,1.02)
var _lock_in: Tween


func _ready() -> void:
    $Handle.center_pressed.connect(_pull)
    $Handle.stepped.connect(_pull)
    for i in 3:
        Pointer.enable($Bed.get_node("Block%d"%i),true)
        $Bed.get_node("Block%d"%i).gui_input.connect(_touch.bind(i))


var _order := PackedInt32Array([0,1,2])


func _touch(event: InputEvent, block: int) -> void:
    if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
        accept_event()
        picked.emit(_order.find(block))


func _pull(step := 1) -> void:
    if step > 0 and is_visible_in_tree():
        pulled.emit()


func seat(lines: PackedStringArray, order: PackedInt32Array, moving: bool) -> void:
    show()
    if moving:
        _lock_in = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    for i in 3:
        var block: Control = $Bed.get_node("Block%d"%i)
        block.get_node("Proof").write(lines[i])
        if moving:
            _lock_in.tween_property(block,"position:y",block.position.y,drop_time).from(block.position.y+travel).set_delay(i*drop_time*.5)
    ink.visible_ratio = 0.
    arrange(order,0)


## Lay the slugs on the bed from left to right and light the one at the cursor.
func arrange(order: PackedInt32Array, cursor: int) -> void:
    _order = order.duplicate()
    var x := _margin
    for slot in 3:
        var block: Control = $Bed.get_node("Block%d"%order[slot])
        block.position.x = x
        x += block.size.x+_gap
        block.modulate = held if slot==cursor else idle


## The proof stays on the paper while the bed is unlocked for another pull.
func release() -> void:
    die.progress = 0.0
    $Bed.position = _home
    $Bed.modulate = Color.WHITE
    sheet.position = _paper
    press.get_node("Roller").progress = 0.0


func _settle() -> void:
    if _lock_in and _lock_in.is_valid():
        _lock_in.custom_step(drop_time*3.0+.01)
        _lock_in.kill()
    _lock_in = null


func clear() -> void:
    if not visible:
        return
    _settle()
    hide()
    $Handle.cancel()
    die.progress = 0.0
    $Bed.position = _home
    $Bed.modulate = Color.WHITE
    sheet.position = _paper
    ink.visible_ratio = 1.


func imprint(t: float) -> void:
    if _lock_in:
        _settle()
    die.progress = smoothstep(.0,.23,t)
    var impact := smoothstep(.19,.29,t)-smoothstep(.31,.53,t)
    $Bed.position = _home + Vector2.UP * travel * impact
    $Bed.modulate = Color.WHITE.lerp(Color("897766"),smoothstep(.16,.32,t))
    press.get_node("Roller").progress = smoothstep(.12,.73,t)
    var feed := smoothstep(.32,.70,t)
    sheet.position = _paper + Vector2.DOWN * (travel * (smoothstep(.11,.29,t)-feed))
    ink.visible_ratio = feed
