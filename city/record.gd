extends Node
## 도시 탐색의 영속 상태. 사건 진도와 게임 복원 상태를 함께 저장한다.
const LAST_LEVEL := 7
const REWARDS := {"npc": 2, "a": 2, "b": 2, "won": 4}
const RARE := [
    "0:diary", "1:diary", "2:diary", "3:diary",
    "0:chest", "1:chest", "2:chest", "3:chest", "4:chest",
    "0:delivery", "0:safe", "1:echo", "2:echo", "1:heat", "2:heat"
]
const POST_OFFICE := ["0:npc", "0:a", "0:b", "0:won"]

var zone := 1
var level := 1
var save_path := "user://postal_case_01.json.city"
var flags := {}


const Growth := preload("res://growth/state.gd")
var growth := Growth.new()


func _init() -> void:
    # Standalone city scene starts with the first case completed.
    growth.migrate_city(1,{},0,0,100)


func has(tag: String) -> bool:
    return tag in POST_OFFICE or flags.get(tag, false)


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
            growth.earn(REWARDS[key],10*REWARDS[key],key in ["a","b"])
            if key == "won":
                growth.badge(Growth.STORY_BADGES[int(tag[0])])
    return true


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
    return level != 6 or growth.has("SYS_OWL")


func repair() -> bool:
    if not can_repair():
        return false
    level += 1
    return true


func save_game() -> void:
    var data := {"version": 2, "growth":growth.snapshot(), "zone": zone, "level": level, "flags": flags}
    var temp := save_path + ".tmp"
    var file := FileAccess.open(temp, FileAccess.WRITE)
    if not file:
        push_warning("도시 탐색 기록을 저장할 수 없어요.")
        return
    var written := file.store_string(JSON.stringify(data))
    file.close()
    if not written or DirAccess.rename_absolute(temp, save_path) != OK:
        push_warning("도시 탐색 기록을 교체할 수 없어요.")


func restore() -> bool:
    zone = 1
    level = 1
    flags = {}
    if not FileAccess.file_exists(save_path):
        return false
    var parser := JSON.new()
    if parser.parse(FileAccess.get_file_as_string(save_path)) != OK:
        return false
    var data = parser.data
    if not data is Dictionary or (data.get("version") != 1 and data.get("version") != 2) or not data.get("flags") is Dictionary:
        return false
    for key in ["zone", "level"]:
        if typeof(data.get(key)) not in [TYPE_FLOAT, TYPE_INT] or data[key] != int(data[key]):
            return false
    if int(data.zone) not in range(0, LAST_LEVEL) or int(data.level) not in range(1, LAST_LEVEL + 1):
        return false
    for tag in data.flags:
        if tag.is_empty() or not data.flags[tag] is bool or not data.flags[tag]:
            return false
    var step := int(data.level)
    if data.zone > step:
        return false
    for district in range(1,step):
        for event in REWARDS:
            if not data.flags.has("%d:%s" % [district,event]):
                return false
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
        return false
    if not restored.has("SYS_PRESS") or (step == 7 and not restored.has("SYS_OWL")):
        return false
    restored.rare = count
    growth = restored
    flags = data.flags
    level = step
    zone = int(data.zone)
    return true
