extends Node
## 자식 노드는 하역 골목부터 의회 탑까지 사건 순서대로 둔다.
## 화자 이름과 대사를 | 로 나눠 한 줄에 한 마디씩 적는다.

@export_group("우체국에 남은 기록")
@export_multiline var delivery: String
@export_multiline var safe: String

@export_group("마지막 도장 이후")
@export_multiline var finale: String
@export_multiline var square: String
@export_multiline var repair: String
@export_multiline var bench: String

@export_group("반송 의뢰")
@export var archive: String
@export var hypothesis: PackedStringArray
@export var findings: PackedStringArray
@export_multiline var understood: String
@export_group("첫 현장의 물증")
@export var proof_prompt: String
@export var proof_question: String
@export var proof_names: PackedStringArray
@export var proof_wrong: PackedStringArray


func conclusion(record: Node) -> int:
    if record.level == 7:
        return 3
    if record.has("5:asked"):
        return 2
    return 1 if record.has("4:won") or record.growth.research.proved("punch") else 0
