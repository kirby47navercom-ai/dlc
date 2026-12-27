extends Control
## 제보 원고 한 줄 = 인용문, 정답, 오답 세 개, 힌트, 해설.
signal mistake
signal accepted
signal completed(success: bool, errors: int)
signal sound(id: StringName)

enum State {READ, HOLD, CHOOSE, SOLVED}
const Paragraph = preload("res://interface/press/paragraph.gd")
const PanelMotion := preload("res://city/machines/panel_motion.gd")
const INK := Color("285467")
const WAX := Color("ae3b2e")

@export_range(0.1, 1.0, 0.01) var hold_time := 0.32
@export var selected_style: StyleBox
@export var idle_style: StyleBox

@export_group("제보지와 증거 고리")
@export_range(0.0, 0.4, 0.01, "suffix:s") var entry_time := 0.14
@export_range(0.0, 40.0, 1.0, "suffix:px") var entry_lift := 18.0
@export_range(0.25, 1.0, 0.01) var ring_start := 0.64
@export_range(0.0, 0.08, 0.01, "suffix:s") var owl_delay := 0.04
@export_range(0.0, 0.2, 0.01, "suffix:s") var pointer_time := 0.08
@export_range(0.0, 3.0, 0.1, "suffix:°") var owl_tilt := 1.8
@export_range(1.2, 5.0, 0.1, "suffix:s") var owl_period := 3.0
@export_range(0.0, 0.3, 0.01, "suffix:s") var finding_time := 0.12
@export_range(0, 40, 1, "suffix:px") var finding_slide := 16.0

@export_range(0.055,0.40,0.005,"suffix:s") var pin_time := 0.16
@onready var _memo: Vector2 = $Matched.position
@onready var _tilt: float = $Matched.rotation
var _pin: Tween

@onready var _owl_angle: float = $Ring/Partner.rotation
@onready var _plates := $Ring/Choices.get_children()

var motion_enabled := true
var painted := true
var _intro := PanelMotion.new()
var _age := 0.0
var _turn_age := 0.0
var _turn_start := 0.0
var _state := State.READ
var _elapsed := 0.0
var _cursor := 0
var _answer := 0
var _errors := 0
var _excluded := -1
var _protected := false
var _copy: PackedStringArray
var _pointer_choice := false
var _hold_key := KEY_NONE
const Pointer := preload("res://interface/keys/pointer.gd")


func _ready() -> void:
    for i in _plates.size():
        Pointer.bind_action(_plates[i], _pick.bind(i))
    for area in [$Footer/Cap, $Footer/Keys]:
        Pointer.bind_action(area, _confirm)
    Pointer.bind_action($Footer/Cancel, handle_key.bind(KEY_ESCAPE, true))
    $Footer/Turn/Cap.clickable = true
    $Footer/Turn/Cap.activated.connect(turn)
    Pointer.bind_action($Footer/Turn/Action, turn.bind(KEY_D))


func _pick(index: int) -> void:
    if index == _excluded or _state in [State.HOLD, State.SOLVED]:
        return
    if _state == State.READ:
        _pointer_choice = true
        _state = State.CHOOSE
    _cursor = index
    _turn_age = pointer_time
    _refresh()
    sound.emit(&"select")


func turn(code: int) -> void:
    if _state == State.READ:
        _pick(_cursor)
    handle_key(code, true)


func _confirm() -> void:
    if _state == State.READ:
        _pick(_cursor)
    elif _state == State.CHOOSE:
        _submit()
        _refresh()
    elif _state == State.SOLVED:
        completed.emit(true, _errors)


func begin(question: PackedStringArray, protect: bool, synergy: bool, prior_errors := 0) -> void:
    _errors = prior_errors
    if question.size() != 7:
        push_warning("제보에는 문장과 단서 4개, 힌트, 해설이 필요하다.")
        completed.emit(false, 0)
        return
    _copy = question
    _protected = protect
    _pointer_choice = false
    _hold_key = KEY_NONE
    _state = State.READ
    _cursor = 0
    _elapsed = 0.0
    var order := [1, 2, 3, 4]
    order.shuffle()
    _answer = order.find(1)
    _excluded = order.find(4) if synergy else -1
    if _cursor == _excluded:
        _cursor = 1
    for i in 4:
        _plates[i].get_node("Name").text = "자동 제외" if i == _excluded else _copy[order[i]]
    $Letter/Quote.text = _transcribe(_copy[0])
    $Letter/Shield.text = "첫 오답 차감 면제" if protect else ""
    $Letter/Task.text = "대조 사항"
    $Hint.show()
    _clear_evidence()
    $Hint.text = Paragraph.balance($Hint,"제보와 모순되는 증거를 찾는다.", 0.0, true)
    $Hint.add_theme_color_override("font_color", INK)
    if _errors > 0:
        _retry_hint()
    $Ring.show()
    $Explanation.hide()
    _refresh()
    _present()


