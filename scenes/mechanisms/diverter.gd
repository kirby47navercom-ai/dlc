extends Node2D
## 선로 세 칸을 영상의 첫째, 가운데, 마지막 자세와 맞춘다.
@export var notches := Vector3i(0,10,20)
@export_range(0.07, 0.3, 0.01, "suffix:s") var shift_time := 0.135
@export_range(0.04, 0.15, 0.005, "suffix:s") var lock_time := 0.105
@onready var lever: Sprite2D = $Lever
var _track := 0
var _move: Tween


func set_track(index: int, animate: bool, restored := true) -> void:
    if _move:
        _move.kill()
    _track = index
    var target := notches[index]
    if not animate:
        lever.frame = target
        return
    var nudge := signi(target - lever.frame) if restored and index == 1 else 0
    _move = create_tween()
    _move.tween_property(lever, "frame", target+nudge, shift_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    if nudge:
        _move.tween_property(lever, "frame", target, 0.055)


## 녹슨 레버가 가운데 홈까지 내려간 비율만큼 선다.
func strain(part: float, animate: bool) -> void:
    if _move:
        _move.kill()
    _track = 1
    var target := roundi(lerpf(notches.x, notches.y, part))
    if not animate:
        lever.frame = target
        return
    _move = create_tween()
    _move.tween_property(lever, "frame", target, shift_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func lock_track() -> void:
    if _move:
        _move.kill()
    var target := notches[_track]
    var stop := mini(target+1, notches.z)
    _move = create_tween()
    _move.tween_property(lever, "frame", stop, lock_time*0.66)
    _move.tween_property(lever, "frame", target, lock_time*0.34)
