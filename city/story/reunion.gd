extends Node2D
## 노라의 질문에 시간이 멈췄다가 오토의 답이 들어오면 고개를 맞댄다.
## 월드 좌표와 SD 캐릭터 재생 상태는 바꾸지 않는다.

@export var sheets: Array[Texture2D]
@export_range(0.12, 0.6, 0.01) var dissolve := 0.24
@export_range(1, 23) var listening := 2
@export_range(12., 30.) var fps := 24.0
var frame := -1
var _cadence := 1
var _from := 0
var _to := 0
var _elapsed := 0.0
var _entrance := 0.0
var _finish := false


func _ready() -> void:
    stop()


func stop() -> void:
    hide()
    set_process(false)
    frame = -1


func begin(state: RefCounted) -> void:
    var grade: float = clampf(float(state.count_branch("GFX")) / 3.0,0.0,1.0) if state else 1.0
    var stage: int = clampi(state.motion_stage(),0,4) if state else 4
    _cadence = [0,6,4,2,1][stage]
    var block: float = state.pixels() if state else 1.0
    $Friends.material.set_shader_parameter("pixel",block)
    $Friends.material.set_shader_parameter("pigment",grade)
    $Sky.material.set_shader_parameter("detail",grade)
    $Sky.material.set_shader_parameter("daylight",1.0 if not state or state.has("GFX_05") else 0.42)
    _entrance = dissolve if state and not state.has("UI_GUIDE") else 0.0
    _from = 0
    _to = listening if _cadence else 0
    _elapsed = 0.0
    _finish = false
    show()
    set_process(true)
    _process(0.0)


func answer() -> void:
    _finish = true
    _from = maxi(0,frame)
    _to = 24*sheets.size()-1
    _elapsed = 0.0
    set_process(true)
    _process(0.0)


func _expose(next: int) -> void:
    if frame == next:
        return
    frame = next
    var sheet := sheets[frame / 24]
    if $Friends.texture != sheet:
        $Friends.texture = sheet
    $Friends.frame = frame % 24


func _process(delta: float) -> void:
    _entrance += delta
    _elapsed += delta
    modulate.a = smoothstep(0.0,dissolve,_entrance)
    if _cadence == 0:
        _expose(27 if _finish else 0)
    else:
        var elapsed_frames := floori(_elapsed * fps)
        var count := _from + elapsed_frames
        _expose(_to if count >= _to else _from + (elapsed_frames / _cadence)*_cadence)
    if _entrance >= dissolve and (frame == _to or _cadence == 0):
        set_process(false)
