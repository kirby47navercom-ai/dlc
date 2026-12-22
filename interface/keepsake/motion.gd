extends Node
## Keep text, hit targets and the HUD's logical state live while the paper settles.
@export_group("대화창과 오려 붙인 삽화")
@export_range(0.06, 0.40, 0.01, "suffix:s") var letter_time := 0.14
@export_range(0, 48, 1, "suffix:px") var rise := 18.0
## 두 인물이 필드에서 소품을 건넬 때만 대화지를 위쪽에 건다.
@export_range(112, 340, 1, "suffix:px") var exchange_y := 164.0
@export_range(0, 0.12, 0.01, "suffix:s") var portrait_delay := 0.04
@export_range(0, 7, 0.25, "suffix:°") var portrait_tilt := 3.5
@export_range(0.6, 4.0, 0.1, "suffix:s") var arrow_period := 1.2
@export_range(0.0, 6.0, 0.5, "suffix:px") var arrow_travel := 3.0
## 표정을 바꿀 때 종이 흉상의 무게중심만 기울인다. 같은 화자의 이름표는 계속 읽힌다.
@export var reaction_angles := PackedFloat32Array([-0.6, 1.4, -2.2, 3.6, -2.8, 2.6, -3.0, 1.2, -1.6])
@export var reaction_seconds := PackedFloat32Array([0.2, 0.16, 0.26, 0.12, 0.16, 0.14, 0.2, 0.42, 0.13])
@export_group("증거와 심문")
@export_range(0.08, 0.5, 0.01, "suffix:s") var unfold_time := 0.18
@export_range(0.88, 1, 0.01) var closed_scale := 0.94
@export_range(0, 4, 0.25, "suffix:°") var sheet_tilt := 1.5
@export_range(0.04, 0.28, 0.01, "suffix:s") var turn_time := 0.12
@export_range(0, 48, 1, "suffix:px") var page_travel := 22.0
@export_range(0.06, 0.28, 0.01, "suffix:s") var ring_time := 0.14
@export_group("현장 조작 안내")
@export_range(0.06, 0.35, 0.01, "suffix:s") var prompt_time := 0.14
@export_range(0.8, 1, 0.01) var prompt_scale := 0.91

@onready var _talk: Panel = $"../Screen/Talk"
@onready var _arrow: Label = $"../Screen/Talk/Arrow"
var _card: Panel
@onready var _shade: ColorRect = $"../Screen/Shade"
@onready var _prompt: Panel = $"../Screen/Prompt"
@onready var _pointer: TextureRect = $"../Screen/Prompt/Pointer"
@onready var _dial: Panel = $"../Screen/Duration"
@onready var _arrow_x := _arrow.position.x
@onready var _baseline := _talk.position.y
var _home: Vector2
var _photo: Array[Control] = []

var enabled := true
var _entry: Tween
var _extra_height := 0
var _cut: Tween
var _key: Tween
var _countdown: Tween
var _current: Control
var _starts := {}
var _clock := 0.0
var _closed_frame := -1
var _was_interview := false
var _prompt_up := false
var _dial_up := false


func bind_card(card: Panel) -> void:
    _card = card
    _home = card.position
    _photo = [card.get_node("Mat"), card.get_node("Item"), card.get_node("PortraitBase")]
    for item in _photo:
        _starts[item] = item.position


func _still(item: Control) -> void:
    item.scale = Vector2.ONE
    item.rotation = 0.0
    item.modulate.a = 1.0


func _reset_cut() -> void:
    if _cut:
        _cut.kill()
    if _current:
        _still(_current)
        _current = null
    _talk.get_node("Badge").scale = Vector2.ONE
    _talk.get_node("Speaker").modulate.a = 1.0


func stop() -> void:
    if _card and _card.visible:
        # Both campaign controllers clear and rebuild their current page in one input event.
        _closed_frame = Engine.get_process_frames()
        _was_interview = _card.get_node("PortraitBase").visible
    for tween in [_entry, _key, _countdown]:
        if tween:
            tween.kill()
    _reset_cut()
    for item in [_talk, _prompt, _dial, _pointer]:
        _still(item)
    if _card:
        _still(_card)
        for item in _photo:
            item.position = _starts[item]
        _card.position = _home
        _card.get_node("Seal").scale = Vector2.ONE
    _shade.modulate.a = 1.0
    _talk.position.y = _baseline
    _arrow.position.x = _arrow_x
    _prompt_up = false
    _dial_up = false
    _clock = 0.0


func _ease() -> Tween:
    return create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func reaction(pose: int,guest := false) -> void:
    var i := pose - 1
    if not enabled or i < 0 or i >= mini(reaction_angles.size(), reaction_seconds.size()):
        return
    _reset_cut()
    _current = _talk.get_node("Guest" if guest else "Detective")
    var duration := maxf(0.05, reaction_seconds[i])
    _cut = create_tween().set_trans(Tween.TRANS_SINE)
    _cut.tween_property(_current, "rotation_degrees", reaction_angles[i], duration * 0.45)
    if pose in [4, 5]:
        _cut.tween_property(_current, "rotation_degrees", -reaction_angles[i] * 0.33, duration * 0.6)
    _cut.tween_property(_current, "rotation_degrees", 0.0, duration)


