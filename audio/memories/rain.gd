extends AudioStreamPlayer
## 빗소리는 기억이 보이는 만큼 열린다. 소리를 구분해야 할 때는 이 채널만 걷어낸다.
@export_range(.02,1.2,.01,"suffix:s") var fade := .24
@onready var _level := volume_linear
var _target := 0.


func _ready() -> void:
    volume_linear = 0.
    set_process(false)


func listen(wet: float) -> void:
    _target = _level * clampf(wet,0.,1.)
    if is_equal_approx(_target,volume_linear): return
    if _target>0. and not playing: play()
    set_process(true)


func _process(delta: float) -> void:
    volume_linear = move_toward(volume_linear,_target,delta*_level/fade)
    if is_equal_approx(volume_linear,_target):
        if _target==0.: stop()
        set_process(false)
