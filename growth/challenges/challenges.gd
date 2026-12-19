extends CanvasLayer
const Bindings := preload("res://interface/keys/bindings.gd")
const Pointer := preload("res://interface/keys/pointer.gd")
## 입력은 필드에서 전달하며, 보상과 기록 저장은 의뢰한 쪽에서 담당한다.
signal finished(activity: String, success: bool, errors: int)
signal sound(id: StringName)

var _current: Control
var _activity := ""
var _preferences: Node


func _ready() -> void:
    _preferences = get_tree().get_first_node_in_group(&"player_preferences")
    if _preferences:
        _preferences.changed.connect(_sync_motion)
    for activity in [$Report, $Overclock]:
        activity.completed.connect(_finish)
        activity.sound.connect(sound.emit)
        activity.hide()
    hide()
    process_mode = Node.PROCESS_MODE_DISABLED


func start_report(question: PackedStringArray, protect: bool, synergy := false, prior_errors := 0) -> void:
    _start("inspect", $Report)
    $Report.begin(question, protect, synergy, prior_errors)


func start_overclock(stage: int, synergy: bool = false) -> void:
    _start("overclock", $Overclock)
    $Overclock.begin(stage, synergy)


func _start(activity: String, panel: Control) -> void:
    if _current:
        _current.stop_motion()
        _current.hide()
    _current = panel
    _activity = activity
    _restore_artwork()
    _current.show()
    process_mode = Node.PROCESS_MODE_PAUSABLE
    show()


func _sync_motion() -> void:
    if not _current:
        return
    var state = get_parent().get("state")
    var enabled: bool = (state == null or state.has("UI_GUIDE")) and (not _preferences or not _preferences.values.motion)
    if _current.motion_enabled and not enabled:
        if _current == $Report:
            $Report.settle_motion()
        else:
            $Overclock.stop_motion()
    _current.motion_enabled = enabled


func _restore_artwork() -> void:
    # 단서와 조작법은 복구 단계와 무관하게 읽을 수 있게 둔다.
    var state = get_parent().get("state")
    _sync_motion()
    var reflection: bool = not state or state.has("GFX_03")
    var color: bool = not state or state.has("GFX_06")
    var dye := Color.WHITE if color else Color("e5dfd7")
    if _current == $Report:
        $Report.painted = not state or state.has("GFX_01")
        $Report/Ring/Partner.self_modulate = dye
        $Report/Letter/Stamp.self_modulate = dye
        $Report/Letter/Tape.visible = reflection
    else:
        if state:
            # 발판, 판정과 제한 시간은 그대로 두고 필드와 동일한 동작 원화를 사용한다.
            $Overclock/Player.configure(state)
        $Overclock/Modal/Card/Lens.self_modulate = dye
        $Overclock/Modal/Card/Sky.modulate.a = 1.0 if color else 0.65
        $Overclock/Pulse/Glare.modulate.a = 0.64 if reflection else 0.38


func cancel_hold() -> void:
    if _current == $Report:
        $Report.cancel_hold()


func release_directions() -> void:
    if _current == $Overclock:
        for key in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT]:
            _current.handle_key(key, false)


func pointer(event: InputEventMouseButton) -> void:
    var step := Pointer.wheel(event)
    if step and _current == $Report:
        $Report.turn(KEY_A if step < 0 else KEY_D)


func handle_key(event: InputEventKey) -> void:
    if not _current or event.echo:
        return
    var code := Bindings.code(event)
    if code in [KEY_ENTER,KEY_KP_ENTER]:
        code = KEY_E
    _current.handle_key(code, event.pressed)


func _physics_process(delta: float) -> void:
    if _current:
        _current.tick(delta)


func _finish(success: bool, errors: int) -> void:
    var id := _activity
    _current.stop_motion()
    _current.hide()
    _current = null
    _activity = ""
    hide()
    process_mode = Node.PROCESS_MODE_DISABLED
    finished.emit(id, success, errors)
