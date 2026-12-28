@tool
extends Control
## Read the same document by heat distribution or by the sequence of ink layers.
signal sent
signal cue(name: StringName)

const Pointer := preload("res://interface/keys/pointer.gd")
const Typeset := preload("res://interface/language/typeset.gd")
enum Tool { NONE, HEAT, ECHO }

@export_range(0, 2) var original_slot := 1:
    set(value):
        original_slot = value
        _preview()
@export_range(1, 2) var seconds_before := 1:
    set(value):
        seconds_before = value
        _preview()
@export_range(0., .5, .01) var unfold_seconds := .18
@export_range(0., 1., .01) var send_seconds := .32
## Godot 편집기에서 선택한 도구의 원본 위치와 필름 간격을 확인한다.
@export var preview_tool: Tool = Tool.ECHO:
    set(value):
        preview_tool = value
        _preview()
var tool := Tool.NONE
var cursor := 0
var _sending := false
var _motion := true


func _preview() -> void:
    if not Engine.is_editor_hint() or not is_node_ready():
        return
    tool = preview_tool
    cursor = original_slot if tool == Tool.HEAT else 3 - seconds_before
    _refresh()


func _ready() -> void:
    $Papers.draw.connect(_draw_ink)
    if Engine.is_editor_hint():
        _preview()
        return
    for action in $Keys.get_children():
        action.activated.connect(key)
    for card in $Papers.get_children():
        Pointer.bind_action(card, _select.bind(card.get_index()))


func open(heat: bool, echo: bool, motion: bool) -> void:
    _motion = motion
    _sending = false
    tool = Tool.NONE
    cursor = 0
    $Keys/Heat.visible = heat
    $Keys/Echo.visible = echo
    $Letter.hide()
    show()
    _refresh()
    if _motion and unfold_seconds > 0.:
        var reveal := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
        reveal.tween_property(self, "modulate:a", 1., unfold_seconds).from(0.)
        reveal.tween_property($Stamp, "rotation", 0., unfold_seconds).from(.15)


func key(code: int) -> void:
    if not visible or _sending:
        return
    if code == KEY_Q and $Keys/Heat.visible:
        tool = Tool.HEAT
        cursor = 0
    elif code == KEY_R and $Keys/Echo.visible:
        tool = Tool.ECHO
        cursor = 3
    elif code == KEY_H:
        _message("직접 찍은 결재는 도장에만 열이 남는다." if $Keys/Heat.visible else "붉은 결재인은 덧인쇄보다 먼저 찍혔다.")
        return
    elif tool == Tool.NONE:
        return
    elif code in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT]:
        _select(posmod(cursor + (-1 if code in [KEY_A, KEY_LEFT] else 1), _count()))
        return
    elif code in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
        _send()
        return
    else:
        return
    cue.emit(&"reveal")
    _refresh()


func _count() -> int:
    return 4 if tool == Tool.ECHO else 3


func _select(index: int) -> void:
    if tool == Tool.NONE or _sending:
        return
    cursor = index
    cue.emit(&"select")
    _refresh()


func _message(words: String) -> void:
    $Hint.text = words
    Typeset.reading_line($Hint, Typeset.step(self))


func _refresh() -> void:
    $Keys/Move.visible = tool != Tool.NONE
    $Keys/Send.visible = tool != Tool.NONE
    $Keys/Move.caption = "시간 이동" if tool == Tool.ECHO else "종이 비교"
    $Keys/Heat.modulate = Color("b8ada3") if tool == Tool.ECHO else Color.WHITE
    $Keys/Echo.modulate = Color("b8ada3") if tool == Tool.HEAT else Color.WHITE
    if tool == Tool.HEAT:
        _message("결재인이 눌린 자리만 뜨겁다. 윤전기가 덥힌 종이와 구별한다.")
    elif tool == Tool.ECHO:
        _message("붉은 결재인이 덧인쇄로 가려지기 직전의 순간을 찾는다.")
    else:
        _message("열기나 잔상으로 베르너가 직접 결재한 한 장을 찾는다.")
    for card in $Papers.get_children():
        var i: int = card.get_index()
        card.visible = i < _count()
        Pointer.enable(card, tool != Tool.NONE)
        var slot: float = $Papers.size.x / _count()
        card.position.x = (i + .5) * slot - card.size.x * .5
        card.position.y = 0 if tool != Tool.NONE and i == cursor else 8
        var label: Label = card.get_node("Name")
        label.text = tr("투입구 %d") % (i+1) if tool != Tool.ECHO else (tr("%d초 전") % (3-i) if i < 3 else tr("현재"))
        Typeset.reading_line(label, Typeset.step(self))
    $Papers.queue_redraw()


func _draw_ink() -> void:
    var rail: Control = $Papers
    for card in rail.get_children():
        if not card.visible:
            continue
        var i: int = card.get_index()
        var rect := Rect2(card.position, card.size)
        var focus: bool = tool != Tool.NONE and cursor == i
        var ink := Color("203d43") if focus else Color("574439")
        rail.draw_style_box($Paper.get_theme_stylebox("panel"), rect)
        if focus:
            rail.draw_rect(rect.grow(-5), Color("187378"), false, 4, true)
        var sheet := Rect2(rect.get_center() - Vector2(62, 67), Vector2(124, 100))
        var heat: bool = tool == Tool.HEAT and focus
        var rollers: bool = i == (original_slot + 2) % 3
        rail.draw_rect(sheet, Color("ed8751" if rollers else "294660") if heat else Color("fff9e7"))
        rail.draw_rect(sheet, ink, false, 2, true)
        for line in 4:
            var a := sheet.position + Vector2(12, 16 + line * 14)
            rail.draw_line(a, a + Vector2(100 if line < 3 else 52, 0), Color("b6d5db") if heat else ink, 3, true)
        var seal := sheet.end - Vector2(31, 27)
        if tool != Tool.ECHO or i >= 3 - seconds_before:
            var color := Color("b12d1c")
            if heat:
                color = Color("a3cdd8") if not rollers else ink
                if i == original_slot:
                    for r in range(29, 14, -2):
                        rail.draw_circle(seal, r, Color(1,.22,.02,.19))
                    color = Color("fff393")
            rail.draw_circle(seal, 16, color, false, 3, true)
            rail.draw_circle(seal, 11, color, false, 1.5, true)
            rail.draw_polyline(PackedVector2Array([seal+Vector2(-6,-5), seal+Vector2(0,6), seal+Vector2(6,-5)]), color, 3, true)
        if tool == Tool.ECHO and i == 3:
            for k in 3:
                var a := sheet.position + Vector2(12, 66 + k * 10)
                rail.draw_line(a, a + Vector2(105, -9), ink, 8, true)


func _send() -> void:
    if tool == Tool.HEAT and cursor != original_slot:
        _message("윤전기에서 나온 사본이다. 종이 전체에 열이 남았다." if cursor == (original_slot + 2) % 3 else "식은 종이다. 결재인의 열이 남지 않았다.")
        return
    if tool == Tool.ECHO and 3 - cursor != seconds_before:
        _message("아직 결재인이 찍히기 전이다." if 3 - cursor > seconds_before else "덧인쇄가 이미 결재인을 덮었다.")
        return
    _sending = true
    cue.emit(&"fit")
    if _motion and send_seconds > 0.:
        $Letter.position = $Papers.position + $Papers.get_child(cursor).position + Vector2(25, 4)
        $Letter.show()
        var flight := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
        flight.tween_property($Letter, "position", $Stamp.position, send_seconds)
        await flight.finished
    hide()
    sent.emit()
