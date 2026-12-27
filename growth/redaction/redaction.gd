extends CanvasLayer
## 필드에서 조사할 때만 열린다. 대사, 오답, 재시도와 포커스 이탈 중에는 시계가 멎는다.
signal sound(id: StringName)
signal resolved(index: int)
signal closed(index: int, solved: bool)
const Archive = preload("res://growth/redaction/archive.tres")
const Typeset := preload("res://interface/language/typeset.gd")
const Bindings := preload("res://interface/keys/bindings.gd")
@onready var _prefs := get_tree().get_first_node_in_group(&"player_preferences")
enum Phase { CLOSED, OBSERVE, RETRY, SOLVED }
@export_range(0.1,0.6) var paper_time := 0.27
@export_range(0.25,1.0) var assisted_speed := 0.72
@export_range(1.0, 18.0) var warning_seconds := 8.0
@onready var _boards := [$Sheet/Reels,$Sheet/Slips,$Sheet/Cipher]
var phase := Phase.CLOSED
var index := -1
var remaining := 0.0
var timeless := false
var _window_live := true
var _slow := false
var _paper: Tween
var _seal: Tween
var _state
var _board
var _file: Resource
var _last_second := -1


func _ready() -> void:
    hide()
    set_process(false)
    if _prefs:
        _prefs.changed.connect(_reading)
        _prefs.keycaps_changed.connect(_fit_tip)
    for board in _boards:
        board.input_key.connect(key)
    $Sheet/Cipher.unfolded.connect(_unfolded)
    for action in $Sheet/Input.get_children():
        action.activated.connect(key)
    $Sheet/Action.pressed.connect(key.bind(KEY_E))
    $Sheet/Aid.pressed.connect(key.bind(KEY_Q))
    $Sheet/Close.pressed.connect(key.bind(KEY_ESCAPE))
    $Result/Note/Continue.pressed.connect(key.bind(KEY_E))
    $Result/Note/Slow.pressed.connect(key.bind(KEY_SPACE))
    $Result/Note/Back.pressed.connect(key.bind(KEY_ESCAPE))
    get_window().focus_exited.connect(_focus.bind(false))
    get_window().focus_entered.connect(_focus.bind(true))


func _focus(active: bool) -> void:
    _window_live = active


func open(model, number: int) -> void:
    if visible or not model.case_ready(number):
        return
    _state = model
    index = number
    _file = Archive.files[index]
    _board = _boards[index]
    for board in _boards:
        board.visible = board == _board
    $Sheet/Heading.text = _file.title
    $Sheet/Section.text = "주홍 균열    /    %02d" % (index + 1)
    $Sheet/Objective.text = _file.goal
    var reward: Vector2i = _state.CATALOG.breach_reward[index]
    $Sheet/Reward.text = "우표 %d장   +   %d XP" % [reward.x + 2 + int(_state.has("ANI_06")),reward.y + 15]
    timeless = _file.seconds <= 0.0
    _begin(true)
    show()
    set_process(true)
    _enter()
    sound.emit(&"reveal")


func _begin(fresh: bool) -> void:
    phase = Phase.OBSERVE
    $Result.hide()
    remaining = _file.seconds
    _board.start(_state,fresh)
    _slow = index > 0 and _board.slower
    _last_second = -1
    _refresh()
    _time()
    _reading()


func _enter() -> void:
    if _paper: _paper.kill()
    _paper = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
    _paper.tween_property($Sheet,"position:y",58.0,paper_time).from(113.0)
    _paper.tween_property($Sheet,"rotation",0.0,paper_time).from(-0.043)
    _paper.tween_property($Sheet,"modulate:a",1.0,paper_time * 0.65).from(0.0)
    _paper.tween_property($Dusk,"modulate:a",1.0,paper_time * 0.62).from(0.0)
    if _still():
        _paper.custom_step(paper_time)


func _still() -> bool:
    return _prefs and _prefs.values.motion


func _step() -> int:
    return _prefs.values.type_size if _prefs else 0


func _reading() -> void:
    if phase == Phase.CLOSED: return
    var step := _step()
    Typeset.reading_line($Sheet/Objective,step)
    Typeset.reading_line($Sheet/Reward,step)
    Typeset.reading_line($Sheet/Count,step)
    if _board == $Sheet/Slips:
        $Sheet/Slips.reading(step)
    _fit_tip()
    if $Result.visible:
        Typeset.reading_line($Result/Note/Note,step)
        Typeset.reading_line($Result/Note/Tip,step)


func _fit_tip() -> void:
    if phase != Phase.CLOSED:
        Typeset.reading_block($Sheet/Tip,_step(),2)


func _time() -> void:
    $Sheet/Ink.visible = not timeless
    if timeless:
        $Sheet/Count.text = "시간 제한 없음"
        $Sheet/Count.add_theme_color_override("font_color",Color("15435b"))
        return
    $Sheet/Ink.material.set_shader_parameter("progress",1.0 - remaining / _file.seconds)
    var second := ceili(remaining)
    if second == _last_second:
        return
    _last_second = second
    var alarm := remaining <= warning_seconds
    $Sheet/Count.add_theme_color_override("font_color",Color("a8270d") if alarm else Color("15435b"))
    $Sheet/Count.text = "%s%02d분 %02d초" % ["검열 지연   " if _slow else "",second/60,second%60]
    Typeset.reading_line($Sheet/Count,_step())
    if alarm and second > 0:
        sound.emit(&"select")


