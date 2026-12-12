extends Node
## 도시 탐색의 영속 상태. 보상과 소모량은 사건 기록에서 다시 계산한다.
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


func has(tag: String) -> bool:
    return tag in POST_OFFICE or flags.get(tag, false)


func mark(tag: String) -> bool:
    if tag.is_empty() or has(tag):
        return false
    flags[tag] = true
    return true


func _case_stamps() -> int:
    var total := 0
    for district in range(1, LAST_LEVEL):
        for event in REWARDS:
            if has("%d:%s" % [district, event]):
                total += REWARDS[event]
    return total


func count_rare() -> int:
    var count := 0
    for tag in RARE:
        if has(tag):
            count += 1
    return count


func stamps() -> int:
    var bonus := count_rare() + (2 if has("0:delivery") else 0)
    return _case_stamps() + bonus - 10 * (level - 1)


func xp() -> int:
    return 100 + _case_stamps() * 10


func can_repair() -> bool:
    return (level >= 1 and level < LAST_LEVEL and has("%d:won" % level)
            and stamps() >= 10 and xp() >= 100 * (level + 1))


func repair() -> bool:
    if not can_repair():
        return false
    level += 1
    return true


func save_game() -> void:
    var data := {"version": 1, "zone": zone, "level": level, "flags": flags}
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
    if not data is Dictionary or data.get("version") != 1 or not data.get("flags") is Dictionary:
        return false
    for key in ["zone", "level"]:
        if typeof(data.get(key)) not in [TYPE_FLOAT, TYPE_INT] or data[key] != int(data[key]):
            return false
    if int(data.zone) not in range(0, LAST_LEVEL) or int(data.level) not in range(1, LAST_LEVEL + 1):
        return false
    for tag in data.flags:
        if tag.is_empty() or not data.flags[tag] is bool or not data.flags[tag]:
            return false
    flags = data.flags
    # 저장한 레벨까지 같은 조건으로 복원 가능한지 확인한다.
    while level < data.level:
        if not repair():
            level = 1
            flags = {}
            return false
    zone = int(data.zone)
    return true
