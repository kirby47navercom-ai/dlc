extends Resource
## 원본과 위조 우편은 각인|소인|기록 순이다. 두 단서가 모두 같은 한 쌍이 정답이다.
@export var files: Array[Resource]
@export_group("번지는 수첩")
@export var sent: PackedStringArray
@export var received: PackedStringArray

const BRANCHES := {"MOV":"조작", "SYS":"시스템", "UI":"편의", "GFX":"그래픽", "ECO":"성장", "ANI":"동작"}
const TOOLS := {"MOV":"와이어", "SYS":"잔상", "UI":"확대경", "GFX":"분광경", "ECO":"선별기", "ANI":"영사기"}


func matches(a: int, b: int) -> bool:
    var original := sent[a].split("|")
    var receipt := received[b].split("|")
    return original[0] == receipt[0] and original[1] == receipt[1]


func location(state, i: int) -> String:
    var file: Resource = files[i]
    if state.has("ACH_COUNTER%d" % (i + 1)):
        return file.keepsake
    if i != state.pending_case():
        return "먼저 ‘%s’ 사건을 해결한다." % files[i - 1].title
    if state.has("ACH_FINAL") and not state.has("SYS_OWL"):
        return "부엉이를 수리한 뒤 수사를 이어간다."
    if state.case_ready(i):
        return "%s   ·   역에서 오른쪽, 주민 너머의 붉은 봉투" % file.region
    return "기능 %d개 복원 또는 Lv. %d 달성" % [state.CATALOG.breach_count[i],state.CATALOG.breach_level[i]]
