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
