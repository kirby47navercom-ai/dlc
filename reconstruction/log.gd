extends RefCounted
## 각 사건의 수첩에서 현장 필름을 꺼낸다. 조사 순서, 복원한 채널과 검증은 하나의 기록이다.
const PAGES := ["pause", "replace", "cups", "flower", "punch", "paper", "boots", "wing", "consent"]
const DISTRICTS := [1,2,3,3,4,4,5,5,6]
enum { SOUND, TIME, LENS, VOICE, LAYER }
const BRANCHES := [[SOUND,TIME],[LENS,SOUND],[TIME,VOICE],[SOUND,LAYER],
        [TIME,LENS],[LAYER,VOICE],[VOICE,SOUND],[LAYER,LENS],[LAYER,TIME]]
const CHANNELS := ["소리","시간","시점","증언","배경"]
# 1 / 2 두 갈래, 4 두 복원을 함께 사용, 8 가설과 반증 검증, 16 필름 감상 완료.
const BOTH := 3
const TESTED := 7
const DECIDED := 15
const FINISHED := 31
var entries := {}


func page(index: int) -> String:
    return PAGES[index]


func flags(index: int) -> int:
    return int(entries.get(page(index),{}).get("bits",0))


func path(index: int) -> int:
    return int(entries.get(page(index),{}).get("first",-1))


func closed(index: int) -> bool:
    return flags(index) == FINISHED


func pending(id: String) -> bool:
    var index := PAGES.find(id)
    return index >= 0 and not closed(index)


func choose(index: int, branch: int) -> bool:
    if branch not in [0,1] or path(index) >= 0:
        return false
    entries[page(index)] = {"first":branch, "bits":0, "work":{}}
    return true


func restored(index: int, slot: int) -> bool:
    var first := path(index)
    return first >= 0 and (first==slot or flags(index) != 0)


func rank(channel: int) -> int:
    var amount := 0
    for i in PAGES.size():
        for side in 2:
            if BRANCHES[i][side] == channel and restored(i,side):
                amount += 1
    return amount


func level_at(index: int, branch: int) -> int:
    var amount := 1
    for n in index:
        if BRANCHES[index][branch] in BRANCHES[n]:
            amount += 1
    return amount


func available(index: int, slot: int) -> bool:
    if slot < 0 or slot > 3:
        return false
    var bits := flags(index)
    if bits & (1 << slot):
        return false
    if slot == 3:
        return bits == TESTED
    return bits == BOTH if slot == 2 else restored(index,slot)


func next_slot(index: int) -> int:
    for k in 4:
        if available(index,k):
            return k
    return -1


func step(index: int, slot: int) -> bool:
    if not available(index,slot):
        return false
    var row: Dictionary = entries[page(index)]
    row.bits |= 1 << slot
    row.work = {}
    return true


func file(index: int) -> bool:
    if flags(index)!=DECIDED:
        return false
    entries[page(index)].bits = FINISHED
    return true


func remember(index: int, slot: int, state: Dictionary) -> void:
    if available(index, slot):
        entries[page(index)].work = state.duplicate(true)


func recalled(index: int) -> Dictionary:
    return entries.get(page(index),{}).get("work",{}).duplicate(true)


func inherit(facts: Dictionary) -> void:
    # 원래 수첩에서 입증을 끝낸 문서에는 해당 관측이 기재되어 있다. 인장은 중복 지급하지 않는다.
    for id in PAGES:
        if facts.has(id) and not entries.has(id):
            entries[id] = {"first":0, "bits":FINISHED, "work":{}}


func _number(value: Variant, max_value: int) -> bool:
    return typeof(value) in [TYPE_FLOAT,TYPE_INT] and is_finite(value) and value==int(value) \
            and value>=0 and value<=max_value


func restore(saved: Variant, facts: Dictionary) -> bool:
    if not saved is Dictionary:
        return false
    var checked := {}
    for id in saved:
        var data = saved[id]
        if not id in PAGES or not data is Dictionary:
            return false
        if not _number(data.get("first"),1) or not _number(data.get("bits"),FINISHED):
            return false
        var bits := int(data.bits)
        var first := int(data.first)
        if bits not in [0,1<<first,BOTH,TESTED,DECIDED,FINISHED]:
            return false
        if facts.has(id) and bits!=FINISHED:
            return false
        var work = data.get("work",{})
        if not work is Dictionary or (not work.is_empty() and bits>=DECIDED):
            return false
        var clean := {}
        for k in work:
            var value = work[k]
            if k not in ["values","visited","cursor","samples","pins","focus","page","ink","notes","round","x","stops","report"]:
                return false
            if k in ["values","samples","pins","notes"]:
                if not value is Array or value.size()>64:
                    return false
                clean[k]=[]
                for n in value:
                    if not _number(n,65535):
                        return false
                    clean[k].append(int(n))
            elif _number(value,65535):
                clean[k]=int(value)
            else:
                return false
        if clean.has("report"):
            # 한 관측을 마치고 설명을 읽던 중 종료한 경우 그 관측만 다시 읽는다.
            var report: int = clean.report
            if bits not in [1,2,BOTH,TESTED] or report < 0 or report > 2:
                return false
            if report != (2 if bits==TESTED else (1-first if bits==BOTH else first)):
                return false
        checked[id] = {"bits":bits,"first":first,"work":clean}
    for id in PAGES:
        if facts.has(id) and not checked.has(id):
            return false
    entries = checked
    return true
