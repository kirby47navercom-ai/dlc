extends RefCounted
## 플레이 중 증명한 사실이 곧 복구된 게임 규칙이다. 우표로 대체할 수 없다.
const TOPICS := [
    ["hat","strap","ink","trail","tube","weight"],
    ["watch","iron","time","tape","rails","pause"],
    ["lead","mold","cool","ticket","replace","cart"],
    ["loop","key","glass","wall","cups","flower"],
    ["type","draft","roller","punch","edit","paper"],
    ["toby","boots","ledger","bridge","diary","wing"],
    ["sun","order","consent","double","spare","reverse"],
]
## 골목 철문을 여는 다섯 기록. 〈남지 않은 무게〉와 첫 메모는 중앙역에서 이어서 정리한다.
const ALLEY := ["hat","strap","ink","trail","tube"]
## Two field impressions per site. Kept separately from proven facts.
const STUDIES := ["rails","cool","draft"]
static var _chapters: Dictionary[String, int] = {}
var facts := {}
var exposures := 0
var records := {}
var work := {}
var boards := {}
var sealed := 0
var distance := 0.0
var tracking := ""
## Explicitly following a missing tool is separate from following a location.
var project := ""
var crossings := preload("res://reconstruction/crossings/ledger.gd").new()
var negatives := preload("res://reconstruction/log.gd").new()


static func _static_init() -> void:
    for i in TOPICS.size():
        for id: String in TOPICS[i]:
            _chapters[id] = i
    _chapters.make_read_only()


func imprints(id: String) -> int:
    var index := STUDIES.find(id)
    return 0 if index<0 else (exposures >> (index*2)) & 3


func take_imprint(id: String, side: int) -> bool:
    var index := STUDIES.find(id)
    if index<0 or side not in [0,1] or imprints(id) & (1<<side):
        return false
    exposures |= 1 << (index*2+side)
    return true


func prepare_study(id: String, bench, fresh: bool) -> void:
    if not bench.study or imprints(id)!=3:
        return
    var device=bench.study
    if id=="rails" and device.has_method("retain_times"):
        device.retain_times()
    elif fresh and id=="cool" and device.has_method("keep_rise"):
        device.keep_rise()
    elif fresh and id=="draft" and device.sample.kind=="film":
        device.pin_sound(0,device.sample.marks[0])
        device.focus=1


func proved(id: String) -> bool:
    return facts.has(id)


func prove(id: String) -> bool:
    if proved(id) or chapter(id) < 0:
        return false
    if negatives.entries.has(id) and negatives.pending(id):
        return false
    negatives.inherit({id:true})
    facts[id] = true
    work.erase(id)
    if tracking == id:
        tracking = ""
    if project == id:
        project = ""
    return true


func chapter(id: String) -> int:
    return _chapters.get(id, -1)


func count(ch: int) -> int:
    var n := 0
    for id in TOPICS[ch]:
        n += int(proved(id))
    return n


func closed(ch: int) -> bool:
    return (sealed & (1 << ch)) != 0


func alley_ready() -> bool:
    return ALLEY.all(proved)


func close(ch: int) -> bool:
    if closed(ch) or crossings.needed(ch) or count(ch) < TOPICS[ch].size():
        return false
    sealed |= 1 << ch
    boards.erase(str(ch))
    return true


func inherit_until(limit: int) -> void:
    # 이미 보고한 사건을 다시 깨지 않아도 되게 한다. 우표와 XP는 지급하지 않는다.
    for ch in clampi(limit,0,TOPICS.size()):
        if closed(ch):
            continue
        for id in TOPICS[ch]:
            prove(id)
        crossings.inherit(ch)
        close(ch)
    negatives.inherit(facts)


func snapshot() -> Dictionary:
    var data := {"facts":facts.keys(), "records":records.keys(), "work":work.duplicate(true),
        "boards":boards.duplicate(true), "sealed":sealed, "distance":distance,
        "negatives":negatives.entries.duplicate(true), "crossings":crossings.pages.duplicate(true)}
    if exposures:
        data.exposures=exposures
    if tracking and not proved(tracking) and not records.has(tracking):
        data.tracking = tracking
    if project and not proved(project):
        data.project = project
    return data


func _whole(value: Variant, limit: int) -> bool:
    return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(value) and value >= 0 and value <= limit and value == int(value)


