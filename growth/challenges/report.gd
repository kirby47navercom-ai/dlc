extends Control
## 제보 원고 한 줄 = 인용문, 정답, 오답 세 개, 힌트, 해설.
signal mistake
signal completed(success: bool, errors: int)
signal sound(id: StringName)

enum State {READ, HOLD, CHOOSE, SOLVED}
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

@onready var _owl_angle: float = $Ring/Partner.rotation
@onready var _plates := $Ring/Choices.get_children()

var motion_enabled := true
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


func begin(question: PackedStringArray, protect: bool, synergy: bool) -> void:
    _errors = 0
    if question.size() != 7:
        push_warning("제보에는 문장과 단서 4개, 힌트, 해설이 있어야 해요.")
        completed.emit(false, 0)
        return
    _copy = question
    _protected = protect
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
    $Letter/Shield.text = "첫 오답 보호" if protect else ""
    $Letter/Task.text = "대조 사항"
    $Hint.text = "제보와 모순되는 증거를 찾으세요."
    $Hint.add_theme_color_override("font_color", INK)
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


func stop_motion() -> void:
    _intro.reset()
    _age = 0.0
    _turn_age = 0.0
    $Ring/Pointer.rotation = 0.0
    $Ring/Partner.rotation = _owl_angle


func _transcribe(words: String) -> String:
    # 좁은 제보지에서도 조사와 어미가 다음 줄로 떨어지지 않도록 어절 단위로 옮긴다.
    var quote: Label = $Letter/Quote
    var font := quote.get_theme_font("font")
    var size_px := quote.get_theme_font_size("font_size")
    var lines := PackedStringArray()
    var line := ""
    for word in ("“" + words + "”").split(" "):
        var next := word if line.is_empty() else line + " " + word
        var width := font.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
        if not line.is_empty() and width > quote.size.x:
            lines.append(line)
            line = word
        else:
            line = next
    lines.append(line)
    return "\n".join(lines)


func handle_key(code: Key, pressed: bool) -> void:
    if pressed and code == KEY_ESCAPE:
        completed.emit(false, _errors)
        return
    if _state == State.SOLVED:
        if pressed and code in [KEY_E, KEY_ENTER, KEY_KP_ENTER]:
            completed.emit(true, _errors)
        return
    if code == KEY_E:
        if pressed and _state == State.READ:
            _state = State.HOLD
            _elapsed = 0.0
        elif not pressed and _state == State.CHOOSE:
            _submit()
        elif not pressed:
            _state = State.READ
        _refresh()
    elif _state == State.CHOOSE and pressed and code in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT]:
        var step := 1 if code in [KEY_D, KEY_RIGHT] else -1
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
        slot.add_theme_stylebox_override("panel", selected_style if selected else idle_style)
        slot.modulate = Color.WHITE if selected else Color(0.93, 0.96, 0.94)
        if i == _excluded:
            slot.modulate = Color(0.75, 0.79, 0.84, 0.75)
        slot.scale = Vector2.ONE * (1.055 if selected else 1.0)
        slot.get_node("Name").add_theme_color_override("font_color", Color("A13726") if selected else Color("42332E"))
    $Footer/Turn.visible = _state != State.SOLVED
    $Footer/Duration.visible = _state == State.HOLD or active
    $Footer/Duration.scale.x = 1.0 if active else 0.0
    match _state:
        State.READ: $Footer/Keys.text = "길게 누르기"
        State.HOLD: $Footer/Keys.text = "단서 선택 준비 중"
        State.CHOOSE: $Footer/Keys.text = "떼면 반박"
        State.SOLVED: $Footer/Keys.text = "제보 정리"


func _submit() -> void:
    if _cursor == _answer:
        _state = State.SOLVED
        $Ring.hide()
        $Explanation.show()
        _intro.begin(self, finding_time if motion_enabled else 0.0, Tween.TRANS_CUBIC)
        _intro.reveal($Explanation, Vector2.RIGHT * finding_slide)
        $Explanation/Proof.text = _copy[1]
        $Explanation/Reason.text = _copy[6]
        $Letter/Task.text = "대조 결과"
        $Letter/Shield.text = ""
        $Hint.text = "제보와 증거의 모순 확인"
        $Hint.add_theme_color_override("font_color", INK)
        sound.emit(&"success")
        return
    _errors += 1
    mistake.emit()
    _state = State.READ
    $Hint.text = _copy[5]
    $Letter/Task.text = "재검토"
    $Hint.add_theme_color_override("font_color", WAX)
    if _protected and _errors == 1:
        $Letter/Shield.text = "첫 오답 무효"
    else:
        $Letter/Shield.text = "오답  %d회" % _errors
    sound.emit(&"error")