func _present() -> void:
    _intro.begin(self, entry_time if motion_enabled else 0.0, Tween.TRANS_CUBIC)
    _intro.reveal($Shade)
    for paper in [$Folder, $Leaves, $Letter, $Hint, $Footer]:
        _intro.reveal(paper, Vector2.DOWN * entry_lift)
    _intro.reveal($Ring, Vector2.ZERO, ring_start)
    _intro.reveal($Ring/Partner, Vector2.ZERO, 1.0, owl_delay)


func settle_motion() -> void:
    _intro.reset()
    _age = 0.0
    $Ring/Partner.rotation = _owl_angle
    if _pin and _pin.is_valid():
        _pin.custom_step(pin_time + 0.1)
    if _state == State.CHOOSE:
        _turn_age = pointer_time
        $Ring/Pointer.rotation = _cursor * PI * 0.5


func stop_motion() -> void:
    _clear_evidence()
    settle_motion()
    _turn_age = 0.0
    $Ring/Pointer.rotation = 0.0


func _transcribe(words: String) -> String:
    return Paragraph.balance($Letter/Quote,"“" + words + "”")


func cancel_hold() -> void:
    if not _pointer_choice and _state in [State.HOLD, State.CHOOSE]:
        _state = State.READ
        _hold_key = KEY_NONE
        _elapsed = 0.0
        _refresh()


func handle_key(code: Key, pressed: bool) -> void:
    if pressed and code == KEY_ESCAPE:
        completed.emit(_state == State.SOLVED, _errors)
        return
    if _state == State.SOLVED:
        if pressed and code in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
            completed.emit(true, _errors)
        return
    if _pointer_choice and code in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
        if pressed:
            _confirm()
        return
    if code in [KEY_E, KEY_SPACE]:
        if pressed and _state == State.READ:
            _hold_key = code
            _state = State.HOLD
            _elapsed = 0.0
        elif code != _hold_key:
            return
        elif not pressed and _state == State.CHOOSE:
            _submit()
        elif not pressed:
            # 짧게 누르면 첫 사건의 증거 고리처럼 펼쳐 둔 채로 고른다.
            _hold_key = KEY_NONE
            _state = State.READ
            _pick(_cursor)
        _refresh()
    elif _state == State.CHOOSE and pressed and code in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT, KEY_UP, KEY_W, KEY_DOWN, KEY_S]:
        var step := 1 if code in [KEY_D, KEY_RIGHT, KEY_DOWN, KEY_S] else -1
        _cursor = wrapi(_cursor + step, 0, 4)
        if _cursor == _excluded:
            _cursor = wrapi(_cursor + step, 0, 4)
        _turn_start = $Ring/Pointer.rotation
        _turn_age = 0.0
        _refresh()
        if motion_enabled and pointer_time > 0.0:
            $Ring/Pointer.rotation = _turn_start
        sound.emit(&"select")


func tick(delta: float) -> void:
    if motion_enabled and _state != State.SOLVED:
        _age += delta
        $Ring/Partner.rotation = _owl_angle + deg_to_rad(owl_tilt) * sin(TAU * _age / owl_period)
        if _state == State.CHOOSE and _turn_age < pointer_time:
            _turn_age = minf(_turn_age + delta, pointer_time)
            var t := 1.0 - pow(1.0 - _turn_age / pointer_time, 3.0)
            $Ring/Pointer.rotation = lerp_angle(_turn_start, _cursor * PI * 0.5, t)
    if _state != State.HOLD:
        return
    _elapsed += delta
    var progress := minf(1.0, _elapsed / hold_time)
    $Footer/Duration.scale.x = progress
    $Ring/Pointer.rotation = TAU * progress
    if _elapsed >= hold_time:
        _state = State.CHOOSE
        _turn_age = pointer_time
        _refresh()
        sound.emit(&"reveal")


