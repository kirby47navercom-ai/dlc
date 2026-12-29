extends Control
## 접시에서 들린 소리를 같은 시간 눈금에 새긴다. 소리를 꺼도 종이에 남는 기록은 같다.
@export var sample: AudioStreamWAV
@export var ink := Color("155555")
@export var head := Color("b54622")
@export_range(0.4, 1.8, 0.01) var span := 1.06
@export_range(16, 64) var teeth := 42
var peaks := PackedFloat32Array()
var _cursor := 1.0
var _sweep: Tween


func _measure() -> void:
    if not peaks.is_empty():
        return
    var pcm := sample.data
    peaks.resize(teeth)
    var peak := 1.0
    var total := roundi(sample.mix_rate * span)
    for i in mini(pcm.size() / 2, total):
        var value := absf(pcm.decode_s16(i * 2))
        var bin := i * teeth / total
        peaks[bin] = maxf(peaks[bin], value)
        peak = maxf(peak, value)
    for i in teeth:
        peaks[i] = sqrt(peaks[i] / peak)


func reveal(still: bool) -> void:
    _measure()
    if _sweep:
        _sweep.kill()
    _advance(1.0 if still else 0.0)
    if not still:
        _sweep = create_tween()
        _sweep.tween_method(_advance, 0.0, 1.0, span)


func _advance(value: float) -> void:
    _cursor = value
    queue_redraw()


func _draw() -> void:
    if peaks.is_empty():
        return
    var step := size.x / teeth
    var y := size.y * 0.5
    draw_line(Vector2(0, y), Vector2(size.x, y), Color(ink, 0.45), 1.6)
    for i in teeth:
        var p := Vector2((i + 0.5) * step, y)
        var h := Vector2(0, maxf(1.3, peaks[i] * y))
        draw_line(p - h, p + h, ink if i < teeth * _cursor else Color(ink, 0.25), step * 0.66, true)
    if _cursor < 1.0:
        var x := _cursor * size.x
        draw_line(Vector2(x, 0), Vector2(x, size.y), head, 2.6)
