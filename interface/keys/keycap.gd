@tool
extends Control
const Bindings := preload("res://interface/keys/bindings.gd")
## 한 키와 대응 방향을 따로 그린다. 가리거나 장면을 넘기면 눌림이 남지 않는다.
const DIRECTIONS := { "A": KEY_LEFT, "D": KEY_RIGHT, "W": KEY_UP, "S": KEY_DOWN }
const ANGLES := { "A": PI, "D": 0.0, "W": -PI/2, "S": PI/2 }
@export var face_scene: PackedScene
@export var legend := "E":
    set(value):
        if legend == value: return
        legend = value
        refresh_key()
@export var arrows := true:
    set(value):
        if arrows == value: return
        arrows = value
        refresh_key()
@export_range(0.04,0.4,0.01) var spring := 0.13
@export var keyboard_only := false:
    set(value):
        if keyboard_only == value: return
        keyboard_only = value
        refresh_key()
@export var gamepad_legend := false:
    set(value):
        if gamepad_legend == value: return
        gamepad_legend = value
        refresh_key()
var _key := 0
var _alias := 0
var _bounce: Tween
var _pending := true
@export var reserve_device_width := false:
    set(value):
        if reserve_device_width != value:
            reserve_device_width = value
            refresh_key()


func _ready() -> void:
    visibility_changed.connect(_sync)
    if not Engine.is_editor_hint():
        add_to_group(&"binding_caps")
    _sync()


func refresh_key() -> void:
    _pending = true
    if is_node_ready() and (Engine.is_editor_hint() or is_visible_in_tree()):
        ensure_label()


func _sync() -> void:
    var active := is_visible_in_tree() and not Engine.is_editor_hint()
    if active or Engine.is_editor_hint():
        ensure_label()
    set_process_input(active)
    if _bounce:
        _bounce.kill()
        _bounce = null
        $Top.position.y = 0
        $Top.modulate = Color.WHITE


func keycode() -> int:
    if gamepad_legend:
        if legend == "Accept": return KEY_ENTER
        var action: Variant = Bindings.PAD.find_key(legend)
        return action if action != null else KEY_NONE
    if legend == "Del":
        return KEY_DELETE
    return KEY_ESCAPE if legend == "Esc" else OS.find_keycode_from_string(legend)


func _point_size(code: String) -> int:
    if code in ["×","○","△","□"]: return 25
    if code.length() < 3:
        return 21
    return maxi(20, get_theme_font_size(&"wide_key", &"Keycap")) if has_theme_font_size(&"wide_key", &"Keycap") else 20


func _face_width(font: Font, code: String, point: int, arrow: bool) -> float:
    var width := ceilf(font.get_string_size(code,HORIZONTAL_ALIGNMENT_LEFT,-1,point).x)
    return maxf(59.0,width+39.0) if arrow else maxf(43.0,width+23.0)


## Keep the slot, material and hit area even on a hidden page. The editor
## previews the face immediately. In play, draw and measure it on demand.
func ensure_label() -> void:
    if not _pending:
        return
    _pending = false
    if not has_node("Top"):
        add_child(face_scene.instantiate())
    _key = keycode()
    _alias = DIRECTIONS.get(legend,0) if arrows and not gamepad_legend else 0
    var code := legend
    var pad := not Engine.is_editor_hint() and Bindings.using_pad and not keyboard_only and not gamepad_legend
    if not Engine.is_editor_hint() and not gamepad_legend and Bindings.CAPTIONS.has(_key):
        code = Bindings.keyboard_name(_key)
    var keyboard := code
    if not Engine.is_editor_hint() and gamepad_legend:
        code = Bindings.pad_name(_key,Bindings.controller.glyph(legend))
    elif pad:
        code = Bindings.pad_name(_key,code)
    var glyph: Label = $Top/Glyph
    glyph.text = code
    var font_size := _point_size(code)
    if glyph.get_theme_font_size("font_size") != font_size:
        glyph.add_theme_font_size_override("font_size",font_size)
    var font := glyph.get_theme_font("font")
    var show_arrow := _alias != 0 and not pad
    $Top/Arrow.visible = show_arrow
    var width := _face_width(font,code,font_size,show_arrow)
    if reserve_device_width and not keyboard_only and not gamepad_legend:
        var other: String = keyboard if pad else Bindings.pad_name(_key,keyboard)
        width = maxf(width,_face_width(font,other,_point_size(other),pad and _alias != 0))
    custom_minimum_size.x = width
    var reverse := legend == "A"
    glyph.offset_left = 21.0 if show_arrow and reverse else 0.0
    glyph.offset_right = -21.0 if show_arrow and not reverse else 0.0
    if show_arrow:
        $Top/Arrow.position.x = 6.0 if reverse else custom_minimum_size.x - 29.0
        $Top/Arrow.rotation = ANGLES[legend]


func _input(event: InputEvent) -> void:
    if not event is InputEventKey or not event.pressed or event.echo:
        return
    var key: int = Bindings.code(event)
    if key and (key == _key or key == _alias):
        press()


func press() -> void:
    ensure_label()
    if _bounce:
        _bounce.kill()
    $Top.position.y = 3.3
    $Top.modulate = Color("ffc766")
    _bounce = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    _bounce.tween_property($Top,"position:y",0.0,spring).set_delay(0.06)
    _bounce.tween_property($Top,"modulate",Color.WHITE,spring).set_delay(0.08)
