extends Node
## Preferences live outside the investigation. No unlock, new game or slot switch
## is allowed to touch them. Only the front scene owns the OS window and mixer.
signal changed
signal write_failed
signal keycaps_changed
signal window_resized
signal movement_reset

const Layout := preload("res://interface/front/window_layout.gd")
const Slot := preload("res://case/save_slot.gd")
const Paragraph := preload("res://interface/press/paragraph.gd")
const Typeset := preload("res://interface/language/typeset.gd")
const Bindings := preload("res://interface/keys/bindings.gd")
const Lexicon := preload("res://interface/language/lexicon.gd")
const SIZES := [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1600, 900),
        Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const MODES := ["창 모드", "테두리 없는 창", "전체 화면"]
const SPEEDS := ["한 번에", "느리게", "보통", "빠르게"]
const LETTERS := [0, 24, 43, 72]
const LANGUAGES := ["한국어", "English"]
const SCALE_NAMES := ["기본", "크게", "아주 크게"]
const POINTS := [25, 30, 35]
const FRAME_RATES := [0, 30, 60, 90, 120, 144, 165, 240]
const BUS := {"volume":"Master", "music":"Music", "effects":"Effects"}
const DEFAULTS := {"mode":0, "windowed":0, "size":1, "sync":1, "volume":100, "music":100, "effects":100,
        "mute":1, "focus_pause":1, "pace":0, "motion":0, "soft_light":0, "locale":0, "type_size":0,
        "tutorial":1, "run_mode":0, "button_style":0, "frame_limit":0}
const LIMITS := {"mode":2, "size":5, "pace":3, "volume":100, "music":100, "effects":100, "type_size":2,
        "frame_limit":7, "button_style":3}

@export_range(10, 60, 1) var background_fps := 30
var values := DEFAULTS.duplicate()
var storage := "user://preferences.json"
var slot := Slot.new()
var language := Lexicon.new()
var _locale := -1
var _previous_locale := ""
var use_window := true
var system_language := OS.get_locale_language()
var layout := Layout.new()
var _last_pixels := Vector2i.ZERO
var _unfocused := false
var _previous_limit := -1
var _dirty := false
var _unread := false


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    add_to_group(&"player_preferences")
    _previous_locale = TranslationServer.get_locale()
    keycaps_changed.connect(_refresh_commands)
    use_window = use_window and DisplayServer.get_name() != "headless"
    var restored := slot.restore(storage, _decode)
    _unread = slot.save_blocked and restored.is_empty()
    if not restored.is_empty():
        values = restored.options
        layout.bounds = restored.window
        layout.maximized = restored.maximized
    else:
        values.locale = initial_language(system_language)
    Bindings.controller.apply(restored.get("pad",{}))
    Bindings.controller.choice = values.button_style
    var pads := Input.get_connected_joypads()
    if not pads.is_empty():
        Bindings.controller.identify(pads[0])
    Bindings.apply(restored.get("keys", {}))
    get_window().focus_exited.connect(focus.bind(false))
    get_window().focus_entered.connect(focus.bind(true))
    set_process(use_window)
    _apply_all()


func _process(_delta: float) -> void:
    # Dragging the frame around a fixed-size viewport emits no size_changed.
    # Check cached client dimensions once per frame, also while paused.
    if get_window().size != _last_pixels:
        _refresh_resolution()


func _exit_tree() -> void:
    _unfocused = false
    _frame_limit(true)
    TranslationServer.remove_translation(language)
    TranslationServer.set_locale(_previous_locale)
    Bindings.apply({})
    Bindings.using_pad = false
    Bindings.controller = Bindings.PadProfile.new()


func _refresh_commands() -> void:
    language.refresh_keys()
    var tree := get_tree()
    # Device changes happen mid-input. Measure the new caps before fitting
    # inline commands and leave the unrelated text and world nodes alone.
    tree.call_group(&"binding_caps", &"refresh_key")
    for control in tree.root.find_children("*", "Control", true, false):
        if not (control is Label or control is Button or control is RichTextLabel):
            continue
        if control.can_auto_translate() and language.has_commands(control.text):
            control.notification(NOTIFICATION_TRANSLATION_CHANGED)
    tree.notify_group(&"binding_lines", NOTIFICATION_TRANSLATION_CHANGED)
    _reflow(language.has_commands)


