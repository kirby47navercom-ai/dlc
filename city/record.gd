extends Node
## 도시 탐색의 영속 상태. 사건 진도와 게임 복원 상태를 함께 저장한다.
signal save_failed

const Slot := preload("res://case/save_slot.gd")
const LastProof := preload("res://city/story/negative/exposure.gd")
var _slot := Slot.new()
var _pending: Slot.Pending
var restored_from_backup: bool:
    get: return _slot.restored_from_backup
var save_blocked: bool:
    get:
        if _pending:
            _finish_checkpoint()
        return _slot.save_blocked
var invalid_path: String:
    get:
        if _pending:
            _finish_checkpoint()
        return _slot.invalid_path

const LAST_LEVEL := 7
const REWARDS := {"npc": 2, "a": 2, "b": 2, "won": 4}
const ADVANCES := {"cups": "3", "punch": "4"}
const ADVANCE := 2
const RARE := [
    "0:diary", "1:diary", "2:diary", "3:diary",
    "0:chest", "1:chest", "2:chest", "3:chest", "4:chest",
    "0:delivery", "0:safe", "1:echo", "2:echo", "1:heat", "2:heat"
]
const POST_OFFICE := ["0:npc", "0:a", "0:b", "0:won"]

var zone := 1
var level := 1
var save_path := "user://postal_case_01.json.city"
var journal: RefCounted
var flags := {}
var resume_at := {}


const Growth := preload("res://growth/state.gd")
var growth := Growth.new()


func _init() -> void:
    # Standalone city scene starts with the first case completed.
    growth.migrate_city(1,{},0,0,100)
    growth.research.inherit_until(1)


func _ready() -> void:
    set_process(false)


func _exit_tree() -> void:
    _finish_checkpoint()


func _process(_delta: float) -> void:
    if _finish_checkpoint(false):
        set_process(false)


func has(tag: String) -> bool:
    return tag in POST_OFFICE or flags.get(tag, false)


func advance_postage(page: String) -> bool:
    if not ADVANCES.has(page):return false
    var district: String = ADVANCES[page]
    if has(district + ":won") or not mark(district + ":advance"):return false
    growth.earn(ADVANCE, 0)
    return true


func mark(tag: String) -> bool:
    if tag.is_empty() or has(tag):
        return false
    flags[tag] = true
    if tag in RARE:
        growth.earn(3 if tag == "0:delivery" else 1, 15 if tag in ["0:delivery","0:safe"] else 10)
        growth.rare = count_rare()
        growth.completion()
    elif tag.length() >= 3 and tag[1] == ":" and tag[0] in "123456":
        var key := tag.substr(2)
        if key in REWARDS:
            var clue := key in ["a","b"]
            # 초반 구역의 두 단서를 모두 실어 보내면 첫 왕복분을 한 번만 돌려준다.
            # 걸어온 거리와 전차 탑승 여부에 관계없이 두 번째 단서에 합산한다.
            var pair := clue and tag[0] in "123" and growth.research.proved("tube") \
                    and has(tag[0]+":a") and has(tag[0]+":b")
            var paid := ADVANCE if key == "won" and has(tag[0] + ":advance") else 0
            growth.earn(REWARDS[key]-paid+(2 if pair else 0),10*REWARDS[key],clue)
            if key == "won":
                growth.badge(Growth.STORY_BADGES[int(tag[0])])
    return true


## 수로와 우체국에서 만나는 토비는 같은 수신인이다.
## 이전 저장에서 이미 본 주민의 후일담도 돌려준 기록으로 친다.
func recipient_at(district: int) -> int:
    if level == LAST_LEVEL and district >= 0 and district <= 5:
        var person := 5 if district == 0 else district
        if not has("%d:after" % person):
            return person
    return -1


func returned_count() -> int:
    var total := 0
    for i in range(1,6):
        if has("%d:after" % i):
            total += 1
    return total


## 첫 기록을 건넨 뒤에는 받을 사람을 물증으로 찾는다. H를 누르면 다음 기록을 건넬 때까지 이름과 지도 표시가 돌아온다.
func hides_addresses() -> bool:
    var returned := returned_count()
    return level == LAST_LEVEL and returned in range(1,5) and int(growth.runs.get("addresses",0)) != returned


func waiting_at_bench() -> bool:
    return level == LAST_LEVEL and not has("last_bench") and returned_count() == 5


func freight(destination: int) -> bool:
    if not growth.has("UI_MAP") or not growth.research.proved("cart"):
        return false
    if destination>level or not has("%d:visited" % destination):
        return false
    return (zone==1 and destination in [2,3]) or (zone in [2,3] and destination==1)


func seal_on_map(district: int) -> String:
    if not growth.research.proved("punch"):
        return ""
    match district:
        0:
            return "의뢰장 · 턱끈 · 게시판 쪽지" if has("0:delivery") else "의뢰장 · 턱끈"
        4:
            if growth.research.proved("draft"):
                return "윤전기 옥상의 초고"
        5:
            if has("5:npc"):
                return "토비가 쥔 반송표"
    return ""


func count_rare() -> int:
    var count := 0
    for tag in RARE:
        count += int(has(tag))
    return count


func stamps() -> int:
    return growth.stamps


func xp() -> int:
    return growth.xp


