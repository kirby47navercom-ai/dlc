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

@export_group("뒤늦게 찾은 수집품")
## 원래 대화에서 달라지는 한 줄만 화자와 함께 적는다.
## 중앙역·주조소에서 금고의 두 번째 번호를 찾았을 때.
@export var echo_pair: String
## 저자의 뜻을 확인한 뒤의 일지 답변. 온실은 노라의 마지막 말이다.
@export var diary_known: String
## 주조소 수레의 행선지나 승강장 기록의 결재를 이미 확인한 경우.
@export var journal_known: String
## 시민 기록을 돌려준 뒤 수취인 이름을 찾았을 때.
@export var bonus_returned: String
## 인쇄소 필름에서 레오가 정정지를 펴겠다고 말한 뒤에만 듣는다.
@export_multiline var bonus_promised: String

@export_group("오토를 수리하러 가는 길")
@export_multiline var quiet_echo: String
@export_multiline var quiet_bonus: String
@export_multiline var quiet_journal: String
@export_multiline var quiet_diary: String
