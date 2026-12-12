extends Control
## 제보 원고 한 줄 = 인용문, 정답, 오답 세 개, 힌트, 해설.
signal mistake
signal completed(success: bool, errors: int)
signal sound(id: StringName)

enum State {READ, HOLD, CHOOSE, SOLVED}
const BRASS := Color(1, 0.839, 0.518)
const MINT := Color(0.51, 0.988, 0.816)
const CORAL := Color(1, 0.65, 0.54)

@export_range(0.1, 1.0, 0.01) var hold_time := 0.32
@export var selected_style: StyleBox
@export var idle_style: StyleBox

@onready var _plates := $Ring/Choices.get_children()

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
    $Letter/Quote.text = "“" + _copy[0] + "”"
    $Letter/Shield.text = "첫 오답 보호" if protect else ""
    $Hint.text = "어떤 증거를 내밀면 이 말이 틀렸다는 걸 보여 줄 수 있을까?"
    $Hint.add_theme_color_override("font_color", MINT)
    $Ring.show()
    $Explanation.hide()
    _refresh()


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
        sound.emit(&"select")
        _refresh()


func tick(delta: float) -> void:
    if _state != State.HOLD:
        return
    _elapsed += delta
    $Ring/Pointer.rotation = TAU * minf(1.0, _elapsed / hold_time)
    if _elapsed >= hold_time:
        _state = State.CHOOSE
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
        slot.modulate = Color.WHITE if selected else Color(0.77, 0.83, 0.86)
        if i == _excluded:
            slot.modulate = Color(0.49, 0.58, 0.57, 0.7)
        slot.scale = Vector2.ONE * (1.055 if selected else 1.0)
        slot.get_node("Name").add_theme_color_override("font_color", BRASS if selected else Color.WHITE)
    match _state:
        State.READ: $Footer/Keys.text = "E 길게   단서 링 열기               Esc   그만두기"
        State.HOLD: $Footer/Keys.text = "E를 조금 더 누르고 있어!"
        State.CHOOSE: $Footer/Keys.text = "A / D   단서 선택          E 떼기   반박하기          Esc   그만두기"
        State.SOLVED: $Footer/Keys.text = "E   제보 정리하기"


func _submit() -> void:
    if _cursor == _answer:
        _state = State.SOLVED
        $Ring.hide()
        $Explanation.show()
        $Explanation/Proof.text = _copy[1]
        $Explanation/Reason.text = _copy[6]
        $Hint.text = "모순을 찾아냈어!"
        $Hint.add_theme_color_override("font_color", MINT)
        sound.emit(&"success")
        return
    _errors += 1
    mistake.emit()
    _state = State.READ
    $Hint.text = _copy[5]
    $Hint.add_theme_color_override("font_color", CORAL)
    if _protected and _errors == 1:
        $Letter/Shield.text = "첫 오답 무효"
    else:
        $Letter/Shield.text = "다시 추리해 봐"
    sound.emit(&"error")
