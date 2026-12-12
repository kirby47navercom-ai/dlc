extends Resource
## 게임 버전과 복원 설계도. 이 원본을 수정해도 각 저장 파일의 구매 기록은 분리된다.
@export var levels: PackedInt32Array
@export var level_effects: PackedStringArray
@export var pixels: PackedInt32Array
@export var upgrades: Array[Resource]
@export var badges: Array[Resource]
@export var chatter: PackedStringArray
@export var comments: PackedStringArray
@export var reports: PackedStringArray
@export var tuning: Array[Resource]
