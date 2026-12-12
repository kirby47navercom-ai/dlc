extends Node
## 장면 안에서 해당 구역을 골라 편집한다. 한 줄마다 ‘화자|대사’ 한 쌍을 적는다.
## 검열로 바뀐 거짓말에는 ‘!토비|…’처럼 화자 앞에 !를 붙인다.

@export_group("구역과 사건")
@export var region: String
@export var title: String
@export var speaker: String

@export_group("조사")
@export_multiline var intro: String
@export_multiline var talk: String
@export_multiline var ask: String
@export_multiline var solved: String
@export_multiline var restored: String
@export_multiline var after: String

@export_group("현장 단서")
## 이름, 발견 대사, 가방 메모의 순서를 일치시킨다.
@export var clue_names: PackedStringArray
@export var clues: PackedStringArray
@export var notes: PackedStringArray
## 두 단서의 관계를 보여 주는 가방 요약문.
@export var link: String

@export_group("재방문")
@export_multiline var bonus: String
@export_multiline var diary: String
@export_multiline var echo: String
@export_multiline var journal: String
