extends Control
## The street and the notebook share one experiment, one undo stack and one save.
const Pointer := preload("res://interface/keys/pointer.gd")
const Paragraph := preload("res://interface/press/paragraph.gd")
const Typeset := preload("res://interface/language/typeset.gd")
const SURFACES := {"cups":"Table","punch":"Margins","draft":"Strips","roller":"Cylinder"}
signal command(code: int)
signal changed(sound: StringName)

@export_range(.05,.6,.01,"suffix:s") var unfold := .24
@export_range(1,6,.1,"suffix:fps") var speed := 2.8
@export_range(.25,.9,.05) var slow_rate := .38
@export_range(.2, 1, .05) var hold_before_change := .7
@export var resting := Color("233c40")
@export var corrective := Color("972c21")
@export var matched := Color("12604f")

var surface: Control
var tool
var research
var _film := 0.0
var _tween: Tween
var _mark := ""
var _tip := 0
var _calm := false
var _joined := false
@onready var _base: Vector2 = $Desk.position
@onready var _top: Vector2 = $Question.position
@onready var link := $Desk/Guide/Tools/Link
@onready var replay := $Desk/Guide/Tools/Replay
@onready var bar := $Desk/Keys


static func supports(model, registry) -> bool:
    if not model or not model.study or not SURFACES.has(model.page.id) or model.route.size() != 1:
        return false
    if registry.zone != registry.FILES.district(model.page.id) or not registry.can_open(model.page):
        return false
    if registry.data.negatives.pending(model.page.id):
        return false
    match model.page.id:
        "cups":
            return registry.data.proved("mold") and registry.data.proved("loop") and registry.state.has("SYS_THERM") and registry.state.has("SYS_ECHO")
        "roller","draft":
            return registry.data.proved("type") and registry.data.proved("time")
        "punch":
            return registry.data.proved("strap") and registry.data.proved("draft") and registry.data.proved("roller")
    return false


func _ready() -> void:
    set_process(false)
    for key in bar.get_children() + [link, replay, $Question/Book]:
        key.activated.connect(command.emit)


func present(model, progress, calm: bool, hint_step: int, tracing := false) -> void:
    _calm = calm
    tool = model.study
    research = progress
    _film = 0
    _tip = hint_step
    _mark = ""
    surface = $Desk.get_node(SURFACES[model.page.id])
    if model.page.id == "punch":
        surface.tracing = tracing
    for name_ in SURFACES.values():
        $Desk.get_node(name_).visible = $Desk.get_node(name_) == surface
    surface.bind(tool, progress, _calm)
    _joined = surface.linked
    $Question/Title.write(tool.sample.title)
    $Question/Task.text = Paragraph.balance($Question/Task,surface.task)
    link.visible = _joined
    replay.visible = true
    show()
    update_face()
    if _tween:
        _tween.kill()
    $Desk.position = _base
    $Question.position = _top
    modulate.a = 1.0
    if not _calm:
        _tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
        _tween.tween_property($Desk, "position", _base, unfold).from(_base + Vector2(0,82))
        _tween.tween_property($Question, "position", _top, unfold).from(_top - Vector2(0,36))
        _tween.tween_property(self, "modulate:a", 1, unfold * .67).from(.18)


func dismiss() -> void:
    if _tween:
        _tween.kill()
    set_process(false)
    hide()
    if surface:
        surface.close()
        surface.hide()
    surface = null
    tool = null
    research = null


func _notification(what: int) -> void:
    if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and visible and tool:
        update_face()


func _process(delta: float) -> void:
    if not is_visible_in_tree() or not tool:
        set_process(false)
        return
    if not tool.running:
        return
    var rate := speed
    if tool.sample.face == "drum":
        if tool.focus:
            rate *= slow_rate
        if research.proved("type") and tool.parts[2] == tool.sample.marks[0]:
            rate = minf(rate,1.0/hold_before_change)
    _film += delta * rate
    if _film >= 1.0:
        tool.advance(1)
        _film = fmod(_film,1.0)
        surface.refresh()


func update_face() -> void:
    surface.refresh()
    link.caption = surface.link_caption()
    replay.caption = surface.replay_caption()
    bar.display(surface.keys + "    E  검증    X  실행 취소    H  도움    Esc  뒤로",21,1480)
    var line: String = _mark
    if not line:
        if _tip:
            line = surface.help(_tip)
        else:
            line = surface.notice()
    var memo: Label = $Desk/Guide/Notice
    memo.add_theme_color_override("font_color", corrective if _mark else matched if tool.solved() else resting)
    memo.text = Paragraph.balance(memo,line)
    set_process(tool.running)


func validate() -> bool:
    if tool.solved():
        return true
    tool.running = false
    _mark = surface.objection()
    update_face()
    changed.emit(&"error")
    return false


func act(code: int, dx: int, dy: int) -> void:
    if code == KEY_X:
        tool.undo()
    elif code == KEY_H:
        _tip = (_tip + 1) % 3
    elif code == KEY_Q and not _joined:
        return
    elif not surface.action(code, dx, dy):
        return
    _after_edit(code)


func _after_edit(code: int) -> void:
    _mark = ""
    _film = 0
    if code != KEY_H:
        _tip = 0
    update_face()
    var sound := &"latch" if code in [KEY_F,KEY_Q] else &"select"
    changed.emit(sound)


func click(at: Vector2, button: int) -> void:
    if button == MOUSE_BUTTON_RIGHT:
        command.emit(KEY_ESCAPE)
        return
    if button in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
        var right := button == MOUSE_BUTTON_WHEEL_DOWN
        command.emit((KEY_D if right else KEY_A) if tool.sample.kind != "balance" else (KEY_S if right else KEY_W))
        return
    if button != MOUSE_BUTTON_LEFT or Pointer.contains(bar,at) or Pointer.contains($Desk/Guide,at) or Pointer.contains($Question,at):
        return
    var action: int = surface.press(at)
    if action:
        _after_edit(action)
