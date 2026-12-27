extends Control
## 자물쇠 안에서만 투자 순위를 읽는다. 보유 목록과 필드 조작은 바꾸지 않는다.
signal input_key(key: int)
signal unfolded
const Pointer := preload("res://interface/keys/pointer.gd")
const Archive = preload("res://growth/redaction/archive.tres")
const TOOLS = {
    "MOV":{"label":"와이어","icon":preload("res://growth/redaction/wire.svg")},
    "SYS":{"label":"잔상","icon":preload("res://art/inquiry/veil.tres")},
    "UI":{"label":"확대경","icon":preload("res://growth/redaction/loupe.svg")},
    "GFX":{"label":"분광경","icon":preload("res://art/city/prism.tres")},
    "ECO":{"label":"선별기","icon":preload("res://growth/redaction/sorter.svg")},
    "ANI":{"label":"영사기","icon":preload("res://art/inquiry/film.tres")}
}
const MANUAL = {"label":"수동 판독","icon":preload("res://art/inquiry/record.tres")}
@export var symbols: Array[Texture2D] = [preload("res://art/city/watch.tres"),preload("res://art/city/bag.tres"),preload("res://art/slices/key.tres")]
@export var names := PackedStringArray(["시계","가방","열쇠"])
var blocked := ""
var tools: Array = []
var solution := [0,0,0]
var dials := [0,0,0]
var shown := [false,false]
var order := [0,1,2]
var cursor := 0
var assisted := false
var slower := false
var show_check := false
var _frames := [null,null]
var _turns := [null,null,null]
var _typed_last := false
@onready var _prefs := get_tree().get_first_node_in_group(&"player_preferences")
@onready var _reels := [$Dial0,$Dial1,$Dial2]
@onready var _sheets := [$Slip0,$Slip1]
@onready var _digit_y: float = $Dial0/Value.position.y


func _ready() -> void:
    for i in 3:
        _reels[i].get_node("Pick").pressed.connect(_pick.bind(i))
        _reels[i].get_node("Pick").gui_input.connect(_wheel.bind(i))
    for i in 2:
        _sheets[i].get_node("Scan").pressed.connect(_click_scan.bind(i))


func _click_scan(i: int) -> void:
    input_key.emit(KEY_Q if i == 0 else KEY_R)


func _wheel(event: InputEvent, i: int) -> void:
    var step := Pointer.wheel(event)
    if not step: return
    _reels[i].get_node("Pick").accept_event()
    cursor = i
    input_key.emit(KEY_W if step < 0 else KEY_S)


func _pick(i: int) -> void:
    _typed_last = false
    if cursor == i:
        input_key.emit(KEY_W)
    else:
        cursor = i
        _show_digits()
        input_key.emit(KEY_NONE)


func start(state, fresh: bool) -> void:
    _typed_last = false
    var money: Dictionary = state.invested()
    var branches := money.keys()
    branches.sort_custom(func(a,b):
        if money[a] == money[b]:
            return a < b
        return money[a] > money[b])
    blocked = branches[0]
    tools = branches.slice(1,3)
    # 동작에는 해독, 편의에는 오답 확인, 시스템에는 판독 유예가 붙는다.
    assisted = blocked != "ANI" and state.has("ANI_06")
    slower = (blocked != "ANI" and state.linked("ANI")) or (blocked != "SYS" and state.linked("SYS"))
    show_check = blocked != "UI" and state.has("UI_BOARD")
    $Banned.text = "%s  ·  우표 %d장" % [Archive.BRANCHES[blocked],money[blocked]]
    if fresh:
        var picks := range(10)
        picks.shuffle()
        solution = picks.slice(0,3)
        order.shuffle()
        if order == [0,1,2]:
            order = [2,0,1]
        cursor = 0
        shown = [false,false]
        dials = [0,0,0]
    for i in 2:
        var tool: String = tools[i]
        var sheet: Node = _sheets[i]
        var instrument: Dictionary = TOOLS[tool] if money[tool] else MANUAL
        sheet.get_node("Tool").text = instrument.label
        sheet.get_node("ToolPic").texture = instrument.icon
        if _frames[i]:
            _frames[i].kill()
            _frames[i] = null
            shown[i] = not fresh
        sheet.scale = Vector2.ONE
        _show_data(i)
    for j in 3:
        if _turns[j]:
            _turns[j].kill()
            _turns[j] = null
        _reels[j].get_node("Value").position.y = _digit_y
        _reels[j].get_node("Glyph").texture = symbols[j]
        _reels[j].get_node("Tag").text = names[j]
    _show_digits()


