extends Node
## 사건 단계는 현장에서 해야 할 일만 결정한다. 구매 순서와 게임 레벨은 독립이다.
signal save_failed

const Slot := preload("res://case/save_slot.gd")
var _slot := Slot.new()
var restored_from_backup: bool:
    get: return _slot.restored_from_backup
var save_blocked: bool:
    get: return _slot.save_blocked
var invalid_path: String:
    get: return _slot.invalid_path

enum Stage {NORMAL, CENSORED, MOBILITY, DETAIL, TRACE, RELEASED, SOLVED}
enum Clue {PLATE = 1, STRAP = 2, INVOICE = 4, TRACK = 8, READ = 16}
enum Site {HAT = 1, TUBE = 2, DRAIN = 4}

@export_group("단서별 보상 · 쇠판, 턱끈, 송장, 발자국, 판독")
const DEFAULT_STAMPS := [2, 2, 3, 3, 2]
const DEFAULT_XP := [15, 15, 25, 25, 20]
@export var stamp_reward := PackedInt32Array(DEFAULT_STAMPS)
@export var xp_reward := PackedInt32Array(DEFAULT_XP)
const Growth := preload("res://growth/state.gd")
var growth := Growth.new()
var stage := Stage.NORMAL
var evidence := 0
var solved := 0
var resume_x := 0.0
var resume_facing := 1.0
var original_street := false
var save_path := "user://postal_case_01.json"
var journal: RefCounted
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


func snapshot(x: float, facing := 1.0) -> Dictionary:
    return {"version": Slot.VERSION, "street_layout":2, "growth":growth.snapshot(),
            "stage":stage, "evidence":evidence, "solved":solved, "x":x, "facing":facing}


func save_at(x: float, facing := 1.0, manual: Slot.ManualSave = null) -> bool:
    var data := snapshot(x, facing)
    var committed: bool = journal.checkpoint(data, false, manual) if journal else _slot.save(save_path, data, _decode)
    if not committed:
        save_failed.emit()
        return false
    resume_x = x
    resume_facing = facing
    original_street = false
    return true


func restore() -> bool:
    var state := _decode(journal.current.first, true) if journal else _slot.restore(save_path, _decode)
    if state.is_empty():
        return false
    growth = state.growth
    stage = state.stage as Stage
    evidence = state.evidence
    solved = state.solved
    resume_x = state.x
    resume_facing = state.facing
    original_street = state.original_street
    return true


func _decode(data: Dictionary, allow_prologue := false) -> Dictionary:
    return decode_record(data, allow_prologue, stamp_reward, xp_reward)


## The journal validates old records without creating a scene node on a worker.
static func decode_record(data: Dictionary, allow_prologue: bool, stamps_by_clue := PackedInt32Array(DEFAULT_STAMPS),
        xp_by_clue := PackedInt32Array(DEFAULT_XP)) -> Dictionary:
    if not Slot.supported(data, true):
        return {}
    var layout = data.get("street_layout", 1)
    if typeof(layout) not in [TYPE_INT, TYPE_FLOAT] or (layout != 1 and layout != 2):
        return {}
    for key in ["stage", "evidence", "solved", "x"]:
        if typeof(data.get(key)) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(data[key]):
            return {}
        if key != "x" and data[key] != int(data[key]):
            return {}
    var step := int(data.stage)
    var items := int(data.evidence)
    var answers := int(data.solved)
    # Old saves have no facing. A bad optional pose must not cost a checkpoint.
    var side = data.get("facing", 1.0)
    var facing := -1.0 if typeof(side) in [TYPE_FLOAT, TYPE_INT] and side == -1 else 1.0
    if step == Stage.NORMAL and allow_prologue and data.version == Slot.VERSION and items == 0 and answers == 0:
        # A prologue walk has no earned features yet. Never import a forged loadout.
        return {"growth":Growth.new(), "stage":Stage.NORMAL, "evidence":0, "solved":0,
            "x":float(data.x), "facing":facing, "original_street":false}
    if step < Stage.CENSORED or step > Stage.SOLVED or answers < 0 or answers > 7:
        return {}
    var required := [0, 0, 3, 15, 31, 31, 31]
    var permitted := [0, 3, 15, 31, 31, 31, 31]
    if items & required[step] != required[step] or items & ~permitted[step]:
        return {}
    if (step < Stage.TRACE and answers != 0) or (step >= Stage.RELEASED and answers != 7):
        return {}
    var restored := Growth.new()
    if data.version == 1:
        var earned := 0
        var points := 0
        for i in 5:
            if items & (1 << i):
                earned += stamps_by_clue[i]
                points += xp_by_clue[i]
        restored.migrate_first(step, items, earned, points, [0,0,3,8,12,12,12][step])
    else:
        if not restored.restore(data.get("growth")):
            return {}
        if (step >= 2 and not restored.has("MOV_BASE")) or (step >= 3 and not restored.has("UI_LENS")) or (step >= 4 and not restored.has("SYS_PRESS")):
            return {}
    # 예전 기록에 골목의 다섯 기록이 없으면 첫 사건을 마친 것으로 잇는다.
    if step>=Stage.RELEASED and not restored.research.alley_ready():
        restored.research.inherit_until(1)
    elif (items & Clue.READ) and not restored.research.proved("ink"):
        restored.research.prove("strap")
        restored.research.prove("ink")
    return {"growth":restored, "stage":step, "evidence":items, "solved":answers,
            "x":float(data.x), "facing":facing, "original_street":layout == 1}


func reset_case() -> bool:
    if not Slot.clear(save_path, true):
        save_failed.emit()
        return false
    _slot = Slot.new()
    growth = Growth.new()
    stage = Stage.NORMAL
    evidence = 0
    solved = 0
    resume_x = 0.0
    resume_facing = 1.0
    original_street = false
    return true
