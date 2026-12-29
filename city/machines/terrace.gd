@tool
extends Control
## 한 번에 한 받침만 움직인다. 종이 위의 세 광선은 아직 확정하지 않은 방향도 따른다.
const Rubbing := preload("res://casework/observations/rubbing.gd")
const Pointer := preload("res://interface/keys/pointer.gd")
signal turned(index: int, angle: int)
signal accepted(commit: bool)
@export var ink := Color("163847")
@export var brass := Color("ac7431")
@export var vermilion := Color("a63824")
@export var teal := Color("167476")
@export_range(.0,.36,.01,"suffix:s") var pivot_time := .16
@export_range(50,104,1,"suffix:px") var dial_radius := 77.0
@export_range(52,104,1,"suffix:px") var separation := 83.0
var _turns := PackedInt32Array([0,0,0])
var _slot := 0
var _tips := 0
## 도움을 두 번 청하기 전에는 받침의 바늘과 탁본만 보고 맞춘다.
var _rays := false
var _pointer := 0.0
var _tween: Tween
var _calm := false
var choice: int:
    get: return _turns[_slot]


func _ready() -> void:
    if Engine.is_editor_hint(): return
    for command in $Keys.get_children():
        command.activated.connect(handle)
    Pointer.bind_action($Left,handle.bind(KEY_A))
    Pointer.bind_action($Right,handle.bind(KEY_D))
    Pointer.enable($Dial,true)
    $Dial.gui_input.connect(_dial_hit)


func open(slot: int, values: PackedInt32Array, calm: bool) -> void:
    _slot = slot
    _turns = values.duplicate()
    _tips = 0
    $Help.text = ""
    $Heading.text = ["왼쪽 거울","가운데 거울","오른쪽 거울"][slot]
    _calm = calm
    settle()
    show()


func settle() -> void:
    if _tween:
        _tween.kill()
        _tween = null
    _pose(choice)


func _pose(value: float) -> void:
    _pointer = value
    queue_redraw()


func _dial_hit(event: InputEvent) -> void:
    if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
        return
    $Dial.accept_event()
    var at: Vector2 = event.position - ($Pivot.position - $Dial.position)
    if at.length() < 20.0 or at.y > 24.0: return
    var angle := atan2(maxf(0.0, -at.y), at.x)
    _choose(clampi(roundi(angle*4.0/PI),0,3))


func handle(key: int) -> void:
    if not is_visible_in_tree(): return
    match key:
        KEY_A, KEY_LEFT, KEY_UP, KEY_W: _choose(posmod(choice+1,4))
        KEY_D, KEY_RIGHT, KEY_DOWN, KEY_S: _choose(posmod(choice-1,4))
        KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: accepted.emit(true)
        KEY_ESCAPE: accepted.emit(false)
        KEY_H: _help()


## Where to look, how many bases already match, then which rubbing belongs here. A fourth press clears it.
func _help() -> void:
    _tips = (_tips + 1) % 4
    var matched := 0
    for i in 3:
        matched += int(_turns[i] == Rubbing.angles()[i])
    if _tips == 2:
        _rays = true
        queue_redraw()
    match _tips:
        0: $Help.text = ""
        1: $Help.text = "아래쪽 홈의 개수가 같은 탁본을 찾고, 붉은 쐐기와 바늘의 방향을 맞춘다."
        2: $Help.text = "탁본과 방향이 맞은 거울   %d / 3" % matched
        3: $Help.text = tr("이 받침은 홈이 %d개다. 왼쪽에서 %d번째 탁본대로 돌린다.") % [Rubbing.GROOVES[_slot], Rubbing.PAPER.find(_slot)+1]


func _choose(next: int) -> void:
    if next == choice: return
    $Help.text = ""
    _turns[_slot] = next
    if _calm or is_zero_approx(pivot_time):
        settle()
    else:
        if _tween: _tween.kill()
        _tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
        _tween.tween_method(_pose,_pointer,float(next),pivot_time)
    turned.emit(_slot,next)


func _draw() -> void:
    if not is_node_ready(): return
    var pivot: Vector2 = $Pivot.position
    Rubbing.impression(self,pivot,dial_radius,2,_pointer,ink,vermilion)
    Rubbing.cut_mark(self,pivot+Vector2(0,11),_slot,14.0,ink)
    for i in 4:
        var tip := pivot + Rubbing.radial(i) * dial_radius
        draw_circle(tip,7.0,ink,true,-1,true)
        draw_circle(tip,4.4,vermilion if i==choice else Color("f1c37c"),true,-1,true)
    draw_circle(pivot,6.0,Color("f1c37c"),true,-1,true)
    draw_line(pivot+Vector2(-3,2),pivot+Vector2(3,-2),ink,2.1,true)
    var center: Vector2 = $Wall.position
    var focus := center + Vector2.UP * separation
    var aligned := _turns == Rubbing.angles() and is_equal_approx(_pointer, float(choice))
    draw_line(center+Vector2.LEFT*(separation+20),center+Vector2.RIGHT*(separation+20),Color(ink,.46),1.8,true)
    draw_arc(focus,9,0,TAU,32,brass,2.2,true)
    if aligned:
        draw_rect(Rect2(focus+Vector2(-21,-10),Vector2(42,63)),teal,false,3.0,true)
        draw_circle(focus,5,teal,true,-1,true)
    for i in 3:
        var start := center + Vector2.RIGHT * (i-1) * separation
        var direction := Rubbing.radial(_pointer if i==_slot else _turns[i])
        var reach := minf(start.distance_to(focus),separation/maxf(.1,-direction.y))
        reach = minf(reach,(separation*1.55 - (start.x-center.x)*signf(direction.x))/maxf(.1,absf(direction.x)))
        var target := start + direction * reach
        var tint: Color = teal if aligned else (vermilion if i==_slot else ink)
        if aligned:
            draw_line(start,focus,teal,3.1,true)
        elif _rays:
            draw_dashed_line(start,target,tint,3.1 if i==_slot else 2.1,7.0,true,true)
        draw_circle(start,8.0,tint,true,-1,true)
        draw_circle(start,3.8,Color("fff1cc"),true,-1,true)
