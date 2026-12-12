extends Node
## 사건 단계는 현장에서 해야 할 일만 결정한다. 구매 순서와 게임 레벨은 독립이다.
enum Stage {NORMAL, CENSORED, MOBILITY, DETAIL, TRACE, RELEASED, SOLVED}
enum Clue {PLATE = 1, STRAP = 2, INVOICE = 4, TRACK = 8, READ = 16}
enum Site {HAT = 1, TUBE = 2, DRAIN = 4}

@export_group("단서별 보상 · 쇠판, 턱끈, 송장, 발자국, 판독")
@export var stamp_reward := PackedInt32Array([2, 2, 3, 3, 2])
@export var xp_reward := PackedInt32Array([15, 15, 25, 25, 20])
const Growth := preload("res://growth/state.gd")
var growth := Growth.new()
var stage := Stage.NORMAL
var evidence := 0
var solved := 0
var resume_x := 0.0
var save_path := "user://postal_case_01.json"
var stamps: int:
    get: return growth.stamps
var xp: int:
    get: return growth.xp


func found(clue: int) -> bool:
    return (evidence & clue) == clue


func collect(clue: int) -> bool:
    var allowed := [0,3,12,16,0,0,0]
    if clue not in Clue.values() or found(clue) or not (allowed[stage] & clue):
        return false
    evidence |= clue
    var i := [1,2,4,8,16].find(clue)
    growth.earn(stamp_reward[i], xp_reward[i], true)
    growth.badge(["ACH_PUSH","","ACH_ROOF","","ACH_READ"][i])
    sync()
    return true


func sync() -> void:
    if stage == Stage.CENSORED and found(3) and growth.has("MOV_BASE"):
        stage = Stage.MOBILITY
    if stage == Stage.MOBILITY and found(15) and growth.has("UI_LENS"):
        stage = Stage.DETAIL
    if stage == Stage.DETAIL and found(31) and growth.has("SYS_PRESS"):
        stage = Stage.TRACE


func next_feature() -> String:
    for id in ["MOV_BASE","UI_LENS","UI_RING","SYS_PRESS"]:
        if not growth.has(id):
            return id
    return ""


func can_repair() -> bool:
    return (stage == Stage.CENSORED and found(3)) or (stage == Stage.MOBILITY and found(15)) or (
        stage == Stage.DETAIL and found(31))


func present(site: int, clue: int) -> bool:
    if stage != Stage.TRACE or not found(clue) or solved & site:
        return false
    var match_table := {Site.HAT: [Clue.PLATE, Clue.STRAP], Site.TUBE: [Clue.INVOICE], Site.DRAIN: [Clue.TRACK]}
    if not clue in match_table.get(site, []):
        growth.runs.missed = true
        return false
    solved |= site
    if solved == 7 and not growth.runs.get("missed",false):
        growth.badge("ACH_ZERO")
    return true


func save_at(x: float) -> void:
    resume_x = x
    var data := {"version": 2, "growth":growth.snapshot(), "stage": stage, "evidence": evidence, "solved": solved, "x": x}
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
    if not data is Dictionary or (data.get("version") != 1 and data.get("version") != 2):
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
    var restored := Growth.new()
    if data.version == 1:
        var earned := 0
        var points := 0
        for i in 5:
            if items & (1 << i):
                earned += stamp_reward[i]
                points += xp_reward[i]
        restored.migrate_first(step, items, earned, points, [0,0,3,8,12,12,12][step])
    else:
        if not restored.restore(data.get("growth")):
            return false
        if (step >= 2 and not restored.has("MOV_BASE")) or (step >= 3 and not restored.has("UI_LENS")) or (step >= 4 and not restored.has("SYS_PRESS")):
            return false
    growth = restored
    stage = step as Stage
    evidence = items
    solved = answers
    resume_x = float(data.x)
    return true


func reset_case() -> void:
    growth = Growth.new()
    stage = Stage.NORMAL
    evidence = 0
    solved = 0
    resume_x = 0.0
    if FileAccess.file_exists(save_path):
        DirAccess.remove_absolute(save_path)
