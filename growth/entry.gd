extends Resource
@export var id: String
@export var title: String
@export_multiline var effect: String
@export var need: String
@export var also_need: String
@export var memo: String
@export var response: String
@export var level: int
@export var cost: int
@export var major_cue: bool
@export_group("튜닝 현장 효과")
@export_range(0, 10, 1) var field_at := 0
@export var field_use := ""
@export_group("첫 사용")
@export var trial_spot: String
@export_range(-2,6,1) var trial_district := -2
@export var trial_key: String
@export var trial_text: String
@export var trial_elsewhere: String