func _show_data(i: int, reveal := false) -> void:
    var sheet: Node = _sheets[i]
    var visible_clue: bool = reveal or shown[i]
    sheet.get_node("ToolPic").visible = not visible_clue
    var button: Button = sheet.get_node("Scan")
    button.get_node("Guide").visible = not visible_clue
    button.text = "판독 완료" if shown[i] else ("판독 중" if reveal else "")
    button.accessibility_name = button.text if visible_clue else "판독"
    button.disabled = visible_clue
    button.mouse_default_cursor_shape = Control.CURSOR_ARROW if visible_clue else Control.CURSOR_POINTING_HAND
    for j in 2:
        var note := sheet.get_node("Fact%d" % j) as Control
        note.visible = visible_clue and (i == 0 or j == 0)
        if not note.visible:
            continue
        var index: int = order[j if i == 0 else 2]
        note.position.y = 86 + 73*j if i == 0 else 119
        note.get_node("Icon").texture = symbols[index]
        note.get_node("Name").text = names[index]
        note.get_node("Code").text = str(solution[index])


func _still() -> bool:
    return _prefs and _prefs.values.motion


func _available(i: int) -> bool:
    return not shown[i] and _frames[i] == null


func unfolding() -> bool:
    return not _available(0) and not _available(1) and not (shown[0] and shown[1])


func _scan(i: int) -> void:
    if not _available(i):
        return
    var sheet: Control = _sheets[i]
    if _still():
        _finish_scan(i)
        return
    sheet.get_node("Scan").disabled = true
    var motion := create_tween().set_trans(Tween.TRANS_QUAD)
    _frames[i] = motion
    motion.tween_property(sheet,"scale:x",0.06,0.085)
    motion.tween_callback(_show_data.bind(i,true))
    motion.tween_property(sheet,"scale:x",1.0,0.15).set_ease(Tween.EASE_OUT)
    motion.tween_callback(_finish_scan.bind(i))


func _finish_scan(i: int) -> void:
    _frames[i] = null
    shown[i] = true
    _sheets[i].scale = Vector2.ONE
    _show_data(i)
    if assisted and shown[0] and shown[1]:
        dials[0] = solution[0]
        cursor = 1
        _typed_last = false
        _show_digits()
    unfolded.emit()


func _show_digits() -> void:
    for i in 3:
        var slot: Node = _reels[i]
        slot.get_node("Rim").visible = i == cursor
        var numeral: Label = slot.get_node("Value")
        numeral.text = str(dials[i])
        numeral.add_theme_color_override("font_color",Color("163043") if i == cursor else Color("fff1d2"))
    $Note.text = "필름이 첫 자리를 복원했다." if assisted and shown[0] and shown[1] else "그림과 같은 숫자를 맞춘다."


func _set_digit(digit: int, move: bool) -> void:
    var i := cursor
    dials[i] = posmod(digit,10)
    if _turns[i]:
        _turns[i].kill()
    var value: Label = _reels[i].get_node("Value")
    value.position.y = _digit_y
    _turns[i] = null
    if not _still():
        var motion := create_tween().set_trans(Tween.TRANS_QUAD)
        _turns[i] = motion
        motion.tween_property(value,"position:y",_digit_y,0.12).from(_digit_y+10.0)
    _typed_last = move and cursor == 2
    if move and not _typed_last:
        cursor += 1
    _show_digits()


func key(code: int) -> int:
    match code:
        KEY_Q, KEY_R:
            _scan(int(code == KEY_R))
        KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT:
            _typed_last = false
            cursor = posmod(cursor + (1 if code in [KEY_D, KEY_RIGHT] else -1),3)
            _show_digits()
        KEY_W, KEY_S, KEY_UP, KEY_DOWN:
            _set_digit(dials[cursor] + (1 if code in [KEY_W,KEY_UP] else -1), false)
        KEY_BACKSPACE:
            if not _typed_last: cursor = maxi(0,cursor - 1)
            _set_digit(0,false)
        KEY_E:
            if _available(0) or _available(1):
                _scan(0 if _available(0) else 1)
            elif unfolding():
                return 0
            elif dials == solution:
                return 1
            else:
                if show_check:
                    for i in 3:
                        if dials[i] != solution[i]:
                            cursor = i
                            _show_digits()
                            break
                return -1
        _:
            if code >= KEY_0 and code <= KEY_9:
                _set_digit(code - KEY_0,true)
            elif code >= KEY_KP_0 and code <= KEY_KP_9:
                _set_digit(code - KEY_KP_0,true)
    return 0


func tip() -> String:
    if not shown[0] or not shown[1]:
        return "가장 많은 우표를 쓴 계열이 막혔다. 남은 도구로 판독한다."
    if show_check:
        return "수첩이 첫 번째 오답을 짚어 준다. 그림의 순서를 확인한다."
    return "숫자를 적은 순서와 자물쇠 그림의 순서가 다르다."


func keys() -> Array:
    return [["Q/R","판독"],["A/D","자리 선택"],["W/S","조절 · 숫자 입력"]]


func action() -> String:
    if unfolding(): return "판독 중"
    return "열기" if shown[0] and shown[1] else "판독"


func aid() -> String:
    return ""
