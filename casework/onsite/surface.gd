extends Control
const Pointer := preload("res://interface/keys/pointer.gd")
@export var task := ""
@export var keys := ""
@export_multiline var first_tip := ""
@export_multiline var second_tip := ""
@export_range(.05,.4,.01,"suffix:s") var response := .15
@export var gold := Color("ffdf84")
@export var dark := Color("132f39")
@export var red := Color("9b3424")
@export var paper := Color("fff0c9")
var tool
var progress
var linked := true
var still := false
var _lift: Tween


func bind(instrument, research, calm: bool) -> void:
    tool = instrument
    progress = research
    still = calm


func close() -> void:
    if _lift:
        _lift.kill()
    tool = null
    progress = null
    set_process(false)


func refresh() -> void:
    queue_redraw()


func help(level: int) -> String:
    return first_tip if level == 1 else second_tip


func objection() -> String:
    return tool.feedback()


func link_caption() -> String:
    return ""


func replay_caption() -> String:
    return "정지" if tool.running else "재생"


func action(code: int, dx: int, dy: int) -> bool:
    if dx or dy:
        tool.move(dx,dy)
    elif code == KEY_F:
        tool.mark()
    elif code == KEY_R and tool.sample.kind == "film":
        tool.running = not tool.running
    else:
        return false
    return true


func press(_at: Vector2) -> int:
    return 0


func notice() -> String:
    return tool.sample.memo


func slot_at(parent: Node, at: Vector2) -> int:
    for item: Control in parent.get_children():
        if Pointer.contains(item,at):
            return item.get_index()
    return -1


func raise(item: Control, distance: float) -> void:
    if _lift:
        _lift.kill()
    if still:
        item.position.y = distance
    else:
        _lift = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        _lift.tween_property(item,"position:y",distance,response)
