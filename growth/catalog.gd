extends Resource
## 게임 버전과 복원 설계도. 이 원본을 수정해도 각 저장 파일의 구매 기록은 분리된다.
const METRE := 40.0
@export var levels: PackedInt32Array
@export var level_effects: PackedStringArray
@export var pixels: PackedInt32Array
@export var upgrades: Array[Resource]
@export var badges: Array[Resource]
@export var chatter: PackedStringArray
## 오토를 수리한 뒤 같은 거리에서 들리는 주민 이야기. 구역 순서대로 둔다.
@export var after_chatter: PackedStringArray
@export var comments: PackedStringArray
@export var reports: PackedStringArray
## 제보와 수첩 기록은 같은 순서다. 진행 중 제보의 저장 번호도 이 순서를 따른다.
@export var report_pages: PackedStringArray
@export var tuning: Array[Resource]

@export_group("우체국 골목 · 미세 파편")
@export var shard_walk := 300.0
@export var shard_seconds := 20.0
@export var shard_late_seconds := 30.0
@export var shard_limit := 6
@export var shard_reward := Vector2i(1, 8)

@export_group("자율 회수 태엽 · 단계별 범위와 보상")
## 범위는 px. 0은 현재 구역 전체, -1은 방문한 모든 구역.
@export var sweep_radius: PackedInt32Array
@export var sweep_seconds: PackedInt32Array
@export var sweep_stamps: PackedInt32Array
@export var sweep_xp: PackedInt32Array
@export var sweep_walk := 600.0
@export var high_five_seconds := 2.5
@export var chain_extension := 20.0

@export_group("동작과 연계")
@export var motion_reach := 1.3
@export var motion_shard_xp := 2
@export var motion_mail_seconds := 1.0
## 특급 배달 S등급: 이 속도로 쉬지 않고 가는 시간에 위층은 여유를 더한다.
@export var express_speed := 500.0
@export var express_climb := 1.5
@export var motion_sweep_walk := 480.0
@export var motion_catch_seconds := 3.5
@export var landing_window := 0.32
@export var apex_window_speed := 210.0
@export var precision_gain := 0.25
@export var linked_cooldown := 0.7

@export_group("검열 역습 · 복원 수 또는 레벨")
@export var breach_count: PackedInt32Array
@export var breach_level: PackedInt32Array
@export var breach_reward: Array[Vector2i]
@export_range(1, 12) var red_interval := 5
@export_range(1, 10) var red_stamps := 4
@export var report_xp_boost := 0.2

@export_group("현장 의뢰")
@export var commission_reward := Vector2i(2, 25)
@export var commission_seconds := 60.0
@export var commission_pairs: PackedStringArray

var _by_id: Dictionary[String, Resource] = {}


## Build once, after Godot has populated all three exported arrays. Keep the
## lookup with its resources so closing the game releases them together.
func item_index() -> Dictionary[String, Resource]:
    if not _by_id.is_read_only():
        for item in upgrades + badges + tuning:
            _by_id[item.id] = item
        _by_id.make_read_only()
    return _by_id