func _refresh() -> void:
    var active := _state == State.CHOOSE
    $Ring/Pointer.visible = active or _state == State.HOLD
    $Ring/Pointer.rotation = _cursor * PI / 2.0 if active else 0.0
    for i in 4:
        var selected := i == _cursor and active
        var slot: Panel = _plates[i]
        Pointer.enable(slot, i != _excluded)
        slot.add_theme_stylebox_override("panel", selected_style if selected else idle_style)
        slot.modulate = Color.WHITE if selected else Color(0.93, 0.96, 0.94)
        if i == _excluded:
            slot.modulate = Color(0.75, 0.79, 0.84, 0.75)
        slot.scale = Vector2.ONE * (1.055 if selected else 1.0)
        slot.get_node("Name").add_theme_color_override("font_color", Color("A13726") if selected else Color("42332E"))
    $Footer/Turn.visible = _state != State.SOLVED
    $Footer/Duration.visible = _state == State.HOLD or (active and not _pointer_choice)
    $Footer/Turn/Action.text = "단서 선택" if _pointer_choice else "누른 채로 단서 선택"
    $Footer/Duration.scale.x = 1.0 if active else 0.0
    match _state:
        State.READ: $Footer/Keys.text = "길게 누르기"
        State.HOLD: $Footer/Keys.text = "단서 선택 준비 중"
        State.CHOOSE: $Footer/Keys.text = "반박하기" if _pointer_choice else "떼면 반박"
        State.SOLVED: $Footer/Keys.text = "제보 정리"


func _submit() -> void:
    _pointer_choice = false
    _hold_key = KEY_NONE
    if _cursor == _answer:
        _state = State.SOLVED
        $Ring.hide()
        $Explanation.show()
        _intro.begin(self, finding_time if motion_enabled else 0.0, Tween.TRANS_CUBIC)
        _intro.reveal($Explanation, Vector2.RIGHT * finding_slide)
        $Explanation/Reason.text = Paragraph.balance($Explanation/Reason,_copy[6])
        $Letter/Task.text = "대조 결과"
        $Letter/Shield.text = ""
        $Hint.hide()
        _pin_evidence()
        accepted.emit()
        sound.emit(&"fit")
        return
    _errors += 1
    mistake.emit()
    _state = State.READ
    _retry_hint()
    sound.emit(&"error")


func _retry_hint() -> void:
    $Hint.text = Paragraph.balance($Hint,_copy[5], 0.0, true)
    $Letter/Task.text = "재검토"
    $Hint.add_theme_color_override("font_color", WAX)
    if _protected and _errors == 1:
        $Letter/Shield.text = "우표 차감 면제\n무오답 보너스 제외"
    else:
        $Letter/Shield.text = "오답  %d회" % _errors


# Move the chosen slip itself. All final positions and scales live on the scene.
func _pin_evidence() -> void:
    var slip := $Matched as Panel
    $Matched/Name.text = _copy[1]
    $Matched/Pin.modulate = Color.WHITE if painted else Color(0.68,0.66,0.63)
    slip.show()
    if not motion_enabled or pin_time <= 0.0:
        return
    var picked := _plates[_answer] as Panel
    var origin := picked.get_global_transform() * picked.pivot_offset
    var start := get_global_transform().affine_inverse() * origin - slip.pivot_offset
    _pin = create_tween().set_parallel()
    _pin.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    _pin.tween_property(slip,"position",_memo,pin_time).from(start)
    _pin.tween_property(slip,"rotation",_tilt,pin_time).from(picked.rotation)
    _pin.tween_property(slip,"scale",Vector2.ONE,pin_time).from(picked.scale)
    _pin.tween_property($Matched/Pin,"scale",Vector2.ONE,0.055).from(Vector2.ONE*1.48).set_delay(pin_time-0.055)
    _pin.tween_property($Matched/Pin,"modulate:a",1.0,0.045).from(0.0).set_delay(pin_time-0.055)


func _clear_evidence() -> void:
    if _pin:
        _pin.kill()
    $Matched.hide()
    $Matched.position = _memo
    $Matched.rotation = _tilt
    $Matched.scale = Vector2.ONE
    $Matched/Pin.scale = Vector2.ONE
    $Matched/Pin.modulate.a = 1.0
