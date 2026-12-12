extends ColorRect
## 추리가 확정되는 순간의 전용 필름. 대사 시간과 분리한다.

signal finished
@export_range(0.45, 1.6, 0.01) var duration := 0.92
@export_range(0.2, 0.7, 0.01) var print_duration := 0.38
@export_range(0, 23) var key_pose := 15
@export var exposures := PackedInt32Array([1, 6, 10, 15, 24])
@export var graphite: ShaderMaterial
## 눈과 황동 걸쇠 소리, 적중 인장이 한 박자에 만난다.
@export_range(0.32, 0.5, 0.005) var strike_at := 0.395
var _length := 0.0
var _elapsed := 0.0
var _poses := 1
var _pose := -1


func _ready() -> void:
    hide()
    set_process(false)


func play(state: RefCounted) -> void:
    if state and not state.has("UI_RING"):
        return
    var level := 4 if not state else clampi(state.motion_stage(), 0, 4)
    _poses = clampi(exposures[level], 1, 24)
    _length = duration if _poses > 1 else print_duration
    _elapsed = 0.0
    _pose = -1
    var paint: int = 7 if not state else state.count_branch("GFX")
    material.set_shader_parameter("pixel", float(state.pixels()) if state else 1.0)
    material.set_shader_parameter("saturation", minf(1.0, paint / 3.0))
    material.set_shader_parameter("streaks", paint >= 3 and _poses > 1)
    material.set_shader_parameter("still", _poses == 1)
    $Press/Seal.material = graphite if paint == 0 else null
    if _poses > 1:
        $Aperture.pitch_scale = 0.92 / duration
        $Aperture.play()
    _step(0.0)
    show()
    set_process(true)


func _step(phase: float) -> void:
    var i := mini(int(phase * _poses), _poses - 1)
    var pose := key_pose if _poses == 1 else roundi(23.0 * i / (_poses - 1))
    if pose != _pose:
        material.set_shader_parameter("frame", pose)
        _pose = pose
    material.set_shader_parameter("phase", phase)
    var elapsed := phase - strike_at
    var fade := 1.0 - smoothstep(0.76, 0.85, phase)
    var paper := _poses == 1
    var amount := smoothstep(-0.062, 0.0, elapsed)
    $Press.modulate.a = (smoothstep(0.0, 0.09, phase) if paper else amount) * fade
    var zoom := lerpf(1.20, 0.935, amount) + 0.065 * smoothstep(0.0, 0.078, elapsed)
    $Press.scale = Vector2.ONE if paper else Vector2.ONE * zoom
    var rays: Sprite2D = $Press/Strike
    rays.visible = not paper and elapsed >= 0.0 and elapsed < 0.22
    if rays.visible:
        rays.scale = Vector2.ONE * lerpf(0.78, 1.12, smoothstep(0.0, 0.18, elapsed))
        rays.modulate.a = 1.0 - smoothstep(0.05, 0.22, elapsed)


func _process(delta: float) -> void:
    _elapsed += delta
    if _elapsed >= _length:
        finish()
    else:
        _step(_elapsed / _length)


func finish() -> void:
    if visible:
        cancel()
        finished.emit()


func cancel() -> void:
    $Aperture.stop()
    hide()
    set_process(false)