func _reflow(affected := Callable()) -> void:
    Typeset.reflow(get_tree(), affected)
    Paragraph.reflow(get_tree(), affected)


func _apply_language() -> void:
    if _locale == values.locale:
        return
    if _locale >= 0:
        TranslationServer.remove_translation(language)
    _locale = values.locale
    language.configure(_locale == 1)
    TranslationServer.add_translation(language)
    TranslationServer.set_locale(language.locale)
    _reflow()


func rebind(key: int, target: int) -> bool:
    if not Bindings.CAPTIONS.has(key) or not Bindings.allowed(target):
        return false
    if Bindings.physical(key) != target:
        _apply_keys(Bindings.replacement(key, target))
    return true


func reset_keys() -> void:
    _apply_keys({})


func rebind_pad(command: int, slot_id: int) -> bool:
    if not Bindings.controller.swap(command,slot_id): return false
    _pad_changed()
    return true


func reset_pad() -> void:
    Bindings.controller.apply({})
    _pad_changed()


func _pad_changed() -> void:
    movement_reset.emit()
    keycaps_changed.emit()
    _dirty = true
    flush()


func _apply_keys(mapping: Dictionary) -> void:
    movement_reset.emit()
    Bindings.apply(mapping)
    keycaps_changed.emit()
    _dirty = true
    flush()


func _decode(data: Dictionary) -> Dictionary:
    if not Slot.supported(data) or not data.get("options") is Dictionary:
        return {}
    var result := DEFAULTS.duplicate()
    for key in DEFAULTS:
        var value: Variant = data.options.get(key, DEFAULTS[key])
        if typeof(value) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(value) \
                or value < 0 or value > LIMITS.get(key, 1) or value != int(value):
            return {}
        result[key] = int(value)
    var keys: Variant = Bindings.decode(data.get("keys", {}))
    var pad: Variant = Bindings.PadProfile.decode(data.get("pad",{}))
    if keys == null or pad == null: return {}
    return {"options":result, "keys":keys, "pad":pad, "window":Layout.decode(data.get("window")),
            "maximized":data.get("maximized") is bool and data.maximized}


func focus(active: bool) -> void:
    _unfocused = not active
    if not active:
        movement_reset.emit()
    _frame_limit()
    _mixer()


func auto_pause_needed() -> bool:
    return _unfocused and values.focus_pause != 0


func _frame_limit(releasing := false) -> void:
    # Remember any launch cap once across device changes and focus transitions.
    # This controls presentation only. The investigation and restored film keep
    # their own clocks even when the player chooses a low rendering rate.
    var requested: int = FRAME_RATES[values.frame_limit] if use_window and not releasing else 0
    if use_window and not releasing and auto_pause_needed():
        requested = mini(requested, background_fps) if requested else background_fps
    if requested:
        if _previous_limit < 0:
            _previous_limit = Engine.max_fps
        Engine.max_fps = mini(requested, _previous_limit) if _previous_limit else requested
    elif _previous_limit >= 0:
        Engine.max_fps = _previous_limit
        _previous_limit = -1


func _mixer() -> void:
    for key in BUS:
        var index := AudioServer.get_bus_index(BUS[key])
        if index < 0:
            continue
        var volume: int = values[key]
        AudioServer.set_bus_mute(index, volume == 0 or (key == "volume" and _unfocused and values.mute == 1))
        AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume / 100.0, 0.001)))


static func initial_language(system: String) -> int:
    return int(system.to_lower().replace("-","_").get_slice("_",0) == "en")


func _record_window() -> void:
    if use_window and values.mode != 2 and layout.remember(get_window()):
        _dirty = true


func _refresh_resolution() -> void:
    if not is_inside_tree() or not use_window: return
    var window := get_window()
    # Keep the composition and button coordinates fixed. Rasterize at the
    # window's own pixels: a finished 1600x900 picture reaches the window with
    # nearest sampling and loses every fifth row at 1280x720.
    _last_pixels = window.size
    var scaled := minf(window.size.x / 1600.0, window.size.y / 900.0) != 1.0
    var mode := Window.CONTENT_SCALE_MODE_CANVAS_ITEMS if scaled else Window.CONTENT_SCALE_MODE_VIEWPORT
    if window.content_scale_mode != mode:
        window.content_scale_mode = mode
    window_resized.emit()


