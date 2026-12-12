extends Sprite2D
## Icon과 광장 손님이 사용하는 원화. 위치, 크기, 좌우 반전은 구역에서 관리한다.
## 대사 한 줄에 손짓 한 번만 재생하고, 읽는 동안에는 다시 대기한다.

@export var poses: SpriteFrames
@export_range(0, 3, 0.05, "suffix:s") var idle_delay := 0.0
@export_range(1, 6, 0.1) var release_speed := 3.0

const Film = preload("res://growth/film/frames.tres")
var _action := &"idle"
var _frame := 0
var _elapsed := 0.0


func _ready() -> void:
    freeze_pose()


func freeze_pose() -> void:
    _action = &"idle"
    _frame = 0
    _elapsed = -idle_delay
    texture = poses.get_frame_texture(_action, 0)


func play_resident(delta: float, speaking: bool, new_line: bool, limited := false) -> void:
    if speaking and new_line and _action != &"talk":
        _action = &"talk"
        _frame = 0
        _elapsed = 0.0
    # 대사가 먼저 닫힌 경우에도 들어 올린 손이 제자리로 돌아오는 그림을 거친다.
    _elapsed += delta * (release_speed if _action == &"talk" and not speaking else 1.0)
    for i in poses.get_frame_count(_action):
        var duration := poses.get_frame_duration(_action, _frame) / poses.get_animation_speed(_action)
        if _elapsed < duration:
            break
        _elapsed -= duration
        _frame += 1
        if _frame == poses.get_frame_count(_action):
            _frame = 0
            _action = &"idle"
    var cell := _frame
    if limited:
        var size := poses.get_frame_count(_action)
        cell = Film.pose_index(_frame, size, Film.expressions) if _action == &"talk" else Film.loop_index(_frame, size, Film.expressions)
    texture = poses.get_frame_texture(_action, cell)
