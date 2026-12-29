extends CanvasLayer

signal command(code: int)
signal evidence_picked(index: int)
signal question_picked(index: int)
signal line_started(scene: StringName, number: int)
const Typeset := preload("res://interface/language/typeset.gd")
const Pointer := preload("res://interface/keys/pointer.gd")
const Exhibit := preload("res://case/post/exhibit.gd")

@export var draft: StyleBoxFlat
@export var selected_slot: StyleBoxFlat
const INK := Color("422f26")
const COPPER := Color("843e29")
const PENCIL := Color("303030")
@export var sticker: ShaderMaterial
## 태그는 표정·거짓 증언 처리에 쓰고 이름표만 별도로 바꿀 수 있다.
@export var speaker_names := {"탐정": "노라", "부엉이": "오토"}
@export var name_paints := {
    "탐정": Color("f2ba54"), "부엉이": Color("c96141"), "마르코": Color("47767c"),
    "그레타": Color("905365"), "클라라": Color("507962"), "레오": Color("856044"),
    "토비": Color("48697c"), "베르너": Color("605884")
}
var _stickers: Dictionary[Texture2D, ShaderMaterial] = {}
var _chapter_motion: Tween
var _pick: Tween
@export var card_scene: PackedScene
@export var ring_scene: PackedScene
@export var exhibit_scene: PackedScene
@export var statement_scene: PackedScene
var statement: Panel
@export var readback_scene: PackedScene
@export var leather_sample: Texture2D
var _ring_instructions := ""
@export var argument_center := Vector2(1180, 905)
@export_range(0.06,0.35,0.005,"suffix:s") var pin_time := 0.16
var _match: Tween
var _choice := -1
var _is_direction := false
var _return_tip := ""
var _tutorial_notice := false
var _return_tutorial := false
var _save_notice := false
@export_range(1.5, 6.0, 0.1) var explanation_seconds := 2.8
@export_range(6.0, 20.0, 0.5, "suffix:자/s") var notice_pace := 10.0
var _closed_style: StyleBox
var _prompt_value := ""
var _prompt_anchor := Vector2.ZERO
@export var graphite: Material
@export var lens: ShaderMaterial
@export var terms: PackedStringArray
var _growth: RefCounted
var _art_ready := false
var _decorated := true
var _painted := true
var _styles := {}
var _original := {}
var _portraits: ShaderMaterial
var _sweep: Tween
var _unfold: Tween
var _speaker := ""
var _expression := 1
var _second_pose := 0
## 대본의 탐정@1~9 순서와 맞춘다. 태그가 없는 대본과 이전 저장도 그대로 읽는다.
@export var cast: Resource
var expressions: Array[Texture2D]:
    get: return cast.expressions
var _lie := false
var _spoken := ""
var _bag := false
var _body := ""
var _question_count := 0

@onready var cinema := $Screen/Cinema
@onready var insight := $Screen/Insight
@onready var motion := $PaperMotion
@onready var screen := $Screen
@onready var talk := $Screen/Talk
@onready var imprint := $Screen/Talk/Imprint
var _exhibit: Control
var _readback: Control
var exhibit: Control:
    get:
        if not _exhibit:
            _exhibit = exhibit_scene.instantiate()
            _exhibit.hide()
            screen.add_child(_exhibit)
            screen.move_child(_exhibit, talk.get_index())
        return _exhibit
var readback: Control:
    get:
        if not _readback:
            _readback = readback_scene.instantiate()
            talk.add_child(_readback)
        return _readback
var _card: Panel
var _ring: Control
var card: Panel:
    get:
        if not _card:
            _mount_card()
        return _card
var ring: Control:
    get:
        if not _ring:
            _mount_ring()
        return _ring
@onready var stamp := $Screen/Stamp
@onready var notice := $Screen/Notice
@onready var prompt := $Screen/Prompt
var detect_lies := false
var expressive := false
const OWL = preload("res://art/slices/owl.tres")
## 주민마다 기본 자세와 표정이 있는 자세의 흉상 영역을 따로 조정한다.
var FACES: Dictionary:
    get: return cast.guests
var wide_poses: Array[Texture2D]:
    get: return cast.wide_poses
@export var soft_edges: ShaderMaterial
var _soft_frames: Dictionary[Texture2D, Material] = {}
var _timer: Tween
var _over_notice := false
var _waiting_for_exit := false
var _lines := PackedStringArray()
var _scene := &""
var upper_dialogue := false
var picture_open := false
var _line_number := 0
var preferences: Node
var _letters: Tween
var _pace := 0
var _reading_size := 25
var _language := 0


func _ready() -> void:
    $Screen/Talk/Imprint/Skip.activated.connect(command.emit)
    for bar in [$Screen/Prompt/Input, $Screen/Notice/Input, $Screen/Duration/Scrub/Commands]:
        _bind_actions(bar)
    Pointer.bind_action(prompt, _primary_prompt)
    Pointer.enable(prompt,false)
    preferences = get_tree().get_first_node_in_group(&"player_preferences")
    if preferences:
        preferences.changed.connect(_apply_reading)
        preferences.keycaps_changed.connect(_refit_prompts)
        _apply_reading()
    for panel_node in [talk, notice, prompt]:
        _styles[panel_node] = panel_node.get_theme_stylebox("panel")
    for label in [$Screen/Talk/Speaker, $Screen/Talk/Body, $Screen/Talk/Guest, $Screen/Talk/Letter, $Screen/Talk/Veil]:
        _original[label] = label.get_rect()
    insight.finished.connect(_read_after_cut)
    $ExpressionCue.timeout.connect(_react_to_line)
    $Screen/Talk/Detective.material = _cutout($Screen/Talk/Detective.texture)
    $Screen/Talk/Owl.material = _cutout($Screen/Talk/Owl.texture)
    clear()


