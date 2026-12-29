extends Node
## 기계별 안내와 선택지를 인스펙터에서 바꾼다.
@export var section: String
@export var heading: String
@export var question: String
## Place the comparison beside the evidence only after making the measurement.
@export var compare: String
@export var clue: String
## 첫 오답에는 까닭만 말한다. 비워 두면 correction을 바로 쓴다.
@export var doubt: String
@export var correction: String
@export var result: String
@export var adjust: String
@export var accept: String
@export var options := PackedStringArray()
@export var answer := 0
## Devices that arrange their options keep the place of each one instead of a single answer.
@export var places := PackedInt32Array()
## What answers each wrong option. A device may add further cases at the end.
@export var replies := PackedStringArray()
## The last help line of an arrangement.
@export var reveal: String

@export_group("계측기 마감")
@export var metal := Color("ffd88c")
@export var plate := Color("343738")
@export var mirror := false