func window_pixels() -> Vector2i:
    return get_window().size if use_window else SIZES[shown_size()]


func largest_size(mode: int) -> int:
    if not use_window:
        return SIZES.size() - 1
    var bounds := DisplayServer.screen_get_usable_rect(get_window().current_screen).size
    if mode == 0:
        bounds -= Vector2i(16, 44)
    for i in range(SIZES.size() - 1, 0, -1):
        if bounds.x >= SIZES[i].x and bounds.y >= SIZES[i].y:
            return i
    return 0


## A smaller monitor limits the window, never the saved choice.
func shown_size() -> int:
    return mini(values.size, largest_size(values.mode))


func _display() -> void:
    if values.mode != 2:
        values.windowed = values.mode
    if not use_window:
        return
    layout.apply(get_window(),values.mode,SIZES[shown_size()])
    _refresh_resolution()
    _vsync()


func _vsync() -> void:
    if use_window:
        DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.sync else DisplayServer.VSYNC_DISABLED)


func _apply_all() -> void:
    _apply_language()
    _display()
    _frame_limit()
    _mixer()
    changed.emit()


func toggle_fullscreen() -> void:
    change("mode", values.windowed if values.mode == 2 else 2)


func reset_defaults() -> void:
    var reset_type: bool = values.type_size != DEFAULTS.type_size
    values = DEFAULTS.duplicate()
    values.locale = initial_language(system_language)
    layout = Layout.new()
    movement_reset.emit()
    Bindings.controller.apply({})
    Bindings.controller.choice = values.button_style
    Bindings.apply({})
    keycaps_changed.emit()
    _dirty = true
    _apply_all()
    if reset_type:
        _reflow()
    flush()


func change(key: String, amount: int, commit := true) -> void:
    if not values.has(key):
        return
    var value := clampi(amount, 0, LIMITS.get(key, 1))
    if key == "mode":
        _record_window()
    if values[key] != value or (key == "size" and (layout.bounds.has_area() or layout.maximized)):
        if key == "size":
            layout = Layout.new()
        values[key] = value
        _dirty = true
        if key in BUS or key == "mute":
            _mixer()
        elif key in ["focus_pause", "frame_limit"]:
            _frame_limit()
        elif key == "sync":
            _vsync()
        elif key in ["mode", "size"]:
            _display()
        elif key == "button_style":
            Bindings.controller.choice = value
            keycaps_changed.emit()
        elif key == "locale":
            _apply_language()
        elif key == "type_size":
            _reflow()
        changed.emit()
    if commit:
        flush()


## The file existed but could not be read at launch. Defaults must never
## replace it. Keep only what the player changed since, and take back the rest.
func _reread() -> bool:
    var late := slot.restore(storage, _decode)
    if late.is_empty():
        return not slot.save_blocked
    for key in values:
        if values[key] == DEFAULTS[key]:
            values[key] = late.options[key]
    if Bindings.assigned.is_empty():
        Bindings.apply(late.keys)
    if Bindings.controller.assigned.is_empty():
        Bindings.controller.apply(late.pad)
    Bindings.controller.choice = values.button_style
    if not layout.bounds.has_area():
        layout.bounds = late.window
        layout.maximized = late.maximized
    keycaps_changed.emit()
    _apply_all()
    return true


func flush() -> bool:
    _record_window()
    if not _dirty:
        return true
    if _unread:
        if not _reread():
            write_failed.emit()
            return false
        _unread = false
    var keys := {}
    for key in Bindings.assigned:
        keys[str(key)] = Bindings.assigned[key]
    var pad := {}
    for key in Bindings.controller.assigned:
        pad[str(key)] = Bindings.controller.assigned[key]
    var data := {"version":Slot.VERSION, "options":values, "keys":keys, "pad":pad,
            "window":layout.encode(), "maximized":layout.maximized}
    if not slot.save(storage, data, _decode):
        write_failed.emit()
        return false
    _dirty = false
    return true