func _bind_actions(bar: Control) -> void:
    for action in bar.get_children():
        action.clickable = true
        action.activated.connect(command.emit)


# The field uses the prompt and speech immediately. Mount each evidence
# page once, in its original drawing order, only when it is first opened.
func _mount_card() -> void:
    _card = card_scene.instantiate()
    _card.hide()
    screen.add_child(_card)
    screen.move_child(_card, _ring.get_index() if _ring else $Screen/Matched.get_index())
    motion.bind_card(_card)
    _bind_actions($Screen/Card/Actions)
    $Screen/Card/Body.gui_input.connect(_question_input)
    _styles[_card] = _card.get_theme_stylebox("panel")
    if not _decorated:
        _card.add_theme_stylebox_override("panel", draft)
    for label in [$Screen/Card/Category, $Screen/Card/Body, $Screen/Card/Title, $Screen/Card/Item]:
        _original[label] = label.get_rect()
    _portraits = $Screen/Card/Item.material
    for pose in wide_poses:
        if pose is AtlasTexture:
            var crop := pose as AtlasTexture
            var span := Vector2(crop.region.position.x, crop.region.end.x) / crop.atlas.get_width()
            var edge := soft_edges.duplicate() as ShaderMaterial
            edge.set_shader_parameter("span", span)
            _soft_frames[pose] = edge
    _paint_card()


func _mount_ring() -> void:
    _ring = ring_scene.instantiate()
    _ring.hide()
    screen.add_child(_ring)
    screen.move_child(_ring, $Screen/Matched.get_index())
    _bind_actions($Screen/Ring/Instruction)
    _ring_instructions = $Screen/Ring/Instruction/Apply.caption
    _closed_style = $Screen/Ring/Slot0.get_theme_stylebox("panel")
    for i in 4:
        Pointer.bind_action(_ring.get_node("Slot%d" % i), evidence_picked.emit.bind(i))
    _paint_ring()


func _primary_prompt() -> void:
    var first := $Screen/Prompt/Input/First
    if first.is_visible_in_tree() and first.clickable:
        command.emit(first.get_node("Caps/First").keycode())


func _question_input(event: InputEvent) -> void:
    if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
        return
    var body: RichTextLabel = $Screen/Card/Body
    if _question_count < 2 or body.get_paragraph_count() < 3:
        return
    # A wrapped line still belongs to one paragraph. The two-choice card has
    # a blank separator, the three-choice evidence card uses every paragraph.
    var y: float = event.position.y - maxf(0.0, (body.size.y - body.get_content_height()) * 0.5)
    var index := 0
    if _question_count == 2:
        index = int(y >= (body.get_paragraph_offset(1) + body.get_paragraph_offset(2)) * 0.5)
    else:
        for i in range(1, _question_count):
            if y >= body.get_paragraph_offset(i):
                index = i
    body.accept_event()
    question_picked.emit(index)


func _cutout(pose: Texture2D) -> Material:
    if not _stickers.has(pose):
        _stickers[pose] = cast.sticker_for(pose, sticker, _painted)
    return _stickers[pose]


func _has(id: String) -> bool:
    return _growth != null and _growth.has(id)


func apply_growth(state: RefCounted) -> void:
    _growth = state
    _apply_reading()
    _apply_art(state)


func _apply_reading() -> void:
    if _tutorial_notice and notice.visible and preferences and not preferences.values.tutorial:
        # Settings can change while the field and its timer are paused. Keep
        # the real objective if a locked-key explanation was covering it.
        var prior := _return_tip if not _return_tutorial else ""
        dismiss_hint()
        if not prior.is_empty() and not prompt.visible:
            hint(prior, 3.0, true)
    var state := _growth
    var animate: bool = (state == null or _has("UI_GUIDE")) and (not preferences or not preferences.values.motion)
    if motion.enabled != animate:
        motion.stop()
        if talk.visible:
            motion.speech(false, false, _decorated, upper_dialogue)
    motion.enabled = animate
    var next_pace: int = preferences.LETTERS[preferences.values.pace] if preferences else 0
    if _pace != next_pace:
        finish_line()
        _pace = next_pace
    var points: int = preferences.POINTS[preferences.values.type_size] if preferences else 25
    var language: int = preferences.values.locale if preferences else 0
    if points != _reading_size or language != _language:
        _reading_size = points
        _language = language
        _refit_prompts()
        if card.visible:
            _fit_card()
        if talk.visible and not _spoken.is_empty():
            _speech()
            motion.speech(false, false, _decorated, upper_dialogue)


func _paint_actions(bar: Control) -> void:
    for action in bar.get_children():
        for cap in action.get_node("Caps").get_children():
            cap.material = null if _painted else graphite
        action.get_node("Caption").material = null if _painted else graphite


