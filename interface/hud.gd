extends CanvasLayer

@export var draft: StyleBoxFlat
@export var graphite: Material
@export var lens: ShaderMaterial
@export var terms: PackedStringArray
var _growth: RefCounted
var _decorated := true
var _styles := {}
var _original := {}
var _portraits: Material
var _cut: Tween
var _sweep: Tween
var _unfold: Tween
var _speaker := ""
var _lie := false
var _spoken := ""
var _bag := false
var _body := ""

@onready var screen := $Screen
@onready var talk := $Screen/Talk
@onready var card := $Screen/Card
@onready var ring := $Screen/Ring
@onready var stamp := $Screen/Stamp
@onready var notice := $Screen/Notice
@onready var prompt := $Screen/Prompt
var detect_lies := false
var expressive := false
const OWL = preload("res://art/slices/owl.tres")
## 주민마다 기본 자세와 표정이 있는 자세의 흉상 영역을 따로 조정한다.
@export var FACES: Dictionary
@export var wide_poses: Array[Texture2D]
@export var soft_edges: ShaderMaterial
var _soft_frames: Dictionary[Texture2D, Material] = {}
var _timer: Tween
var _focus: Tween
var _lines := PackedStringArray()


func _ready() -> void:
    for panel_node in [talk, notice, prompt, card]:
        _styles[panel_node] = panel_node.get_theme_stylebox("panel")
    for label in [$Screen/Card/Body, $Screen/Card/Title, $Screen/Card/Item,
            $Screen/Talk/Speaker, $Screen/Talk/Body, $Screen/Talk/Guest]:
        _original[label] = label.get_rect()
    _portraits = $Screen/Card/Item.material
    for pose in wide_poses:
        if pose is AtlasTexture:
            var crop := pose as AtlasTexture
            var span := Vector2(crop.region.position.x, crop.region.end.x) / crop.atlas.get_width()
            var edge := soft_edges.duplicate() as ShaderMaterial
            edge.set_shader_parameter("span", span)
            _soft_frames[pose] = edge
    clear()


func _has(id: String) -> bool:
    return _growth != null and _growth.has(id)


func apply_growth(state: RefCounted) -> void:
    _growth = state
    _decorated = state == null or _has("UI_GUIDE")
    detect_lies = _has("UI_BOARD")
    expressive = state == null or _has("GFX_03")
    for box in _styles:
        box.add_theme_stylebox_override("panel", _styles[box] if _decorated else draft)
        for label in box.get_children():
            if label is Label or label is RichTextLabel:
                label.material = null if _decorated else graphite
    $Screen/Shade.material = null if _decorated else graphite
    $Screen/Talk/Rule.visible = _decorated
    $Screen/Card/Rule.visible = _decorated
    _room($Screen/Talk/Speaker, _decorated)
    _room($Screen/Talk/Body, _decorated)
    if talk.visible:
        _speech()
    if card.visible:
        _paper()


func _room(label: Control, with_picture: bool) -> void:
    var area: Rect2 = _original[label]
    label.position.x = area.position.x if with_picture else 38.0
    label.size.x = area.end.x - label.position.x


func _speech() -> void:
    var owl := _speaker == "부엉이"
    var guest := FACES.has(_speaker)
    var alert := _lie and (_has("UI_BOARD") if _growth else detect_lies)
    $Screen/Talk/Owl.visible = _decorated and owl
    $Screen/Talk/Guest.visible = _decorated and guest
    if guest:
        $Screen/Talk/Guest.texture = FACES[_speaker][int(expressive)]
        $Screen/Talk/Guest.material = _soft_frames.get($Screen/Talk/Guest.texture, _portraits)
    $Screen/Talk/Detective.visible = _decorated and not (owl or guest)
    $Screen/Talk/Speaker.text = "태엽 부엉이" if owl else _speaker
    var body := $Screen/Talk/Body
    body.material = null if _decorated or alert else graphite
    var phrasing := _dialogue_lines(body, _spoken)
    body.text = "[color=#ff8983][u]" + phrasing + "[/u][/color]" if alert else phrasing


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


func _paper() -> void:
    var reading := _bag and _has("UI_LENS")
    var image := $Screen/Card/Item
    image.visible = (_decorated or reading) and image.texture != null
    $Screen/Card/PortraitBase.visible = image.visible and "심문" in $Screen/Card/Category.text
    _room($Screen/Card/Title, image.visible)
    _room($Screen/Card/Body, image.visible)
    var highlight := reading and _has("ACH_READ")
    var note := _body
    if highlight:
        for term in terms:
            if not term.is_empty():
                note = note.replace(term, "[color=#ffdb75][b]" + term + "[/b][/color]")
    $Screen/Card/Body.material = null if _decorated or highlight else graphite
    $Screen/Card/Body.text = note
    image.material = lens if reading else _soft_frames.get(image.texture, _portraits)
    if reading and image.texture:
        var region := Rect2(0, 0, 1, 1)
        if image.texture is AtlasTexture:
            var atlas := image.texture as AtlasTexture
            var size := atlas.atlas.get_size()
            region = Rect2(atlas.region.position / size, atlas.region.size / size)
        lens.set_shader_parameter("region", Vector4(region.position.x, region.position.y, region.size.x, region.size.y))
        lens.set_shader_parameter("brass", _decorated)
        lens.set_shader_parameter("center", Vector2(0.32, 0.52))
        if _sweep:
            _sweep.kill()
        _sweep = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
        _sweep.tween_property(lens, "shader_parameter/center", Vector2(0.63, 0.47), 0.52)


