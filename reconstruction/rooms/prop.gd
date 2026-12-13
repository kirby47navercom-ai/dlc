@tool
extends Node2D
## 배치 기준은 바닥. 서랍 속 필름과 동일한 칸을 사용하고 실제로 움직일 때만 재생한다.
@export var rest_frame:=0
@export_range(.25,5,.01) var length:=1.60
@export var auto:=false
@export var hold_last:=false
@export_range(0.0,1.0,.01) var preview:=0.0:
    set(value):
        preview=value
        if is_node_ready() and Engine.is_editor_hint():_pose(value)
var _clock:=0.0
var playing:=false
var frozen:=false


func _ready() -> void:
    if Engine.is_editor_hint():
        _pose(preview)
    else:
        $Icon.frame=rest_frame
        playing=auto
        set_process(playing)


func _pose(f:float) -> void:
    $Icon.frame=roundi(clampf(f,0,1)*($Icon.hframes*$Icon.vframes-1))


func wind() -> void:
    if $Icon.hframes*$Icon.vframes<=1:return
    _clock=0
    set_process(true)
    playing=true
    _pose(0)


func finish() -> void:
    if hold_last:
        playing=false
        set_process(false)
        _pose(1.0)


func _process(delta:float) -> void:
    if not playing or frozen or Engine.is_editor_hint():return
    _clock+=delta
    _pose(_clock/length)
    if _clock>=length:
        if auto:
            _clock=fmod(_clock,length)
        else:
            if not hold_last:$Icon.frame=rest_frame
            playing=false
            set_process(false)
