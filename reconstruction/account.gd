extends Resource
## 이 단락의 목격담과 반증. 화면 좌표는 같은 이름의 현장 씬에 있다.
@export var headline: String
@export var place: String
@export var deep := false
@export_file("*.tscn") var street: String
@export_file("*.webp") var film: String
@export_range(0,4,1) var focus_line:=1
@export_group("수첩 대조")
@export var related: String
@export var comparison: String
@export_group("현장 복원")
@export var channels: PackedStringArray
@export var effects: PackedStringArray
@export var stations: PackedStringArray
@export var findings: PackedStringArray
@export var exhibits: Array[Texture2D]
@export var devices: PackedStringArray
@export var instructions: PackedStringArray
@export var landmarks: PackedStringArray
@export var hints: PackedStringArray
@export_group("증언")
@export_multiline var start: String
@export_multiline var a: String
@export_multiline var b: String
@export_multiline var c: String
@export_multiline var finish: String
## 물증을 보고 이미 말을 거둔 증인의 답변. 원 대화와 같은 줄을 교체해 장면 시점을 지킨다.
@export var admitted: String
@export var admitted_end: String
## 마지막 대화에서 위 답변으로 바꿀 줄. 0부터 센다.
@export var admitted_line := 1
@export_group("추론")
@export var question: String
@export var claims: PackedStringArray
@export var why: PackedStringArray
@export var asks: PackedStringArray
@export var cards: PackedStringArray
@export var tips: PackedStringArray
@export_group("반대신문")
@export var challenge: String
@export var options: PackedStringArray
@export var remarks: PackedStringArray
@export_multiline var reply: String
## Excuses heard after the first is answered. Each holds only the four fields above.
@export var further: Array[Resource]
@export_group("장치 원본")
@export var voices: PackedStringArray
@export var original: PackedStringArray
@export var edited: PackedStringArray
