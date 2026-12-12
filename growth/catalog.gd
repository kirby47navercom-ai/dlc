extends Resource
## 게임 버전과 복원 설계도. 이 원본을 수정해도 각 저장 파일의 구매 기록은 분리된다.
const METRE := 40.0
@export var levels: PackedInt32Array
@export var level_effects: PackedStringArray
@export var pixels: PackedInt32Array
@export var upgrades: Array[Resource]
@export var badges: Array[Resource]
@export var chatter: PackedStringArray
@export var comments: PackedStringArray
@export var reports: PackedStringArray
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
