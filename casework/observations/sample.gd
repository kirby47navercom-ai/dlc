@tool
extends Resource
## 수첩의 기존 계측기에 끼우는 현물. 제목과 두 단계 도움말도 장면에서 함께 편집한다.
@export_enum("stamp","spectrum","clock","film","balance","watch","stencil","sextant","magnet","lamps","address","joints","pulse","pipe","order","overlay","mirror") var kind: String
## 같은 작업판에 올리는 실제 종이와 천공 테이프.
@export_enum("standard","timetable","perforations","notches","punch","drum","handoff","side_light","mask","sextant","circuit","signal","patrol","treads","cut","sync") var face := "standard"
## 장치에 끼우는 계측판. 각 장면에서 배치와 조작 영역을 함께 편집한다.
@export var insert: PackedScene
## 손으로 조작하는 전용 실험. 비워 두면 기본 계측 도구의 규칙을 사용한다.
@export var device: Script
## 오직 구판에서 진행 중이던 실험을 열 때만 쓰는 실물.
@export var previous: Resource
## 앞선 사건에서 되찾은 기능의 증거 ID.
@export var source: String
@export var title: String
@export_multiline var task: String
@export_multiline var memo: String
@export_multiline var tip: String
@export_multiline var hint: String
## 두 단계 실험의 둘째 단계에서 쓰는 도움말. 비우면 위의 두 문장을 그대로 쓴다.
@export_multiline var late_tip: String
@export_multiline var late_hint: String
## 회중시계의 시각과 원인 후보, 먹지 6칸, 광원 두 개, 시곗조각, 필름 두 줄의 이름과 자막, 또는 저울 시료.
@export var labels: PackedStringArray
## 선택한 표본과 함께 바뀌는 수첩 왼쪽 원본 그림.
@export var specimens: Array[Texture2D]
## 회중시계의 시각·원인 정답 번호, 먹지의 양각, 투영판 두 장과 틀의 비트, 시계의 양 끝 표식, 필름 위치, 또는 시료 무게.
@export var marks: PackedInt32Array
## 회중시계 시각 후보 수, 먹지 채취 위치(비트)와 천공 견본 또는 흠집별 쐐기 방향(-1은 없음), 광학 판정 방식, 시작과 끝 홈, 저울 고정추와 시료 수.
@export var rule: PackedInt32Array
## 영사대에서 각 순간을 대표하는 현장 물증. 왼쪽부터 여섯 장.
@export var frames: Array[Texture2D] = []


func fits(slot: String) -> bool:
    if device: return slot==kind
    match slot:
        "stamp": return kind in ["stamp","magnet","address","pulse"]
        "spectrum": return kind in ["spectrum","watch","stencil","sextant","lamps"]
        "pipe": return kind=="joints"
    return kind==slot
