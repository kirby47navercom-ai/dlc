extends Sprite2D
## 개별 동작의 재생 시간과 장 수를 씬에서 바꿀 수 있다. 실제 움직임은 시트의 원화에 있다.
@export_range(0.08, 2.0, 0.01, "suffix:s") var duration := 0.60
## 주변 장치만 사용하는 대기 시간. 복원 시 서로 다른 박자로 다시 가동한다.
@export_range(0.0, 12.0, 0.05, "suffix:s") var rest_time := 0.0
@export_range(0.0, 1.0, 0.01) var phase := 0.0
## 인물이 지나갈 때 유리에는 투명도, 철제 본체에는 명암만 준다. 조사 상태와 접지 그림자는 유지한다.
@export var crossing_tint := Color.WHITE
@onready var _base_tint := self_modulate
var _playback: Tween
var _idle := 0.0


func clear_silhouette(body: Vector2) -> void:
    if crossing_tint == Color.WHITE:
        return
    var bounds := get_rect()
    var gap := (to_local(body) - bounds.get_center()).abs() / (bounds.size * 0.5)
    var clear := smoothstep(0.55, 1.2, maxf(gap.x, gap.y))
    self_modulate = _base_tint * crossing_tint.lerp(Color.WHITE, clear)


func wind_clock(elapsed: float) -> void:
    if _playback and _playback.is_running():
        return
    var cycle := duration + rest_time
    _idle = fposmod(_idle + elapsed, cycle)
    var at := fposmod(_idle + phase * cycle, cycle)
    frame = roundi((hframes * vframes - 1) * at / duration) if at < duration else 0


func reset(at_end := false) -> void:
    if _playback:
        _playback.kill()
    frame = hframes * vframes - 1 if at_end else 0


func play_once(speed := 1.0, hold := false, backwards := false) -> void:
    reset(backwards)
    _playback = create_tween()
    var target := 0 if backwards else hframes * vframes - 1
    _playback.tween_property(self, "frame", target, duration / speed)
    if not hold:
        _playback.tween_callback(_rest)


## 도착 직후 다시 타면 닫히던 칸에서 바로 방향을 바꾼다.
func reopen() -> float:
    if _playback:
        _playback.kill()
    var last := hframes * vframes - 1
    var left := maxf(0.08, duration * (1.0 - float(frame) / last))
    _playback = create_tween()
    _playback.tween_property(self, "frame", last, left).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    return left


func _rest() -> void:
    frame = 0
    _idle = -phase * (duration + rest_time) + duration
