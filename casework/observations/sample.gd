@tool
extends Resource
## 수첩의 기존 계측기에 끼우는 현물. 제목과 두 단계 도움말도 장면에서 함께 편집한다.
@export_enum("stamp","spectrum","clock","film","balance") var kind: String
## 앞선 사건에서 되찾은 기능의 증거 ID.
@export var source: String
@export var title: String
@export_multiline var task: String
@export_multiline var memo: String
@export_multiline var tip: String
@export_multiline var hint: String
## 먹지 6칸, 광원 두 개, 시곗조각, 필름 두 줄의 이름과 자막, 또는 저울 시료.
@export var labels: PackedStringArray
## 먹지의 양각, 투영판 두 장과 틀의 비트, 시계의 양 끝 표식, 필름 위치, 또는 시료 무게.
@export var marks: PackedInt32Array
## 먹지 채취 위치(비트), 광학 판정 방식, 시작과 끝 홈, 저울 고정추와 시료 수.
@export var rule: PackedInt32Array
## 영사대에서 각 순간을 대표하는 현장 물증. 왼쪽부터 여섯 장.
@export var frames: Array[Texture2D] = []
