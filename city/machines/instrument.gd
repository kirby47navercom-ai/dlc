extends Node
## 기계별 안내와 선택지를 인스펙터에서 바꾼다.
@export var section: String
@export var heading: String
@export var question: String
@export var clue: String
@export var correction: String
@export var result: String
@export var adjust: String
@export var accept: String
@export var options := PackedStringArray()
@export var answer := 0

@export_group("계측기 마감")
@export var metal := Color("ffd88c")
@export var plate := Color("343738")
@export var mirror := false