func _paint_card() -> void:
    for item in [_card, $Screen/Card/Mat, $Screen/Card/Seal]:
        item.material = null if _painted else graphite
    _paint_actions($Screen/Card/Actions)
    _portraits.set_shader_parameter("painted",_painted)
    for edge in _soft_frames.values():
        edge.set_shader_parameter("painted",_painted)


func _paint_ring() -> void:
    for item in [$Screen/Ring/Dial, $Screen/Ring/RingKeys]:
        item.material = null if _painted else graphite
    _paint_actions($Screen/Ring/Instruction)
    for i in 4:
        var slot := _ring.get_node("Slot%d" % i)
        slot.material = null if _painted else graphite
        slot.get_node("Tack").material = null if _painted else graphite
        slot.get_node("Icon").material.set_shader_parameter("painted",_painted)


func _apply_art(state: RefCounted) -> void:
    # The same HUD survives district changes. Reassigning even the same
    # font and panel overrides invalidates the text layout in every child.
    var painted := state == null or _has("GFX_01")
    var decorated := state == null or _has("UI_GUIDE") or _has("GFX_03") or _has("SYS_INTER")
    if not _art_ready or painted != _painted:
        _painted = painted
        _paint_hud()
    if not _art_ready or decorated != _decorated:
        _decorated = decorated
        _frame_hud()
    _art_ready = true
    # Individual unlocks can change a visible line without changing paper.
    detect_lies = _has("UI_BOARD")
    expressive = state == null or _has("GFX_03")
    $Screen/Talk/Wash.visible = expressive
    $Screen/Talk/Tape.visible = _decorated and (state == null or _has("GFX_02"))
    _prompt_value = ""
    if talk.visible:
        _speech()
        motion.speech(false, false, _decorated, upper_dialogue)
    if _card and _card.visible:
        _paper()


func _paint_hud() -> void:
    for material in _stickers.values():
        material.set_shader_parameter("painted", _painted)
    for art in [talk, notice, prompt, $Screen/Talk/Badge, $Screen/Talk/Letter,
            $Screen/Talk/Return, $Screen/Prompt/Pointer]:
        art.material = null if _painted else graphite
    _paint_actions($Screen/Prompt/Input)
    _paint_actions($Screen/Notice/Input)
    if _card:
        _paint_card()
    if _ring:
        _paint_ring()


func _frame_hud() -> void:
    for box in _styles:
        box.add_theme_stylebox_override("panel", _styles[box] if _decorated else draft)
    $Screen/Talk/Letter.visible = _decorated
    $Screen/Talk/Veil.visible = _decorated
    $Screen/Talk/Draft.visible = not _decorated
    $Screen/Talk/Badge.visible = _decorated
    $Screen/Talk/Return.position = Vector2(1137,84) if _decorated else Vector2(1124,65)
    $Screen/Talk/Imprint/Skip.position.y = 37 if _decorated else 7
    $Screen/Talk/Arrow.visible = _decorated
    $Screen/Notice/Line.add_theme_color_override("font_color", INK if _decorated else PENCIL)
    $Screen/Prompt/Line.add_theme_color_override("font_color", INK if _decorated else PENCIL)
    $Screen/Talk/Next.add_theme_color_override("font_color", COPPER if _decorated else PENCIL)
    $Screen/Talk/Body.add_theme_color_override("default_color", INK if _decorated else PENCIL)
    $Screen/Prompt/Pointer.visible = _decorated
    _room($Screen/Talk/Speaker, _decorated)
    _room($Screen/Talk/Body, _decorated)
    $Screen/Talk/Speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if _decorated else HORIZONTAL_ALIGNMENT_LEFT
    talk.size.y = 178 if _decorated else 138
    $Screen/Talk/Speaker.position.y = 10 if _decorated else 2
    $Screen/Talk/Speaker.size.y = 52 if _decorated else 42
    $Screen/Talk/Speaker.add_theme_font_size_override("font_size",30 if _decorated else 24)
    $Screen/Talk/Body.position.y = 60 if _decorated else 44
    $Screen/Talk/Body.size.y = 99 if _decorated else 87
    $Screen/Talk/Next.position = Vector2(1189, 77) if _decorated else Vector2(1178, 58)
    $Screen/Talk/Next.size.x = 70 if _decorated else 83
    $Screen/Talk/Next.add_theme_font_size_override("font_size", 34 if _decorated else 27)


func _room(label: Control, with_picture: bool) -> void:
    var area: Rect2 = _original[label]
    label.position.x = area.position.x if with_picture else 38.0
    label.size.x = area.end.x - label.position.x


func _portrait_id() -> int:
    if _speaker in FACES:
        return _expression if expressive else 1
    if expressive or (_growth and _growth.rank() >= 6):
        return _expression
    # 인쇄 기능만 돌아온 상태. 웃거나 우는 섬세한 표정은 6레벨 또는 표정 복원 때 되찾는다.
    return _expression if _expression in [1, 2, 3, 4, 9] else 1


func _change_drawing() -> void:
    if _speaker in FACES:
        var guest: TextureRect = $Screen/Talk/Guest
        var poses: Array = FACES[_speaker]
        guest.texture = poses[clampi(_portrait_id()-1,0,poses.size()-1)]
        guest.material = _cutout(guest.texture)
        return
    var face: TextureRect = $Screen/Talk/Detective
    if face.visible and not expressions.is_empty():
        face.texture = expressions[clampi(_portrait_id() - 1, 0, expressions.size() - 1)]
        face.material = _cutout(face.texture)


