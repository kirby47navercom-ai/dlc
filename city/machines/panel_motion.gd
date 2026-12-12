extends RefCounted
## 입력이나 게임 시간을 건드리지 않고 편집기에 놓인 위치에서 등장한다.
## 같은 장면을 즉시 다시 열 때도 시작점이 누적되지 않게 매번 원래 값을 되돌린다.

var _tween: Tween
var _duration := 0.0
var _rest := {}


func begin(host: Node, seconds: float, curve := Tween.TRANS_QUINT) -> void:
    reset()
    if seconds <= 0.0:
        return
    _duration = seconds
    _tween = host.create_tween().set_parallel()
    _tween.set_trans(curve).set_ease(Tween.EASE_OUT)


func reveal(part: Control, offset := Vector2.ZERO, spread := 1.0, delay := 0.0) -> void:
    if not _tween:
        return
    var wait := clampf(delay, 0.0, _duration * 0.8)
    var seconds := _duration - wait
    _rest[part] = [part.position, part.scale, part.modulate]
    if not offset.is_zero_approx():
        var end := part.position
        part.position += offset
        _tween.tween_property(part, "position", end, seconds).set_delay(wait)
    if not is_equal_approx(spread, 1.0):
        var full := part.scale
        part.scale *= spread
        _tween.tween_property(part, "scale", full, seconds).set_delay(wait).set_trans(Tween.TRANS_SINE)
    var opacity := part.modulate.a
    part.modulate.a = 0.0
    _tween.tween_property(part, "modulate:a", opacity, seconds).set_delay(wait).set_trans(Tween.TRANS_QUAD)


func reset() -> void:
    if _tween:
        _tween.kill()
        _tween = null
    for part: Control in _rest:
        var authored: Array = _rest[part]
        part.position = authored[0]
        part.scale = authored[1]
        part.modulate = authored[2]
    _rest.clear()
