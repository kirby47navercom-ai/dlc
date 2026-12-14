extends Node
## Preferences live outside the investigation. No unlock, new game or slot switch
## is allowed to touch them. Only the front scene owns the OS window and mixer.
signal changed
signal write_failed

const Slot := preload("res://case/save_slot.gd")
const SIZES := [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1600, 900),
        Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const MODES := ["창 모드", "테두리 없는 창", "전체 화면"]
const SPEEDS := ["한 번에", "느리게", "보통", "빠르게"]
const LETTERS := [0, 24, 43, 72]
const BUS := {"volume":"Master", "music":"Music", "effects":"Effects"}
const DEFAULTS := {"mode":0, "size":1, "sync":1, "volume":100, "music":100, "effects":100,
        "mute":1, "focus_pause":1, "pace":0, "motion":0, "soft_light":0}
const LIMITS := {"mode":2, "size":5, "pace":3, "volume":100, "music":100, "effects":100}

var values := DEFAULTS.duplicate()
var storage := "user://preferences.json"
var slot := Slot.new()
var use_window := true
var _unfocused := false
var _dirty := false
var _windowed_mode := 0


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    add_to_group(&"player_preferences")
    use_window = use_window and DisplayServer.get_name() != "headless"
    var restored := slot.restore(storage, _decode)
    if not restored.is_empty():
        values = restored
    get_window().focus_exited.connect(focus.bind(false))
    get_window().focus_entered.connect(focus.bind(true))
    _apply_all()


func _decode(data: Dictionary) -> Dictionary:
    if data.get("version") != Slot.VERSION or not data.get("options") is Dictionary:
        return {}
    var result := DEFAULTS.duplicate()
    for key in DEFAULTS:
        var value: Variant = data.options.get(key, DEFAULTS[key])
        if typeof(value) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(value) \
                or value < 0 or value > LIMITS.get(key, 1) or value != int(value):
            return {}
        result[key] = int(value)
    return result


func focus(active: bool) -> void:
    _unfocused = not active
    _mixer()


func _mixer() -> void:
    for key in BUS:
        var index := AudioServer.get_bus_index(BUS[key])
        if index < 0:
            continue
        var volume: int = values[key]
        AudioServer.set_bus_mute(index, volume == 0 or (key == "volume" and _unfocused and values.mute == 1))
        AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume / 100.0, 0.001)))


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


func _display() -> void:
    if values.mode != 2:
        _windowed_mode = values.mode
        values.size = mini(values.size, largest_size(values.mode))
    if not use_window:
        return
    var window := get_window()
    if values.mode == 2:
        window.mode = Window.MODE_FULLSCREEN
    else:
        var area := DisplayServer.screen_get_usable_rect(window.current_screen)
        window.mode = Window.MODE_WINDOWED
        window.borderless = values.mode == 1
        var size: Vector2i = SIZES[values.size]
        var inset := Vector2i(16, 44) if values.mode == 0 else Vector2i.ZERO
        var ratio := minf(1.0, minf(float(area.size.x - inset.x) / size.x, float(area.size.y - inset.y) / size.y))
        window.size = Vector2i(Vector2(size) * ratio)
        window.position = area.position + (area.size - window.size) / 2
    _vsync()


func _vsync() -> void:
    if use_window:
        DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.sync else DisplayServer.VSYNC_DISABLED)


func _apply_all() -> void:
    _display()
    _mixer()
    changed.emit()


func toggle_fullscreen() -> void:
    change("mode", _windowed_mode if values.mode == 2 else 2)


func reset_defaults() -> void:
    values = DEFAULTS.duplicate()
    _dirty = true
    _apply_all()
    flush()


func change(key: String, amount: int, commit := true) -> void:
    if not values.has(key):
        return
    var value := clampi(amount, 0, LIMITS.get(key, 1))
    if values[key] != value:
        values[key] = value
        _dirty = true
        if key in BUS or key == "mute":
            _mixer()
        elif key == "sync":
            _vsync()
        elif key in ["mode", "size"]:
            _display()
        changed.emit()
    if commit:
        flush()


func flush() -> bool:
    if not _dirty:
        return true
    if not slot.save(storage, {"version":Slot.VERSION, "options":values}, _decode):
        write_failed.emit()
        return false
    _dirty = false
    return true