func _react_to_line() -> void:
    if not talk.visible or not _decorated or _second_pose <= 0:
        return
    var previous := _portrait_id()
    _expression = _second_pose
    _second_pose = 0
    if previous != _portrait_id() and not cinema.visible:
        _change_drawing()
        motion.reaction(_portrait_id(),_speaker in FACES)


func _speech() -> void:
    var owl := _speaker == "부엉이"
    var guest := FACES.has(_speaker)
    var alert := _lie and (_has("UI_BOARD") if _growth else detect_lies)
    var picture: bool = _decorated and not cinema.visible
    $Screen/Talk/Owl.visible = picture and owl
    $Screen/Talk/Owl.answer(_growth)
    $Screen/Talk/Guest.visible = picture and guest
    var face: TextureRect = $Screen/Talk/Detective
    face.visible = picture and not (owl or guest)
    $Screen/Talk/Wash.visible = picture and expressive
    $Screen/Talk/Tape.visible = picture and (not _growth or _has("GFX_02"))
    _change_drawing()
    $Screen/Talk/Speaker.text = speaker_names.get(_speaker, _speaker)
    $Screen/Talk/Badge.modulate = name_paints.get(_speaker, name_paints["탐정"])
    var name_ink := INK if _speaker == "탐정" else Color("fffdf2")
    $Screen/Talk/Speaker.add_theme_color_override("font_color", name_ink if _decorated else PENCIL)
    var next := "계속" if _lines.size() else "닫기"
    $Screen/Talk/Next.text = next
    fit($Screen/Talk/Next, 70 if _decorated else 83, 34 if _decorated else 27)
    var body: RichTextLabel = $Screen/Talk/Body
    finish_line()
    body.material = null
    body.add_theme_font_size_override("normal_font_size", _reading_size)
    body.add_theme_font_size_override("bold_font_size", _reading_size)
    var phrasing := _dialogue_lines(body, tr(_spoken))
    phrasing = imprint.read(_speaker,_spoken,phrasing,$Screen/Talk/Guest,_lie,not _lines.is_empty())
    readback.refresh($Screen/Talk/Imprint/Skip)
    var highlight := "#98251b" if _decorated else "#303030"
    if alert and imprint.active=="toby":
        body.text="[color="+highlight+"]"+phrasing+"[/color]"
    else:
        body.text = "[color=" + highlight + "][u]" + phrasing + "[/u][/color]" if alert else phrasing
    _fit_letter(body)


func _fit_letter(body: RichTextLabel) -> void:
    # The same line may take a different number of rows in English, at a
    # larger size, or before the portrait and decorated paper return.
    var available := 99 if _decorated else 87
    var extra := maxi(0,body.get_content_height() + 4 - available)
    body.size.y = available + extra
    talk.size.y = (178 if _decorated else 138) + extra
    for paper in [$Screen/Talk/Veil, $Screen/Talk/Letter]:
        paper.size.y = _original[paper].size.y + extra
    $Screen/Talk/Draft.size.y = 138 + extra
    $Screen/Talk/Draft/Grid.size.y = 134 + extra
    motion.letter_height(extra)