func letter_height(extra: int) -> void:
    if extra == _extra_height:
        return
    _extra_height = extra
    if _entry and _entry.is_running():
        _entry.kill()
        _talk.modulate.a = 1.0


func speech(opening: bool, changed: bool, printed: bool, exchange := false) -> void:
    var y := _baseline if printed else 752.0
    _talk.get_node("Veil").visible = printed and not exchange
    if exchange:
        y = exchange_y
    else:
        y -= _extra_height
    if not enabled or (not opening and (not _entry or not _entry.is_running())):
        _talk.position.y = y
    if not enabled:
        return
    if opening:
        _entry = _ease()
        _talk.position.y = y + rise
        _talk.modulate.a = 0.0
        _entry.tween_property(_talk, "position:y", y, letter_time)
        _entry.tween_property(_talk, "modulate:a", 1.0, letter_time)
    if not (opening or changed):
        return
    _reset_cut()
    for name in [&"Owl", &"Guest", &"Detective"]:
        var piece: TextureRect = _talk.get_node(NodePath(name))
        if piece.visible:
            _current = piece
            break
    if not _current:
        return
    # Pivot the cutout on the tape. Changing lines never fades the whole letter.
    _cut = _ease()
    var angle := portrait_tilt if _current.name == &"Owl" else -portrait_tilt
    _current.rotation_degrees = angle
    _current.scale = Vector2.ONE * closed_scale
    _cut.tween_property(_current, "rotation_degrees", 0.0, letter_time).set_delay(portrait_delay)
    _cut.tween_property(_current, "scale", Vector2.ONE, letter_time).set_delay(portrait_delay)
    _cut.tween_property(_current, "modulate:a", 1.0, letter_time + portrait_delay).from(0.0)
    _cut.tween_property(_talk.get_node("Badge"), "scale:x", 1.0, letter_time).from(0.74)
    _cut.tween_property(_talk.get_node("Speaker"), "modulate:a", 1.0, letter_time).from(0.1)


func sheet(interview: bool) -> void:
    if not enabled:
        return
    if _closed_frame == Engine.get_process_frames() and _was_interview == interview:
        # The question can change while its photograph stays put.
        if not interview:
            _entry = _ease()
            _card.position.x = _home.x + page_travel
            _entry.tween_property(_card, "position", _home, turn_time)
        return
    _entry = _ease()
    _card.rotation_degrees = -sheet_tilt
    _card.scale = Vector2.ONE * closed_scale
    _card.modulate.a = 0.0
    _shade.modulate.a = 0.0
    _entry.tween_property(_shade, "modulate:a", 1.0, unfold_time)
    _entry.tween_property(_card, "modulate:a", 1.0, unfold_time)
    _entry.tween_property(_card, "rotation", 0.0, unfold_time)
    _entry.tween_property(_card, "scale", Vector2.ONE, unfold_time)
    var seal: TextureRect = _card.get_node("Seal")
    seal.scale = Vector2.ONE * 1.24
    _entry.tween_property(seal, "scale", Vector2.ONE, turn_time).set_delay(unfold_time * 0.5)
    if interview:
        for item in _photo:
            item.position.x = _starts[item].x - page_travel
            _entry.tween_property(item, "position", _starts[item], unfold_time).set_delay(portrait_delay)


func _caption(item: Control, active: Tween) -> Tween:
    if active:
        active.kill()
    _still(item)
    if not item.visible:
        return null
    var arrival := _ease()
    arrival.tween_property(item, "scale", Vector2.ONE, prompt_time).from(Vector2.ONE * prompt_scale)
    arrival.tween_property(item, "modulate:a", 1.0, prompt_time).from(0.0)
    return arrival


# Evaluate the final prompt once, after the object and rift checks have both run.
# They may hide and re-show the same key in one frame.
func _process(delta: float) -> void:
    if not enabled:
        return
    if _prompt.visible != _prompt_up:
        _prompt_up = _prompt.visible
        _prompt.pivot_offset = Vector2(_prompt.size.x * 0.5, _prompt.size.y)
        _key = _caption(_prompt, _key)
    if _dial.visible != _dial_up:
        _dial_up = _dial.visible
        _countdown = _caption(_dial, _countdown)
    if not _talk.visible and not _prompt_up:
        return
    _clock = fmod(_clock + delta, arrow_period)
    var wave := 0.5 - 0.5 * cos(TAU * _clock / arrow_period)
    if _talk.visible:
        _arrow.position.x = _arrow_x + wave * arrow_travel
    if _prompt_up:
        _pointer.scale.y = 1.0 + wave * arrow_travel / _pointer.size.y
