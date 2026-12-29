extends Resource
## 같은 관찰에 대한 두 설명. basis의 첫 항목만 이번 질문의 근거가 된다.
@export var question: String
@export_multiline var observation: String
@export var consistent: String
@export var alternative: String
## A matched pair of short, localizable phrases. Always mark both or neither.
@export var contrasts: PackedStringArray
@export_multiline var contradiction: String
@export_multiline var hint: String
@export var basis: PackedStringArray
@export var evidence_prompt: String
## 선택한 근거별로 왜 부족한지 적는다. 첫 칸(정답)은 비워 둔다.
@export var objections: PackedStringArray
