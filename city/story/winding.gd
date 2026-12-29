extends CanvasLayer
## 첫 바퀴는 정적, 둘째는 날갯짓, 셋째는 눈을 떠서 백업 필름으로 이어진다.
const Lens := preload("res://city/story/negative/exposure.gd")
const Paragraph := preload("res://interface/press/paragraph.gd")
const Typeset := preload("res://interface/language/typeset.gd")
@export_range(.25,1.25,.01,"suffix:s") var duration := .67
@export_range(.15,1.0,.01,"suffix:s") var twitch := .32
@export_range(.3,1.5,.01,"suffix:s") var awaken := .71
@export_range(0,31,1) var closed := 10
@export_range(0,31,1) var wingtip := 11
@export_range(0,31,1) var flick := 12
@export_range(0,31,1) var unfold := 17
@export_range(0,31,1) var awake := 30
@onready var owl: AnimatedSprite2D = $Desk/Ring/Otto
@onready var _crank := $Desk/Cup/Wheel
@onready var _bearing := $Desk/Ring/Plate
@onready var _note := $Desk/Note
@onready var _reply := $Desk/Note/Reply
@onready var _home: float = _crank.rotation
@onready var _start: String = _reply.text
var turns := 0
var _line := ""
var _city: Node
var _done: Callable
var _spin: Tween
var _entry: Tween
var _queued := false


func open(city: Node, done: Callable) -> void:
    _city = city
    _done = done
    for i in Lens.WINDING.size():
        if city.record.has(Lens.WINDING[i]):
            turns = i
    var prefs = city.hud.preferences
    if prefs:
        prefs.changed.connect(_preferences)
    for part: Control in [$Desk/Touch,$Desk/Note/Action]:
        part.gui_input.connect(_click.bind(part))
        part.mouse_entered.connect(_highlight.bind(true))
        part.mouse_exited.connect(_highlight.bind(false))
    _rest()
    if not _still():
        _entry = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
        _entry.tween_property($Desk,"modulate:a",1.,.21).from(0.)
        _entry.parallel().tween_property(_note,"position:y",_note.position.y,.25).from(_note.position.y+21.)


func _still() -> bool:
    return _city.hud.preferences and _city.hud.preferences.values.motion


func _preferences() -> void:
    if _still() and _entry and _entry.is_running():
        _entry.custom_step(1.)
    _fit()


func _fit() -> void:
    var size := Typeset.step(self)
    Typeset.reading_line($Desk/Note/Title,size,2)
    _reply.text = _line
    Typeset.reading_block(_reply,size)
    _reply.text = Paragraph.balance(_reply,_line)


func _rest() -> void:
    owl.frame = wingtip if turns==2 else closed
    _line = _start if not turns else _city.story.winding[turns-1].get_slice("|",1)
    _fit()
    _frame(0.)
    for i in 3:
        _note.get_node("Marks/Hole%d/Pin" % i).visible = i < turns


func _highlight(active: bool) -> void:
    var tint := Color(1.18,1.12,1.02) if active else Color.WHITE
    $Desk/Cup/Wheel/Handle.modulate = tint
    $Desk/Note/Action.self_modulate = tint


func _click(event: InputEvent, part: Control) -> void:
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
        part.accept_event()
        turn()


func turn() -> void:
    if not can_process() or not visible:
        return
    # 한 번 감는 도중 미리 눌러 둔 다음 한 번만 받는다. 키 반복으로 끝까지 감지 않는다.
    if _spin:
        _queued = turns < 2
        return
    $Desk/Note/Action/Command/Caps/First.press()
    $Key.pitch_scale = .88 + .09*turns
    $Key.play()
    _spin = create_tween()
    _spin.tween_method(_frame,0.,1.,duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _spin.tween_callback(_catch)
    if turns == 1:
        _spin.tween_method(_wing,0.,1.,twitch)
    elif turns == 2:
        _spin.tween_method(_wake,0.,1.,awaken)
        _spin.tween_interval(.75)
    _spin.tween_callback(_finish)


func _frame(t: float) -> void:
    var angle := 0. if _still() else t * TAU
    _crank.rotation = _home + angle
    _bearing.rotation = -(turns * TAU + angle)/3.
    var soft: bool = _city.hud.preferences and _city.hud.preferences.values.soft_light
    $Desk/Ring/Ember.modulate.a = .12 + (turns + t) * (.06 if soft else .16)


func _catch() -> void:
    _note.get_node("Marks/Hole%d/Pin" % turns).show()
    if turns == 2:
        _note.get_node("Action").hide()
        $Desk/Touch.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _line = _city.story.winding[turns].get_slice("|",1)
        _fit()
    if turns:
        $Tick.play()


func _wing(t: float) -> void:
    if _still():
        owl.frame = wingtip
    else:
        owl.frame = roundi(lerpf(closed,flick,t*2.)) if t < .5 else roundi(lerpf(flick,wingtip,(t-.5)*2.))


func _wake(t: float) -> void:
    if _still():
        owl.frame = awake if t >= .56 else wingtip
    else:
        owl.frame = roundi(lerpf(wingtip,unfold,t*5.)) if t < .2 else roundi(lerpf(unfold,awake,(t-.2)/.8))


func _finish() -> void:
    _spin = null
    turns += 1
    _city.record.mark(Lens.WINDING[turns])
    _city.record.save_game()
    if turns == 3:
        hide()
        _done.call()
        return
    _rest()
    if _queued:
        _queued = false
        turn()
