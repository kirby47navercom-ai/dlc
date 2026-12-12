extends Node2D
## 원화의 고정핀을 기준으로 맞춘 두 개의 독립된 ComfyUI 필름.
signal latched
signal vented

@export_range(0.12, 0.46, 0.01, "suffix:s") var stroke_time := 0.21
@export_range(0.04, 0.28, 0.01, "suffix:s") var valve_lag := 0.12
@export_range(0.08, 0.38, 0.01, "suffix:s") var needle_time := 0.22
@export_range(0, 4) var needle_rebound := 2
@onready var valve: Sprite2D = $Valve
@onready var needle: Sprite2D = $Needle
var _stroke: Tween


func set_released(released: bool) -> void:
    if _stroke:
        _stroke.kill()
    $Puff.emitting = false
    valve.frame = valve.hframes * valve.vframes - 1 if released else 0
    needle.frame = needle.hframes * needle.vframes - 1 if released else 0


func pull(quick: bool, restored: bool) -> void:
    set_released(false)
    var rate := 0.5 if quick else 1.0
    var last := needle.hframes * needle.vframes - 1
    _stroke = create_tween()
    _stroke.tween_property(valve, "frame", valve.hframes * valve.vframes - 1, stroke_time * rate).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _stroke.tween_callback(latched.emit)
    _stroke.tween_interval(valve_lag * rate)
    if restored:
        _stroke.tween_callback($Puff.restart)
    _stroke.tween_callback(vented.emit)
    _stroke.tween_property(needle, "frame", last, needle_time * rate).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
    if restored and needle_rebound:
        _stroke.tween_property(needle, "frame", maxi(0, last-needle_rebound), 0.055 * rate)
        _stroke.tween_property(needle, "frame", last, 0.07 * rate)
