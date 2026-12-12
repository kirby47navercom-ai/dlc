extends Node
## 단서는 한 번만 획득한다. 잔액은 획득 기록과 복원 단계에서 계산한다.
enum Stage {NORMAL, CENSORED, MOBILITY, DETAIL, TRACE, RELEASED, SOLVED}
enum Clue {PLATE = 1, STRAP = 2, INVOICE = 4, TRACK = 8, READ = 16}
enum Site {HAT = 1, TUBE = 2, DRAIN = 4}

@export_group("단서별 보상 · 쇠판, 턱끈, 송장, 발자국, 판독")
@export var stamp_reward := PackedInt32Array([2, 2, 3, 3, 2])
@export var xp_reward := PackedInt32Array([15, 15, 25, 25, 20])
@export_group("복원 1~3단계")
@export var prices := PackedInt32Array([3, 5, 4])
@export var thresholds := PackedInt32Array([30, 80, 100])
@export var achievements := PackedStringArray(["힘이 답이다", "고지대 수색", "진실의 해상도"])
@export var upgrades := PackedStringArray(["조사 표시와 이동", "선화와 단서 가방", "기송관 압력 역추적"])

var stage := Stage.NORMAL
var evidence := 0
var solved := 0
var resume_x := 0.0
var save_path := "user://postal_case_01.json"

var xp: int:
    get:
        return _earned(xp_reward)

var stamps: int:
    get:
        var total := _earned(stamp_reward)
        for i in clampi(stage - 1, 0, prices.size()):
            total -= prices[i]
        return total


func _earned(rewards: PackedInt32Array) -> int:
    var value := 0
    for i in rewards.size():
        if evidence & (1 << i):
            value += rewards[i]
    return value


func found(clue: int) -> bool:
    return (evidence & clue) == clue


func collect(clue: int) -> bool:
    var allowed := [0, 3, 12, 16, 0, 0, 0]
    if clue not in Clue.values() or found(clue) or not (allowed[stage] & clue):
        return false
    evidence |= clue
    return true


func can_repair() -> bool:
    if stage < Stage.CENSORED or stage > Stage.DETAIL:
        return false
    var step := stage - 1
    var needed := [Clue.PLATE, Clue.INVOICE, Clue.READ]
    return found(needed[step]) and stamps >= prices[step] and xp >= thresholds[step]


func repair() -> bool:
    if not can_repair():
        return false
    stage = (stage + 1) as Stage
    return true


func present(site: int, clue: int) -> bool:
    if stage != Stage.TRACE or not found(clue) or solved & site:
        return false
    var match_table := {Site.HAT: [Clue.PLATE, Clue.STRAP], Site.TUBE: [Clue.INVOICE], Site.DRAIN: [Clue.TRACK]}
    if not clue in match_table.get(site, []):
        return false
    solved |= site
    return true


func save_at(x: float) -> void:
    resume_x = x
    var data := {"version": 1, "stage": stage, "evidence": evidence, "solved": solved, "x": x}
    var file := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
    if not file:
        push_warning("사건 기록을 저장할 수 없어요.")
        return
    file.store_string(JSON.stringify(data))
    file.close()
    if DirAccess.rename_absolute(save_path + ".tmp", save_path) != OK:
        push_warning("사건 기록을 교체할 수 없어요.")


func restore() -> bool:
    if not FileAccess.file_exists(save_path):
        return false
    var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
    if not data is Dictionary or data.get("version") != 1:
        return false
    for key in ["stage", "evidence", "solved", "x"]:
        if typeof(data.get(key)) not in [TYPE_FLOAT, TYPE_INT]:
            return false
    var step := int(data.stage)
    var items := int(data.evidence)
    var answers := int(data.solved)
    if step < Stage.CENSORED or step > Stage.SOLVED or answers < 0 or answers > 7:
        return false
    var required := [0, 0, 3, 15, 31, 31, 31]
    var permitted := [0, 3, 15, 31, 31, 31, 31]
    if items & required[step] != required[step] or items & ~permitted[step]:
        return false
    if (step < Stage.TRACE and answers != 0) or (step >= Stage.RELEASED and answers != 7):
        return false
    stage = step as Stage
    evidence = items
    solved = answers
    resume_x = float(data.x)
    return true


func reset_case() -> void:
    stage = Stage.NORMAL
    evidence = 0
    solved = 0
    resume_x = 0.0
    if FileAccess.file_exists(save_path):
        DirAccess.remove_absolute(save_path)
