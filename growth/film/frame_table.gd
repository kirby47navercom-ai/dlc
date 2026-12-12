extends Resource
## 각 열은 기본 기동, 동작 1, 2, 3, 5의 표시 컷 수. 0은 원본 전체.
## 재생 시간, 이동 거리, 접지 신호를 건드리지 않고 표시할 원화만 고른다.

@export var walk: PackedInt32Array
@export var run: PackedInt32Array
@export var idle: PackedInt32Array
@export var change: PackedInt32Array
@export var airborne: PackedInt32Array
@export var observe: PackedInt32Array
@export var wings: PackedInt32Array
@export var gesture: PackedInt32Array
@export_group("거리의 사람들")
@export_range(2, 24, 2) var crowd_steps := 4
@export_range(2, 12) var expressions := 4


func cuts(action: StringName, stage: int, total: int) -> int:
    if stage < 0:
        return 1
    var counts: PackedInt32Array
    match action:
        &"walk": counts = walk
        &"run": counts = run
        &"idle": counts = idle
        &"shift", &"ease", &"brake", &"turn", &"walk_turn", &"pivot": counts = change
        &"crouch", &"look", &"spring": counts = observe
        &"flight": counts = wings
        &"answer", &"owl_turn": counts = gesture
        _: counts = airborne
    return total if stage >= counts.size() or counts[stage] <= 0 else mini(total, counts[stage])


# 보행은 각 발의 첫 접지부터 독립적으로 나눈다. 달리기의 접지는 2번, 11번이다.
func sample(action: StringName, frame: int, total: int, stage: int) -> int:
    var count := cuts(action, stage, total)
    if count >= total:
        return frame
    if count <= 1:
        return 0 if action != &"run" else 2
    var offset := 2 if action == &"run" else 0
    if action in [&"walk", &"run", &"idle", &"flight", &"sail", &"rise", &"spring"]:
        return (loop_index(posmod(frame - offset, total), total, count) + offset) % total
    return pose_index(frame, total, count)


func loop_index(frame: int, total: int, count: int) -> int:
    if count >= total:
        return frame
    var step := floori(frame * float(count) / total)
    return ceili(step * float(total) / count)


func pose_index(frame: int, total: int, count: int) -> int:
    if count >= total:
        return frame
    if count < 2:
        return 0
    # 한 번만 재생하는 동작은 마지막 장면까지 보여 준다.
    var step := roundi(frame * float(count - 1) / (total - 1))
    return roundi(step * float(total - 1) / (count - 1))