func _list_valid(values: Variant, capacity: int, limit: int) -> bool:
    if not values is Array or values.size() > capacity:
        return false
    for value in values:
        if not _whole(value,limit):
            return false
    return true


func restore(data: Variant) -> bool:
    if not data is Dictionary or not _whole(data.get("sealed"), 127):
        return false
    if typeof(data.get("distance")) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(data.distance) or data.distance<0 or data.distance>10000:
        return false
    if not data.get("facts") is Array or not data.get("records") is Array:
        return false
    if not data.get("work") is Dictionary or not data.get("boards") is Dictionary:
        return false
    for keys in [data.facts, data.records, data.work.keys()]:
        for id in keys:
            if not id is String or chapter(id)<0:
                return false
    var snapshot_facts := {}
    for id in data.facts:
        snapshot_facts[id] = true
    for ch in TOPICS.size():
        if int(data.sealed) & (1 << ch):
            for id in TOPICS[ch]:
                if not snapshot_facts.has(id):
                    return false
    for id in data.work:
        var edit = data.work[id]
        if not edit is Dictionary or not _whole(edit.get("step"), 5) or not _whole(edit.get("plate"), 1):
            return false
        if not edit.get("follow_up",false) is bool or (edit.get("follow_up", false) and not edit.has("claim")):
            return false
        if not edit.get("unpicked",false) is bool or (edit.get("unpicked",false) and not edit.has("claim")):
            return false
        if not _whole(edit.get("claim",0),1) or not _whole(edit.get("prior",0),2):
            return false
        if not edit.get("ruled_out",false) is bool:
            return false
        var marks = edit.get("insufficient",[])
        if not marks is Array or marks.size() > 2:
            return false
        for mark in marks:
            if not mark is String or chapter(mark) < 0:
                return false
        if not _whole(edit.get("frame",0),11) or not edit.get("paused",false) is bool:
            return false
        if not _whole(edit.get("focus"), 63) or not _list_valid(edit.get("values"), 64, 63):
            return false
    for key in data.boards:
        if key not in ["0", "1", "2", "3", "4", "5", "6"]:
            return false
        var board = data.boards[key]
        if not board is Dictionary or not _whole(board.get("theory"), 2) or not _list_valid(board.get("pins"), 6, 6) or board.pins.size()!=6:
            return false
        if not _whole(board.get("row",0),5):
            return false
        var steps = board.get("undo",[])
        if not steps is Array or steps.size()>preload("res://casework/models/board.gd").UNDO_LIMIT:
            return false
        for pins in steps:
            if not _list_valid(pins,6,6) or pins.size()!=6:
                return false
            for pin in range(1,7):
                if pins.count(pin)>1:
                    return false
        if board.has("correction"):
            var step=board.correction
            if not _list_valid(step,4,3) or step.size()!=4 or step[1]>2 or step[2]>2 or step[3]>1:
                return false
    var updated := preload("res://reconstruction/log.gd").new()
    if data.has("negatives"):
        if not updated.restore(data.negatives,snapshot_facts):
            return false
    else:
        updated.inherit(snapshot_facts)
    var inspected:=preload("res://reconstruction/crossings/ledger.gd").new()
    if data.has("crossings"):
        if not inspected.restore(data.crossings,int(data.sealed),updated):return false
    else:
        for ch in TOPICS.size():
            if int(data.sealed)&(1<<ch):inspected.inherit(ch)
    crossings=inspected
    negatives = updated
    facts.assign(snapshot_facts)
    records.clear()
    for id in data.records:
        records[id] = true
    work = data.work.duplicate(true)
    boards = data.boards.duplicate(true)
    sealed = int(data.sealed)
    distance = float(data.distance)
    # A damaged optional photo must not cost the player an investigation.
    exposures=int(data.exposures) if _whole(data.get("exposures"),63) else 0
    # The route is only a bookmark. An old or removed destination must not
    # make an otherwise valid investigation unreadable.
    tracking = ""
    var lead = data.get("tracking")
    if lead is String and chapter(lead) >= 0 and not proved(lead) and not records.has(lead):
        tracking = lead
    var wanted = data.get("project")
    project = wanted if wanted is String and chapter(wanted) >= 0 and not proved(wanted) else ""
    return true
