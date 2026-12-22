extends CanvasLayer
const Bindings := preload("res://interface/keys/bindings.gd")
## 기록과 게임 규칙은 건드리지 않는다. P를 잡은 동안 보이는 노드와 셰이더만 교체한다.
@export var hide_in_city := PackedStringArray([
    "HUD","Effects","PixelLayer/Optics","Echo","Owl","Cable","Detective/Shadow","Detective/Trail","Detective/Air",
    "Detective/Gazette","Detective/Dust","Detective/Wake","Detective/DashSteam","Detective/MemoryGrid",
    "Growth/Rifts","Growth/Postbox","Growth/Salvage","Growth/Pulse","Growth/Visuals",
    "Growth/Visuals/Light","Growth/Visuals/Voices","Growth/Overlay","Growth/Guide"])
@export var hide_in_street := PackedStringArray(["Vista","Quay","Daylight","Decor","RedLetter","Square"])
@export_range(0.04,0.35) var reveal_time := 0.16
@export var mouse_hint := "마우스 버튼을 놓으면 돌아간다."
var _changed := {}
var _settings := []
var _idle: AnimatedSprite2D
var _pose := 0
var _fraction := 0.0
var _motion: Tween
var _active := false
var _pointer := false
@onready var _home: Vector2 = $Clipping.position
@onready var _key_hint: String = $Clipping/Sub.text


func _ready() -> void:
    hide()
    set_process_input(false)
    get_window().focus_exited.connect(restore)


func _temporary(item: Node, enabled: bool) -> void:
    if not is_instance_valid(item) or item.visible == enabled:
        return
    _changed[item] = item.visible
    item.visible = enabled


func _adjust(material: ShaderMaterial, key: StringName, value) -> void:
    _settings.append([material,key,material.get_shader_parameter(key)])
    material.set_shader_parameter(key,value)


func begin(game: Node, pointer := false, book: CanvasLayer = null) -> void:
    if _active or get_tree().paused: return
    if game.mode != (game.Mode.BOOK if book else game.Mode.FIELD): return
    _active = true
    _pointer = pointer
    $Clipping/Sub.text = mouse_hint if pointer else _key_hint
    get_tree().paused = true
    if book: _temporary(book, false)
    for path in hide_in_city:
        _temporary(game.get_node_or_null(path), false)
    for path in hide_in_street:
        _temporary(game.street.get_node_or_null(path),false)
    for point in game.points.get_children():
        for name in ["Shade","Glint"]:
            _temporary(point.get_node_or_null(name),false)
    var raw := game.get_node("Growth/Prototype")
    _temporary(raw,true)
    for name in ["Backdrop","Grid"]:
        _adjust(raw.get_node(name).material,&"grade",0)
    var glass: ShaderMaterial = game.get_node("PixelLayer/Resolution").material
    _adjust(glass,&"grade",0)
    _adjust(glass,&"daylight",false)
    _adjust(glass,&"block_size",float(game.state.CATALOG.pixels[0]))
    _idle = game.hero.get_node("Art/Idle")
    _pose = _idle.frame
    _fraction = _idle.frame_progress
    if game.hero.clip != _idle:
        _temporary(game.hero.clip,false)
        _temporary(_idle,true)
    _idle.set_frame_and_progress(0,0.0)
    show()
    set_process_input(true)
    if game.hud.preferences and game.hud.preferences.values.motion:
        $Clipping.position = _home
        $Clipping.modulate.a = 1.0
        return
    _motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    _motion.tween_property($Clipping,"position",_home,reveal_time).from(_home+Vector2(0,-22))
    _motion.tween_property($Clipping,"modulate:a",1.0,reveal_time).from(0.0)


func _input(event: InputEvent) -> void:
    if not _active: return
    get_viewport().set_input_as_handled()
    if Bindings.back_click(event):
        restore()
        return
    if _pointer and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
        restore()
        return
    if not event is InputEventKey or event.echo: return
    var code: int = Bindings.code(event)
    if (not _pointer and code == KEY_P and not event.pressed) or (code == KEY_ESCAPE and event.pressed):
        restore()


func restore() -> void:
    if not _active: return
    _active = false
    set_process_input(false)
    if _motion: _motion.kill()
    hide()
    for item in _changed:
        if is_instance_valid(item): item.visible = _changed[item]
    _changed.clear()
    for setting in _settings:
        setting[0].set_shader_parameter(setting[1],setting[2])
    _settings.clear()
    if is_instance_valid(_idle): _idle.set_frame_and_progress(_pose,_fraction)
    get_tree().paused = false


func _exit_tree() -> void:
    restore()
