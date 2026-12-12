extends CanvasLayer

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
const FACES = {
    "마르코": [preload("res://art/city/bust1.tres"), preload("res://art/city/face1.tres")],
    "그레타": [preload("res://art/city/bust2.tres"), preload("res://art/city/face2.tres")],
    "클라라": [preload("res://art/city/bust3.tres"), preload("res://art/city/face3.tres")],
    "레오": [preload("res://art/city/bust4.tres"), preload("res://art/city/face4.tres")],
    "토비": [preload("res://art/city/bust5.tres"), preload("res://art/city/face5.tres")],
    "베르너": [preload("res://art/city/bust6.tres"), preload("res://art/city/face6.tres")]
}
var _timer: Tween
var _focus: Tween
var _lines := PackedStringArray()


func _ready() -> void:
    clear()


func clear() -> void:
    for layer in screen.get_children():
        layer.hide()
    _lines.clear()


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
    var lie := line[0].begins_with("!")
    line[0] = line[0].trim_prefix("!")
    var owl := line[0] == "부엉이"
    var guest := FACES.has(line[0])
    talk.get_node("Owl").texture = FACES[line[0]][int(expressive)] if guest else OWL
    talk.get_node("Body").modulate = Color(1, 0.38, 0.4) if lie and detect_lies else Color.WHITE
    talk.get_node("Speaker").text = "태엽 부엉이" if owl else line[0]
    talk.get_node("Body").text = line[-1]
    talk.get_node("Owl").visible = owl or guest
    talk.get_node("Detective").visible = not (owl or guest)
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
    card.get_node("Body").text = text
    card.get_node("Keys").text = controls
    card.get_node("Item").texture = icon
    card.show()


func select(index: int, text: String, anchor: Vector2) -> void:
    prompt.hide()
    notice.hide()
    $Screen/Shade.show()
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