func can_repair() -> bool:
    if level < 1 or level >= LAST_LEVEL:
        return false
    for key in REWARDS:
        if not has("%d:%s" % [level,key]):
            return false
    return growth.research.closed(level) and (level != 6 or growth.has("SYS_OWL"))


func repair() -> bool:
    if not can_repair():
        return false
    level += 1
    return true


## An optional street bookmark must never invalidate the case itself. Validate
## numbers here, then test the actual floor and walls of the loaded district.
static func street_point(data: Dictionary) -> Dictionary:
    var point = data.get("street")
    if not point is Dictionary:
        return {}
    for key in ["zone", "x", "facing"]:
        if typeof(point.get(key)) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(point[key]):
            return {}
    if point.zone != data.zone or absf(point.facing) != 1.0 or point.x <= 0 or point.x >= 1000000:
        return {}
    return {"zone":int(point.zone), "x":float(point.x), "facing":float(point.facing)}


func snapshot(place: Dictionary = {}) -> Dictionary:
    var data := {"version": Slot.VERSION, "growth":growth.snapshot(), "zone":zone, "level":level, "flags":flags}
    if not place.is_empty():
        data.street = place
    return data


## Queue a street arrival or workshop checkpoint. Another write, a restore
## or leaving the tree must settle the previous snapshot first.
func queue_checkpoint(place: Dictionary = {}) -> void:
    if not is_inside_tree():
        # A detached record has no frame or exit callback to join a task.
        save_game(place)
        return
    _finish_checkpoint()
    if journal:
        journal.queue_city_checkpoint(snapshot(place))
    else:
        _pending = Slot.Pending.new()
        _pending.start(_slot, save_path, snapshot(place), _decode)
    set_process(true)


func _finish_checkpoint(wait := true) -> bool:
    if journal:
        return journal.finish_checkpoint(wait)
    if not _pending:
        return true
    if not wait and not _pending.ready():
        return false
    var job := _pending
    _pending = null
    if not job.finish():
        save_failed.emit()
    return true


func save_game(place: Dictionary = {}, first_entry := false, manual: Slot.ManualSave = null) -> bool:
    _finish_checkpoint()
    var data := snapshot(place)
    # The journal has just committed this slot. Writing it again would replace
    # the player's last autosave backup and reset the displayed date. Compare
    # the on-disk representation (JSON numbers, arrays and names) only here.
    # Repairs, first visits and migrations still need a checkpoint.
    if first_entry and journal and not journal.current.city.is_empty() and \
            JSON.parse_string(JSON.stringify(data, "", false, true)) == journal.current.city:
        return true
    var committed: bool = journal.checkpoint(data, true, manual) if journal else _slot.save(save_path, data, _decode)
    if not committed:
        save_failed.emit()
        return false
    return true


func restore() -> bool:
    _finish_checkpoint()
    resume_at = {}
    var state := _decode(journal.current.city) if journal else _slot.restore(save_path, _decode)
    if state.is_empty():
        zone = 1
        level = 1
        flags = {}
        return false
    growth = state.growth
    # A resumed journal still owns this dictionary until the next successful save.
    flags = state.flags.duplicate()
    level = state.level
    zone = state.zone
    resume_at = state.street
    return true


static func _decode(data: Dictionary) -> Dictionary:
    if not Slot.supported(data, true) or not data.get("flags") is Dictionary:
        return {}
    for key in ["zone", "level"]:
        if typeof(data.get(key)) not in [TYPE_FLOAT, TYPE_INT] or data[key] != int(data[key]):
            return {}
    if int(data.zone) not in range(0, LAST_LEVEL) or int(data.level) not in range(1, LAST_LEVEL + 1):
        return {}
    for tag in data.flags:
        if typeof(tag) not in [TYPE_STRING, TYPE_STRING_NAME] or str(tag).is_empty() or not data.flags[tag] is bool or not data.flags[tag]:
            return {}
    var step := int(data.level)
    if data.zone > step:
        return {}
    for district in range(1,step):
        for event in REWARDS:
            if not data.flags.has("%d:%s" % [district,event]):
                return {}
    var restored := Growth.new()
    var count := 0
    var total := 0
    var points := 100
    for tag in RARE:
        if data.flags.has(tag):
            count += 1
            total += 3 if tag == "0:delivery" else 1
            points += 15 if tag in ["0:safe","0:delivery"] else 10
    if data.version == 1:
        for district in range(1,7):
            for event in REWARDS:
                if data.flags.has("%d:%s" % [district,event]):
                    total += REWARDS[event]
                    points += 10*REWARDS[event]
        restored.migrate_city(step,data.flags,count,total,points)
    elif not restored.restore(data.get("growth")):
        return {}
    if not restored.has("SYS_PRESS") or (step == 7 and not restored.has("SYS_OWL")):
        return {}
    if not LastProof.valid_roll(data.flags, step, restored.runs.get("epilogue_pending", false)):
        return {}
    if data.version==1 or not data.growth.has("research") or restored.research.facts.is_empty():
        restored.research.inherit_until(step + int(data.flags.has("%d:won" % step)))
    restored.rare = count
    if (data.zone == 6 or data.flags.has("6:won")) and (step < 6 or not restored.has("SYS_REVERT")):
        return {}
    return {"growth":restored, "flags":data.flags, "level":step, "zone":int(data.zone), "street":street_point(data)}