func _process(delta: float) -> void:
    if not _window_live or phase != Phase.OBSERVE:
        return
    if index == 0:
        _board.play(delta)
    if not timeless and (not _paper or not _paper.is_running()):
        remaining = maxf(0.0, remaining - delta * (assisted_speed if _slow else 1.0))
        _time()
        if remaining <= 0.0:
            _failure(true)


func _unfolded() -> void:
    if phase == Phase.OBSERVE and _board == $Sheet/Cipher:
        _refresh()


func _refresh() -> void:
    $Sheet/Tip.text = _board.tip()
    _fit_tip()
    var prompts: Array = _board.keys()
    for i in $Sheet/Input.get_child_count():
        var action = $Sheet/Input.get_child(i)
        action.visible = i < prompts.size()
        if action.visible:
            action.assign(prompts[i][0],prompts[i][1])
    var busy: bool = _board == $Sheet/Cipher and _board.unfolding()
    $Sheet/Action.disabled = busy
    $Sheet/Action.mouse_default_cursor_shape = Control.CURSOR_ARROW if busy else Control.CURSOR_POINTING_HAND
    $Sheet/Action/Guide.keys = "Enter" if _board == $Sheet/Cipher and Bindings.keypad_digit(Bindings.physical(KEY_E)) and not Bindings.using_pad else "E"
    $Sheet/Action/Guide.caption = _board.action()
    $Sheet/Action.accessibility_name = $Sheet/Action/Guide.caption
    var aid: String = _board.aid()
    $Sheet/Aid.visible = not aid.is_empty()
    $Sheet/Aid/Guide.caption = aid
    $Sheet/Aid.accessibility_name = aid


func key(code: int) -> void:
    if not visible or phase == Phase.CLOSED:
        return
    if code in [KEY_ENTER, KEY_KP_ENTER]:
        code = KEY_E
    if code == KEY_ESCAPE:
        _leave()
        return
    if phase == Phase.SOLVED:
        if code in [KEY_E,KEY_SPACE]:
            _leave()
        return
    if phase == Phase.RETRY:
        if code == KEY_SPACE and $Result/Note/Slow.visible:
            timeless = true
            _begin(false)
        elif code == KEY_E:
            _begin(false)
        return
    if code == KEY_E and _board == $Sheet/Cipher and _board.unfolding():
        return
    var result: int = _board.key(code)
    if result == 1:
        phase = Phase.SOLVED
        var credit: String = _state.claim_case(index)
        if credit.is_empty():
            phase = Phase.CLOSED
            hide()
            set_process(false)
            closed.emit(index,false)
            return
        resolved.emit(index)
        _result(true,credit,_state.entry("ACH_COUNTER%d" % (index+1)).effect)
        sound.emit(&"success")
    elif result == -1:
        _failure(false)
    else:
        _refresh()
        if code != KEY_NONE:
            sound.emit(&"select")


func _failure(timeout: bool) -> void:
    phase = Phase.RETRY
    var lead: String = _file.timeout if timeout else _file.retry
    _result(false, lead.replace("|","    "), _file.hint)
    sound.emit(&"error")


func _result(won: bool, message: String, note: String) -> void:
    $Result.show()
    $Result/Note/Heading.text = _file.title if won else ("검열 시간이 지났다" if remaining <= 0 and not timeless else "다시 살펴볼 기록")
    $Result/Note/Seal.text = "복원" if won else "재검"
    var amounts := message.rfind("우표 +")
    if won and amounts > 0:
        message = message.left(amounts).strip_edges().trim_suffix("·").strip_edges() + "\n" + message.substr(amounts)
    $Result/Note/Note.text = message
    $Result/Note/Tip.text = note
    _reading()
    $Result/Note/Continue/Guide.caption = "증언 확인" if won else "다시 시도"
    $Result/Note/Continue.accessibility_name = $Result/Note/Continue/Guide.caption
    $Result/Note/Slow.visible = not won and not timeless
    $Result/Note/Back.visible = not won
    if _seal: _seal.kill()
    _seal = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
    _seal.tween_property($Result/Note,"position:y",251.0,0.20).from(300.0)
    _seal.tween_property($Result/Note,"modulate:a",1.0,0.14).from(0.0)
    for decoration in [$Result/Note/Mark,$Result/Note/Seal]:
        _seal.tween_property(decoration,"scale",Vector2.ONE,0.21).from(Vector2.ONE*1.95).set_delay(0.08).set_trans(Tween.TRANS_BACK)
    if _still():
        _seal.custom_step(0.3)


func _leave() -> void:
    var won := phase == Phase.SOLVED
    phase = Phase.CLOSED
    hide()
    set_process(false)
    if _seal: _seal.kill()
    if _paper: _paper.kill()
    closed.emit(index,won)