# Korean autowrap may leave only a syllable or punctuation on line two.
# Prefer a sentence break, then the most balanced space that fits both lines.
func _dialogue_lines(body: RichTextLabel, words: String) -> String:
    var font := body.get_theme_font("normal_font")
    var size := body.get_theme_font_size("normal_font_size")
    var room := body.size.x - 5.0
    if font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= room:
        return words
    var best := INF
    var split := -1
    for i in range(1, words.length()-1):
        if words[i] != " ":
            continue
        var left := font.get_string_size(words.left(i), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
        var right := font.get_string_size(words.substr(i+1), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
        if maxf(left, right) > room:
            continue
        var weight := absf(left - right)
        if words[i-1] in [".", "?", "!"]:
            weight *= 0.5
        if weight < best:
            split = i
            best = weight
    return words if split < 0 else words.left(split) + "\n" + words.substr(split+1)


func _fit_card() -> void:
    # Keep the paragraph offsets used by mouse picking in sync with both
    # font weights. A long translated question can wrap within a single row.
    Typeset.reading_note($Screen/Card/Body, Typeset.step(self), 4)


func _paper() -> void:
    var reading := _bag and _has("UI_LENS")
    var printed := _decorated or _has("UI_LENS")
    $Screen/Card/Draft.visible = not printed
    card.add_theme_stylebox_override("panel", _styles[card] if printed else draft)
    for item in [$Screen/Card/Seal, $Screen/Card/Foot, $Screen/Card/Rule]:
        item.visible = printed
    $Screen/Card/Body.add_theme_color_override("default_color", INK if printed else PENCIL)
    $Screen/Card/Title.add_theme_color_override("font_color", INK if printed else PENCIL)
    $Screen/Card/Category.add_theme_color_override("font_color", COPPER if printed else PENCIL)
    $Screen/Card/Keys.add_theme_color_override("font_color", INK if printed else PENCIL)
    _action_keys(printed)
    var image := $Screen/Card/Item
    image.visible = printed and image.texture != null
    $Screen/Card/Mat.visible = image.visible
    _room($Screen/Card/Category, image.visible)
    $Screen/Card/PortraitBase.visible = image.visible and "심문" in $Screen/Card/Category.text
    _room($Screen/Card/Title, image.visible)
    _room($Screen/Card/Body, image.visible)
    var highlight := reading and _has("ACH_READ")
    var note := _body
    if highlight:
        for term in terms:
            if not term.is_empty():
                note = note.replace(term, "[color=#9c2e1b][b]" + term + "[/b][/color]")
    $Screen/Card/Body.material = null
    $Screen/Card/Body.text = note
    _fit_card()
    image.material = lens if reading else _soft_frames.get(image.texture, _portraits)
    if reading and image.texture:
        var region := Rect2(0, 0, 1, 1)
        if image.texture is AtlasTexture:
            var atlas := image.texture as AtlasTexture
            var size := atlas.atlas.get_size()
            region = Rect2(atlas.region.position / size, atlas.region.size / size)
        lens.set_shader_parameter("region", Vector4(region.position.x, region.position.y, region.size.x, region.size.y))
        lens.set_shader_parameter("brass", _painted)
        lens.set_shader_parameter("leather", image.texture == leather_sample)
        lens.set_shader_parameter("center", Vector2(0.32, 0.52))
        if _sweep:
            _sweep.kill()
        _sweep = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
        _sweep.tween_property(lens, "shader_parameter/center", Vector2(0.63, 0.47), 0.52)


func _action_keys(printed: bool) -> void:
    var row := $Screen/Card/Actions
    var raw: Label = $Screen/Card/Keys
    row.display(raw.text, 21 if printed else 20, int(row.size.x))
    raw.visible = not row.visible


func _leave_notice() -> void:
    _over_notice = false
    if _waiting_for_exit:
        _waiting_for_exit = false
        if _timer and _timer.is_valid() and not insight.visible:
            _timer.play()


func _notification(what: int) -> void:
    if _over_notice and what in [NOTIFICATION_WM_MOUSE_EXIT, NOTIFICATION_APPLICATION_FOCUS_OUT]:
        _leave_notice()


func _input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and notice.visible:
        if notice.get_global_rect().has_point(event.position):
            _over_notice = true
        elif _over_notice:
            _leave_notice()
    elif _over_notice and event is InputEventKey and event.pressed:
        _leave_notice()
    if _card and _card.visible and _bag and _has("UI_LENS") and event is InputEventMouseMotion:
        var image := $Screen/Card/Item
        var local: Vector2 = image.get_local_mouse_position()
        if Rect2(Vector2.ZERO, image.size).has_point(local):
            if _sweep:
                _sweep.kill()
            var center: Vector2 = (local / image.size).clamp(Vector2.ONE * 0.30, Vector2.ONE * 0.70)
            lens.set_shader_parameter("center", center)


func exhibit_open() -> bool:
    return _exhibit != null and _exhibit.visible


func _clear_dialogue_art() -> void:
    if _readback:
        _readback.reset()
    if _exhibit:
        _exhibit.cancel()
    cinema.cancel()


func clear() -> void:
    finish_line()
    _clear_dialogue_art()
    imprint.reset()
    _scene = &""
    _line_number = 0
    upper_dialogue = false
    insight.cancel()
    $Fit.stop()
    stamp.reset()
    $ExpressionCue.stop()
    _second_pose = 0
    $Screen/Shade.modulate.a = 1.0
    motion.stop()
    for effect in [_sweep, _unfold, _pick, _chapter_motion, _timer, _match]:
        if effect:
            effect.kill()
    _choice = -1
    _bag = false
    $Screen/Prompt/Hold.hide()
    _prompt_value = ""
    _is_direction = false
    if statement:
        statement.put_away()
    if _ring:
        $Screen/Ring/Instruction/Apply.caption = _ring_instructions
        _ring.scale = Vector2.ONE
        _ring.modulate = Color.WHITE
    for layer in screen.get_children():
        layer.hide()
    _lines.clear()


func save_status(slot: Node) -> void:
    if slot.save_blocked:
        save_warning()
    elif slot.restored_from_backup:
        hint("직전 백업에서 조사 기록을 복원했다.", 3.0)
        _save_notice = true
    elif not slot.invalid_path.is_empty():
        hint("손상된 기록을 따로 보관했다. 복원할 백업이 없다.", 4.2)
        _save_notice = true


func save_warning() -> void:
    hint("기록을 저장할 수 없다. 게임 버전과 저장 폴더를 확인해야 한다.", 4.0)
    _save_notice = true


func chapter(number: int, title: String, region: String) -> void:
    if _chapter_motion:
        _chapter_motion.kill()
    var sheet := $Screen/Chapter
    sheet.get_node("Index").write("%d화    /    %s" % [number,region])
    sheet.get_node("Title").write(title)
    sheet.show()
    sheet.modulate.a = 1
    sheet.position.x = 0
    _chapter_motion = create_tween()
    if motion.enabled:
        _chapter_motion.tween_property(sheet, "position:x", 0, 0.34).from(-128.0).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    _chapter_motion.tween_interval(2.7)
    if motion.enabled:
        _chapter_motion.tween_property(sheet, "modulate:a", 0, 0.28)
    _chapter_motion.tween_callback(sheet.hide)


func fit(label: Label, width: float, size: int) -> float:
    var font := label.get_theme_font("font")
    var copy := tr(label.text)
    var extent := font.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
    if extent > width:
        size = maxi(16,floori(size * width / extent))
        extent = font.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
    label.add_theme_font_size_override("font_size", size)
    return ceilf(extent)


func dismiss_hint(only_if_ending := "") -> void:
    if only_if_ending and not $Screen/Notice/Line.text.ends_with(only_if_ending):
        return
    if _timer:
        _timer.kill()
    notice.hide()
    _is_direction = false
    _tutorial_notice = false
    _return_tip = ""


func lesson(line: String, duration: float, direction := false) -> void:
    if line.strip_edges().is_empty() or (preferences and not preferences.values.tutorial):
        return
    hint(line, duration, direction)
    _tutorial_notice = true


func explain(line: String) -> void:
    if line.is_empty() or (preferences and not preferences.values.tutorial):
        return
    var current: String = $Screen/Notice/Line.text
    if notice.visible and (_save_notice or current == line):
        return
    var prior := (current if _is_direction else _return_tip) if notice.visible else ""
    var prior_tutorial := _tutorial_notice if _is_direction else _return_tutorial
    lesson(line, explanation_seconds)
    # Replacing or dismissing this notice kills the callback too. A direction
    # from the previous location must never reappear over a new prompt.
    if not prior.is_empty():
        _return_tip = prior
        _return_tutorial = prior_tutorial
        _timer.tween_callback(_resume_tip)


func _resume_tip() -> void:
    if not prompt.visible:
        if _return_tutorial:
            lesson(_return_tip, 3.0, true)
        else:
            hint(_return_tip, 3.0, true)


func _refit_prompts() -> void:
    # The text and keycaps can change while the street is paused. Keep the
    # original timer, progress and world anchor when the paper changes size.
    if notice.visible:
        _layout_notice()
    if prompt.visible and not _prompt_value.is_empty():
        _layout_prompt()
        _place_prompt()
    elif not prompt.visible:
        _prompt_value = ""


func _larger() -> int:
    return 3*int(preferences.values.type_size) if preferences else 0


func _layout_notice() -> void:
    var label: Label = $Screen/Notice/Line
    var row := $Screen/Notice/Input
    var point := 22 + _larger()
    var span: float = row.display(label.text,point,1420)
    label.visible = not row.visible
    var width := clampf((span if row.visible else fit(label, 1420, point)) + 65, 182.0, 1510.0)
    row.size.x = width - 54
    label.size.x = width - 52
    notice.size.x = width
    notice.position.x = roundf((1600.0 - width) * .5)


func _before_notice_fade() -> void:
    # Wait at full opacity, never halfway through the entrance or fade.
    # Only movement over this specific notice counts, so a stationary cursor
    # cannot pin the next message that appears at the same position.
    if _over_notice and notice.visible:
        _waiting_for_exit = true
        _timer.pause()


func hint(line: String, duration := 2.6, direction := false, next_goal := "") -> void:
    if line.strip_edges().is_empty():
        return
    if _timer:
        _timer.kill()
    _is_direction = direction
    _over_notice = false
    _waiting_for_exit = false
    _return_tip = next_goal
    _tutorial_notice = false
    _return_tutorial = false
    _save_notice = false
    $Screen/Notice/Line.text = line.strip_edges()
    _layout_notice()
    # Long lines stay up for a reader's pace, like the reward receipts.
    var letters := tr($Screen/Notice/Line.text).replace(" ","").length()
    var pace := notice_pace * (1.8 if TranslationServer.get_locale().begins_with("en") else 1.0)
    duration = maxf(duration,minf(letters/pace,7.0))
    notice.position.y = 37
    notice.show()
    notice.modulate.a = 1.0
    _timer = create_tween()
    if motion.enabled:
        _timer.tween_property(notice, "position:y", 37, motion.prompt_time).from(23.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
        _timer.parallel().tween_property(notice, "modulate:a", 1.0, motion.prompt_time).from(0.0)
    _timer.tween_interval(duration)
    _timer.tween_callback(_before_notice_fade)
    if motion.enabled:
        _timer.tween_property(notice, "modulate:a", 0.0, 0.10)
    _timer.tween_callback(notice.hide)
    if not next_goal.is_empty():
        _timer.tween_callback(_resume_tip)
    if insight.visible:
        _timer.pause()


func nearby(line: String, anchor: Vector2) -> void:
    prompt.visible = not line.is_empty() and not (talk.visible or (_card and _card.visible) or (_ring and _ring.visible))
    if not prompt.visible:
        return
    if _is_direction:
        notice.hide()
        _is_direction = false
    _prompt_anchor = anchor
    if _prompt_value != line:
        _prompt_value = line
        _layout_prompt()
    _place_prompt()


func _layout_prompt() -> void:
    var label: Label = $Screen/Prompt/Line
    var row := $Screen/Prompt/Input
    var hold := $Screen/Prompt/Hold
    var progress: float = hold.size.x / maxf(1.0, prompt.size.x - 34) if hold.visible else 0.0
    var point := 21 + _larger()
    var span: float = row.display(_prompt_value,point,800)
    # Only a single action owns the paper around it. Otherwise the disabled
    # wire hint beside Inspect would fall through to the Inspect button.
    Pointer.enable(prompt, row.visible and row.get_child(0).clickable and not row.get_child(1).visible)
    label.visible = not row.visible
    label.text = _prompt_value
    label.position.x = 23
    label.size.x = fit(label,800,point) + 4
    row.size.x = span
    prompt.size.x = span + 36 if row.visible else label.size.x + 46
    $Screen/Prompt/Pointer.position.x = (prompt.size.x - 24) * .5
    if hold.visible:
        hold_progress(progress)


func _place_prompt() -> void:
    prompt.position = Vector2(clampf(_prompt_anchor.x - prompt.size.x / 2, 20, 1580 - prompt.size.x),
            clampf(_prompt_anchor.y - 69, 114, 698)).round()


func hold_progress(ratio: float) -> void:
    $Screen/Prompt/Hold.visible = ratio > 0 and prompt.visible
    if ratio > 0:
        $Screen/Prompt/Hold.size.x = (prompt.size.x - 34) * clampf(ratio,0,1)


func duration(action: String, left: float, total: float, rewind := false, stopped := false) -> void:
    var dial := $Screen/Duration
    dial.visible = left > 0.0 and (not notice.visible or stopped)
    var scrub := $Screen/Duration/Scrub
    if scrub.visible != rewind or $Screen/Duration/Scrub/Commands/Turn.visible != stopped:
        scrub.visible = rewind
        $Screen/Duration/Scrub/Commands/Turn.visible = stopped
        $Screen/Duration/Scrub/Commands/Pause.caption = "재생" if stopped else "멈추기"
        scrub.offset_left = -390 if stopped else -190
    if dial.visible:
        var remaining := "%s   %.1f초" % [action, left]
        if $Screen/Duration/Time.text != remaining:
            $Screen/Duration/Time.write(remaining)
        $Screen/Duration/Remaining.size.x = 168 * clampf(left / total, 0, 1)


func say(text: String, _elevated := false, deduction := false, scene := &"") -> void:
    clear()
    _scene = scene
    imprint.bind(_growth,text)
    _lines = text.split("\n", false)
    if deduction:
        insight.play(_growth)
        if insight.visible:
            return
    advance()


func match_piece(choice: int) -> void:
    # 남은 두 단서의 성공 효과에는 방금 놓은 그림과 핀을 그대로 쓴다.
    var source: Panel = ring.get_node("Slot%d" % choice)
    var piece := $Screen/Matched as Panel
    var art: TextureRect = source.get_node("Icon")
    $Screen/Matched/Icon.texture = art.texture
    $Screen/Matched/Icon.material = art.material
    $Screen/Matched/Icon.texture_filter = art.texture_filter
    $Screen/Matched/Tack.material = source.get_node("Tack").material
    piece.material = source.material
    var target: Vector2 = ring.position + ring.size * 0.5 - piece.pivot_offset
    piece.modulate.a = 1.0
    piece.position = target
    piece.scale = Vector2.ONE
    piece.rotation = source.rotation
    piece.show()
    _match = create_tween()
    if motion.enabled:
        _match.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
        _match.tween_property(piece,"position",target,pin_time).from(ring.position + source.position)
        _match.parallel().tween_property(piece,"scale",Vector2.ONE,pin_time).from(source.scale)
        _match.tween_interval(0.16)
        _match.tween_property(piece,"modulate:a",0.0,0.12)
        _match.parallel().tween_property(piece,"position:y",target.y+12.0,0.12)
    else:
        _match.tween_interval(0.38)
    _match.tween_callback(piece.hide)
    $Fit.play()


func _read_after_cut() -> void:
    if _timer and _timer.is_valid() and not _waiting_for_exit:
        _timer.play()
    advance()


# A press during printing finishes this line only. The actor, reel and next
# line all wait for a second press, including dialogue with an owl duet.
func finish_line() -> bool:
    var body: RichTextLabel = $Screen/Talk/Body
    var printing := _letters and _letters.is_valid() and body.visible_ratio < 1.0
    if _letters:
        _letters.kill()
        _letters = null
    body.visible_characters = -1
    return printing


func dialogue_input(event: InputEvent) -> bool:
    return talk.visible and not insight.visible and readback.handle(event, $Screen/Talk/Imprint/Skip)


func skip_read(key: int) -> bool:
    if key!=KEY_SHIFT or not talk.visible or insight.visible or not imprint.may_skip():
        return false
    finish_line()
    _lines.clear()
    return true


func advance() -> bool:
    if insight.visible:
        insight.finish()
        return true
    $ExpressionCue.stop()
    _second_pose = 0
    if _lines.is_empty():
        imprint.finish()
        _clear_dialogue_art()
        talk.hide()
        return false
    if talk.visible and (_growth == null or _has("UI_GUIDE")):
        var body: RichTextLabel = $Screen/Talk/Body
        if body.visible_ratio >= 1.0:
            readback.remember($Screen/Talk/Speaker.text, _spoken, body.get_parsed_text())
    var line := _lines[0].split("|", true, 1)
    _lines.remove_at(0)
    _lie = line[0].begins_with("!")
    var previous := _speaker
    var last_pose := _portrait_id()
    var who := line[0].trim_prefix("!")
    _speaker = who.get_slice("@", 0)
    var guest := _speaker in FACES
    _expression = 2 if guest else 1
    if (guest or _speaker == "탐정") and "@" in who:
        var capacity: int = FACES[_speaker].size() if guest else expressions.size()
        # 탐정@1>3/650 은 미소로 시작하고 650ms 뒤 의심으로 바꾼다.
        var beat := who.get_slice("@",1)
        _expression = clampi(beat.get_slice(">",0).to_int(),1,maxi(capacity,1))
        if ">" in beat and "/" in beat and _decorated:
            _second_pose = beat.get_slice(">",1).get_slice("/",0).to_int()
            var wait := beat.get_slice("/",1).to_int()
            if _second_pose in range(1,capacity+1) and wait > 0:
                $ExpressionCue.start(0.001*wait)
    _spoken = line[-1]
    _line_number += 1
    upper_dialogue = _scene == &"exchange" or (_scene in [&"dome",&"backstage"] and _speaker == "베르너" and not picture_open)
    line_started.emit(_scene, _line_number)
    var shot := Exhibit.shot_for(_scene, _line_number)
    if shot != (_exhibit.shot if _exhibit else Exhibit.Shot.NONE):
        exhibit.present(shot, _growth)
    cinema.line(_scene, _line_number, _growth)
    if exhibit_open():
        $Screen/Chapter.hide()
    _speech()
    if _pace > 0:
        var body: RichTextLabel = $Screen/Talk/Body
        var count := body.get_total_character_count()
        if count > 1:
            body.visible_characters = 1
            _letters = create_tween()
            _letters.tween_property(body, "visible_characters", count, float(count - 1) / _pace)
    var pose := _portrait_id()
    motion.speech(not talk.visible, previous != _speaker, _decorated, upper_dialogue)
    if _decorated and talk.visible and not cinema.visible and previous == _speaker and last_pose != pose:
        motion.reaction(pose,guest)
    talk.show()
    return true


func panel(category: String, title: String, text: String, controls: String, icon: Texture2D, question_count := 0) -> void:
    clear()
    _question_count = question_count
    $Screen/Shade.show()
    card.get_node("Category").text = category.replace("            ", "    ")
    card.get_node("Title").text = title
    _bag = "단서 가방" in category and icon != OWL
    _body = text
    Pointer.enable($Screen/Card/Body, "심문" in category)
    if _bag and _has("UI_LENS") and not "업적" in controls:
        controls += "       B   업적"
    $Screen/Card/Keys.text = controls
    fit($Screen/Card/Keys, 922, 21)
    fit($Screen/Card/Title, 656, 38)
    fit($Screen/Card/Category, 521, 35)
    card.get_node("Item").texture = icon
    _paper()
    motion.sheet("심문" in category and _has("SYS_INTER"))
    card.show()


func compare_statement(episode: Node) -> void:
    if not statement:
        statement = statement_scene.instantiate()
        screen.add_child(statement)
        screen.move_child(statement,ring.get_index())
    statement.present(episode,ring,motion.enabled)


func present_evidence(index: int, title: String) -> void:
    if statement and statement.visible:
        statement.inspect(index)
        select(index, title, statement.pinboard())
    else:
        select(index, title, argument_center)
        $Screen/Shade.hide()
    $Screen/Ring/Instruction/Apply.caption = "대조"


func select(index: int, text: String, anchor: Vector2) -> void:
    prompt.hide()
    notice.hide()
    $Screen/Shade.show()
    if not ring.visible and _has("UI_RING") and motion.enabled:
        ring.scale = Vector2.ONE * 0.60
        ring.modulate.a = 0.12
        _unfold = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
        _unfold.tween_property(ring, "scale", Vector2.ONE, motion.ring_time)
        _unfold.tween_property(ring, "modulate:a", 1.0, motion.ring_time)
        _unfold.tween_property($Screen/Shade, "modulate:a", 1.0, motion.ring_time).from(0.0)
    ring.show()
    if statement and statement.visible:
        ring.position = anchor-ring.pivot_offset
    else:
        ring.position.x = clampf(anchor.x - 220, 98, 1060)
        ring.position.y = clampf(anchor.y - 676, 57, 304)
    ring.get_node("Name").write(text)
    if index == _choice:
        return
    if _pick:
        _pick.kill()
    var changing: bool = motion.enabled and _choice >= 0
    if changing:
        _pick = create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    _choice = index
    for i in 4:
        var slot := ring.get_node("Slot%d" % i)
        slot.add_theme_stylebox_override("panel", selected_slot if i == index else _closed_style)
        slot.modulate = Color.WHITE if i == index else Color(.83,.82,.75,1)
        var zoom := Vector2.ONE * (1.18 if i == index else 0.86)
        if changing:
            _pick.tween_property(slot, "scale", zoom, motion.turn_time)
        else:
            slot.scale = zoom


func stamp_in() -> float:
    clear()
    $Screen/Shade.show()
    return stamp.drop()


func stamp_hit() -> void:
    stamp.impact()
    _unfold = create_tween()
    _unfold.tween_property($Screen/Shade,"modulate:a",0.0,0.34).from(1.0).set_delay(0.33)
    _unfold.tween_callback($Screen/Shade.hide)
