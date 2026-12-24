extends Resource
## 여섯 기록과 세 설명을 비교한다. 정답 위치는 원본 순서와 다르게 배치한다.
@export var title: String
## 처음에는 관찰한 현상만 적는다. 해당 물증을 입증하면 제목을 되찾는다.
@export var title_before: String
@export var title_proof: String
@export var region: String
@export var pages: Array[Resource]
@export var hypotheses: PackedStringArray
@export_range(0,2) var supported := 2
@export_multiline var conclusion: String
@export var restored: String
@export_group("붉은 실")
@export var assumption: String
## 탐정이 적은 메모가 아니라 거리에서 들은 소문이면 켠다.
@export var rumor := false
@export var contrast: String
@export var revision: String
@export var nudge: String
@export var origin: String
@export var evidence: String
@export var old_records: PackedStringArray
@export var new_records: PackedStringArray


func heading(research: RefCounted) -> String:
    if title_before and title_proof and not research.proved(title_proof):
        return title_before
    return title
