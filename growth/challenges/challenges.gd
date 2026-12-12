extends CanvasLayer
## 입력은 필드에서 전달하며, 보상과 기록 저장은 의뢰한 쪽에서 담당한다.
signal finished(activity: String, success: bool, errors: int)
signal sound(id: StringName)

var _current: Control
var _activity := ""


func _ready() -> void:
    for activity in [$Report, $Overclock]:
        activity.completed.connect(_finish)
        activity.sound.connect(sound.emit)
        activity.hide()
    hide()
    process_mode = Node.PROCESS_MODE_DISABLED


func start_report(question: PackedStringArray, protect: bool, synergy: bool = false) -> void:
    _start("inspect", $Report)
    $Report.begin(question, protect, synergy)


func start_overclock(stage: int, synergy: bool = false) -> void:
    _start("overclock", $Overclock)
    $Overclock.begin(stage, synergy)


func _start(activity: String, panel: Control) -> void:
    if _current:
        _current.hide()
    _current = panel
    _activity = activity
    _current.show()
    process_mode = Node.PROCESS_MODE_ALWAYS
    show()


func handle_key(event: InputEventKey) -> void:
    if not _current or event.echo:
        return
    var code := event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
    _current.handle_key(code, event.pressed)


func _physics_process(delta: float) -> void:
    if _current:
        _current.tick(delta)


func _finish(success: bool, errors: int) -> void:
    var id := _activity
    _current.hide()
    _current = null
    _activity = ""
    hide()
    process_mode = Node.PROCESS_MODE_DISABLED
    finished.emit(id, success, errors)
