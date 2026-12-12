extends Node2D
## 탐정 발밑이 원점이다. 부엉이의 원래 추종과 날갯짓을 유지하고 목표 위치만 바꾼다.
var _marks: Node2D
var _line := 0
var _start := Vector2.ZERO
var _target := Vector2.ZERO
var _value := Vector2.ZERO
var _progress := 1.0
var _duration := 0.5


func start(track: Node2D, base: Vector2) -> void:
    _marks = track
    _value = base
    _target = base
    _line = 0
    advance()


func advance() -> void:
    if not _marks:
        return
    _line += 1
    for cue in _marks.get_children():
        if cue is Marker2D and cue.line == _line:
            _start = _value
            _target = Vector2(absf(cue.position.x), cue.position.y)
            _duration = maxf(cue.seconds,0.05)
            _progress = 0.0
            break


func stop() -> void:
    _marks = null
    _progress = 1.0


func distance(base: Vector2, delta: float) -> Vector2:
    if not _marks:
        return base
    _progress = minf(1.0,_progress + delta / _duration)
    _value = _start.lerp(_target,smoothstep(0.0,1.0,_progress))
    return _value
