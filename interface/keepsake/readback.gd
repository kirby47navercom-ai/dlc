extends Control
## A transcript of completed lines in this conversation only. Never call
## advance(), replay a cut or mark a conversation read from the transcript.
const Bindings := preload("res://interface/keys/bindings.gd")
const Pointer := preload("res://interface/keys/pointer.gd")
@export_range(2, 12) var capacity := 8
@onready var sheet := $Sheet
@onready var tab := $Tab
@onready var _tab_x: float = tab.position.x
@onready var _prefs := get_tree().get_first_node_in_group(&"player_preferences")
var _lines: Array[Dictionary] = []
var _at := -1
var _motion: Tween


func _ready() -> void:
    for button in [$Tab/Open, $Sheet/Previous, $Sheet/Next, $Sheet/Return]:
        button.activated.connect(_command)
    reset()


func reset() -> void:
    if _motion:
        _motion.kill()
    _lines.clear()
    _at = -1
    sheet.hide()
    tab.hide()
    $Sheet/Line.text = ""


func remember(speaker: String, original: String, printed: String) -> void:
    if not printed.strip_edges():
        return
    if _lines.size() == capacity:
        _lines.pop_front()
    # Only keep a translation key when the complete rendered text matches.
    # A censored or edited caption must remain exactly as it appeared.
    var same := tr(original).strip_edges() == printed.replace("\n"," ").strip_edges()
    _lines.append({"name":speaker, "text":printed, "source":original if same else ""})


func refresh(skip: Control) -> void:
    tab.position.x = skip.position.x - tab.size.x - 8 if skip.visible else _tab_x
    tab.visible = not _lines.is_empty() and not sheet.visible
    if sheet.visible:
        _print()


func _print() -> void:
    var row := _lines[_at]
    $Sheet/Speaker.text = row.name
    $Sheet/Number.text = "%02d / %02d" % [_at + 1, _lines.size()]
    $Sheet/Line.text = tr(row.source) if row.source else row.text
    var point: int = _prefs.POINTS[_prefs.values.type_size] if _prefs else 25
    $Sheet/Line.add_theme_font_size_override("font_size", point)
    $Sheet/Previous.visible = _at > 0
    $Sheet/Next.visible = _at + 1 < _lines.size()


func _command(code: int) -> void:
    if _lines.is_empty():
        return
    if code in [KEY_PAGEUP, KEY_UP, KEY_W, KEY_A, KEY_LEFT]:
        _at = maxi(0, _at - 1) if sheet.visible else _lines.size() - 1
    elif code in [KEY_PAGEDOWN, KEY_DOWN, KEY_S, KEY_D, KEY_RIGHT] and _at + 1 < _lines.size():
        _at += 1
    else:
        sheet.hide()
        tab.show()
        return
    if not sheet.visible:
        tab.hide()
        sheet.show()
        if _motion:
            _motion.kill()
        sheet.modulate.a = 1.0
        if not _prefs or not _prefs.values.motion:
            _motion = create_tween()
            _motion.tween_property(sheet, "modulate:a", 1.0, 0.12).from(0.3)
    _print()


func handle(event: InputEvent, skip: Control) -> bool:
    if not event.is_pressed() or event.is_echo():
        return false
    if event is InputEventMouseButton:
        var step := Pointer.wheel(event)
        if step < 0 and not _lines.is_empty():
            _command(KEY_W)
            return true
        if step > 0 and sheet.visible:
            _command(KEY_S)
            return true
        if event.button_index == MOUSE_BUTTON_LEFT:
            # Let Godot dispatch the click to the command. Never interpret
            # that same press as a click anywhere to advance the story.
            if not sheet.visible:
                return Pointer.contains(tab, event.position) or Pointer.contains(skip, event.position)
            if Pointer.contains(sheet, event.position):
                return true
        if sheet.visible and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
            get_viewport().set_input_as_handled()
            _command(KEY_ESCAPE)
            return true
    elif event is InputEventKey:
        var code := Bindings.code(event)
        if not sheet.visible:
            if _lines.is_empty() or code not in [KEY_PAGEUP, KEY_UP, KEY_W]:
                return false
        if code in [KEY_PAGEUP, KEY_UP, KEY_W, KEY_A, KEY_LEFT, KEY_PAGEDOWN, KEY_DOWN,
                KEY_S, KEY_D, KEY_RIGHT, KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_SPACE]:
            _command(code)
        return true
    return sheet.visible