func _input(event: InputEvent) -> void:
    if card.visible and _bag and _has("UI_LENS") and event is InputEventMouseMotion:
        var image := $Screen/Card/Item
        var local: Vector2 = image.get_local_mouse_position()
        if Rect2(Vector2.ZERO, image.size).has_point(local):
            if _sweep:
                _sweep.kill()
            var center: Vector2 = (local / image.size).clamp(Vector2.ONE * 0.30, Vector2.ONE * 0.70)
            lens.set_shader_parameter("center", center)


func _slide_in(control: Control) -> void:
    if _cut:
        _cut.kill()
    var x := control.position.x
    control.position.x -= 70
    _cut = create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    _cut.tween_property(control, "position:x", x, 0.26)


func clear() -> void:
    for effect in [_sweep, _cut, _unfold]:
        if effect:
            effect.kill()
    for control in [$Screen/Card/Item, $Screen/Talk/Guest]:
        control.position = _original[control].position
    _bag = false
    ring.scale = Vector2.ONE
    ring.modulate = Color.WHITE
    for layer in screen.get_children():
        layer.hide()
    _lines.clear()


func save_status(slot: Node) -> void:
    if slot.save_blocked:
        save_warning()
    elif slot.restored_from_backup:
        hint("직전 백업에서 조사 기록을 복원했어요.", 3.0)
    elif not slot.invalid_path.is_empty():
        hint("손상된 기록을 별도로 보관했어요. 복원할 백업이 없어요.", 4.2)


func save_warning() -> void:
    hint("기록을 저장할 수 없어요. 게임 버전과 저장 폴더를 확인해 주세요.", 4.0)


func hint(line: String, duration := 2.6) -> void:
    if _timer:
        _timer.kill()
    notice.get_node("Line").text = line
    var width := clampf(notice.get_node("Line").get_minimum_size().x + 94, 200.0, 1480.0)
    notice.size.x = width
    notice.position.x = (1600.0 - width) / 2.0
    notice.get_node("Line").size.x = width - 20
    notice.show()
    notice.modulate.a = 1
    _timer = create_tween()
    _timer.tween_interval(duration)
    _timer.tween_property(notice, "modulate:a", 0.0, 0.23)
    _timer.tween_callback(notice.hide)


func nearby(line: String, anchor: Vector2) -> void:
    prompt.visible = not line.is_empty()
    if not prompt.visible:
        return
    var label: Label = prompt.get_node("Line")
    label.text = line
    prompt.size.x = label.get_minimum_size().x + 49
    label.size.x = prompt.size.x - 12
    prompt.position = Vector2(clampf(anchor.x - prompt.size.x / 2, 20, 1580 - prompt.size.x),
            clampf(anchor.y - 49, 128, 698)).round()


func say(text: String, elevated := false) -> void:
    # Keep smaller SD actors visible during ground-level conversations.
    talk.position.y = 669 if elevated else 214
    clear()
    _lines = text.split("\n", false)
    advance()


func advance() -> bool:
    if _lines.is_empty():
        talk.hide()
        return false
    var line := _lines[0].split("|", true, 1)
    _lines.remove_at(0)
    _lie = line[0].begins_with("!")
    _speaker = line[0].trim_prefix("!")
    _spoken = line[-1]
    _speech()
    if _cut:
        _cut.kill()
    $Screen/Talk/Guest.position = _original[$Screen/Talk/Guest].position
    if FACES.has(_speaker) and _decorated and _has("SYS_INTER"):
        _slide_in($Screen/Talk/Guest)
    talk.get_node("Next").text = "E   계속   ›" if _lines.size() else "E   닫기   ›"
    talk.show()
    if _focus:
        _focus.kill()
    talk.modulate.a = 0.62
    _focus = create_tween()
    _focus.tween_property(talk, "modulate:a", 1.0, 0.13)
    return true


func panel(category: String, title: String, text: String, controls: String, icon: Texture2D) -> void:
    clear()
    $Screen/Shade.show()
    card.get_node("Category").text = category
    card.get_node("Title").text = title
    _bag = "단서 가방" in category and icon != OWL
    _body = text
    if _bag and _has("UI_LENS") and not "업적" in controls:
        controls += "       B   업적"
    card.get_node("Keys").text = controls
    card.get_node("Item").texture = icon
    _paper()
    if "심문" in category and _has("SYS_INTER"):
        _slide_in($Screen/Card/Item if _decorated else $Screen/Card/Title)
    card.show()


func select(index: int, text: String, anchor: Vector2) -> void:
    prompt.hide()
    notice.hide()
    $Screen/Shade.show()
    if not ring.visible and _has("UI_RING"):
        ring.scale = Vector2.ONE * 0.55
        ring.modulate.a = 0.12
        _unfold = create_tween().set_parallel()
        _unfold.tween_property(ring, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        _unfold.tween_property(ring, "modulate:a", 1.0, 0.14)
    ring.show()
    ring.position.x = clampf(anchor.x - 220, 98, 1060)
    ring.position.y = clampf(anchor.y - 730, 16, 304)
    ring.get_node("Name").text = text
    for i in 4:
        var slot := ring.get_node("Slot%d" % i)
        slot.modulate = Color.WHITE if i == index else Color(0.65, 0.72, 0.76, 0.92)
        slot.scale = Vector2.ONE * (1.18 if i == index else 0.86)


func stamp_in() -> void:
    clear()
    $Screen/Shade.show()
    stamp.show()
    stamp.scale = Vector2.ONE * 3.0
    var hit := create_tween()
    hit.tween_property(stamp, "scale", Vector2.ONE * 0.9, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    hit.tween_property(stamp, "scale", Vector2.ONE, 0.09)
