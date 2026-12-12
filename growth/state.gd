extends RefCounted
## 사건 진행과 독립된 게임 복원 기록. XP는 소모되지 않고 우표만 소비한다.
const CATALOG = preload("res://growth/catalog.tres")
const STORY_BADGES = ["ACH_CASE1","ACH_TRAIN","ACH_FORGE","ACH_GLASS","ACH_PRESS","ACH_DEEP","ACH_FINAL"]
const SYNERGY = {"MOV":3, "SYS":3, "UI":3, "GFX":4, "ECO":2}
const TIPS = {
    "MOV":"대시·와이어로 균열 수거, 특급 배달 S 기준 +3초",
    "SYS":"제보 오답 한 개 제거, 역전 판정 폭 +15%",
    "UI":"부엉이가 가장 가까운 현장 활동 방향을 알려줘요.",
    "GFX":"황금 균열 확률 25% · 우표 두 배",
    "ECO":"주변 균열 자동 흡입 · 연계 90초에서 130초로 연장",
}
var upgrades: Array[Resource] = CATALOG.upgrades
var badges: Array[Resource] = CATALOG.badges
var levels: PackedInt32Array = CATALOG.levels
var chatter: PackedStringArray = CATALOG.chatter
var comments: PackedStringArray = CATALOG.comments
var tuning: Array[Resource] = []
var settings := {"pixel":0, "skip":false, "dusk":false}
var xp := 0
var stamps := 0
var fame := 0
var owned := {}
var tuning_levels := {}
var runs := {}
var archive := {}
var can_fix_owl := false
var rare := 0
var last_badge := ""
var _data := {}


func _init() -> void:
    for item in CATALOG.tuning:
        tuning.append(item.duplicate())
    for item in upgrades + badges + tuning:
        _data[item.id] = item


func has(id: String) -> bool:
    return owned.has(id)


func entry(id: String) -> Resource:
    return _data.get(id)


func rank() -> int:
    var result := 1
    while result < levels.size() and xp >= levels[result]:
        result += 1
    return result


func version() -> String:
    return "v%.1f" % (rank() * 0.1)


func count_branch(branch: String) -> int:
    var total := 0
    for item in upgrades:
        if has(item.id) and item.id.begins_with(branch):
            total += 1
    return total


func synergy_text(branch: String) -> String:
    return TIPS.get(branch, "")


func linked(branch: String) -> bool:
    return count_branch(branch) >= SYNERGY[branch]


func pixels() -> int:
    if has("ACH_100") and settings.pixel > 0:
        return settings.pixel
    return CATALOG.pixels[count_branch("GFX")]


func tune(id: String) -> int:
    return tuning_levels.get(id, 0)


func tuning_open() -> bool:
    return rank() >= entry("OC_AUTO").level or (has("ECO_CALL") and has("UI_MAP"))


func tune_cap(id: String) -> int:
    return CATALOG.sweep_radius.size() if id == "OC_AUTO" else 10


func full_tuning_open() -> bool:
    return rank() >= 11 or count_branch("") == upgrades.size()


func reason(id: String) -> String:
    var item: Resource = entry(id)
    if not item or id.begins_with("ACH_"):
        return "복원 목록에 없어요."
    if has(id):
        return "복원 완료"
    if id.begins_with("OC_"):
        if id == "OC_AUTO":
            if not tuning_open():
                return "Lv. %d 또는 휴대 작업대와 전차 노선 지도가 필요해요." % item.level
            if tune(id) == tune_cap(id):
                return "자율 회수 범위를 모두 넓혔어요."
        elif not full_tuning_open():
            return "레벨 11 또는 모든 기능 복원이 필요해요."
    elif rank() < item.level:
        return "레벨 %d까지 경험치 %d 필요" % [item.level, levels[item.level-1] - xp]
    if item.need and not has(item.need):
        return "먼저 복원할 기능   " + entry(item.need).title
    if id == "SYS_OWL" and not can_fix_owl:
        return "의회 사건을 해결하고 우체국 검수 작업대에서 수리해요."
    if stamps < item.cost:
        return "우표 %d장 부족   ·   균열을 수거해요." % (item.cost - stamps)
    return ""


func purchase(id: String) -> bool:
    if reason(id) != "":
        return false
    var item: Resource = entry(id)
    stamps -= item.cost
    if id.begins_with("OC_"):
        if tune(id) == tune_cap(id):
            fame += 1
        else:
            tuning_levels[id] = tune(id) + 1
            item.cost = 5 + 3 * tune(id)
            if id == "OC_AUTO":
                var delay: int = CATALOG.sweep_seconds[tune(id)-1]
                runs.sweep_cd = minf(runs.get("sweep_cd", delay), delay)
    else:
        owned[id] = true
        completion()
    return true


func available() -> int:
    var total := 0
    for item in upgrades:
        if reason(item.id) == "":
            total += 1
    return total


func earn(postage: int, points: int, clue := false) -> void:
    if clue and has("ECO_STAMP"):
        points = roundi(points * 1.15)
    var previous := maxi(0, xp - levels[-1]) / 400
    xp += points
    var prestige := maxi(0, xp - levels[-1]) / 400 - previous
    fame += prestige
    stamps += postage + 5 * prestige


func badge(id: String) -> void:
    if has(id) or not id.begins_with("ACH_") or not entry(id):
        return
    owned[id] = true
    last_badge = entry(id).title
    earn(2, 15)


func completion() -> void:
    if rare == 15 and count_branch("") == upgrades.size():
        badge("ACH_100")


func bonus_notice(old_stamps: int, old_xp: int, old_rank: int) -> String:
    var labels := PackedStringArray()
    if last_badge:
        labels.append("업적  " + last_badge)
        last_badge = ""
    if rank() != old_rank:
        labels.append("게임 " + version() + "   " + CATALOG.level_effects[rank()-1])
    labels.append("우표 +%d     XP +%d" % [stamps-old_stamps, xp-old_xp])
    return "     ·     ".join(labels)


func chain_limit() -> float:
    return 130.0 if linked("ECO") else 90.0


func sweep_yield(tier: int) -> Vector2i:
    var boost := 1.0 + tune("OC_YIELD") * 0.1
    return Vector2i(roundi(CATALOG.sweep_stamps[tier-1] * boost), roundi(CATALOG.sweep_xp[tier-1] * boost))


func current_chain() -> int:
    return int(runs.get("chain",0)) if runs.get("chain_time",0) > 0 else 0


func reward(kind: String, errors := 0, special := false, chapter := 1) -> String:
    var before := [stamps, xp, rank()]
    var n := current_chain()
    if runs.get("last_kind") == kind:
        n = 0
    n = mini(3, n + 1)
    runs.chain = n
    runs.chain_time = chain_limit()
    runs.last_kind = kind
    var money := int(rank() >= 7) + int(rank() >= 11)
    var points := 0
    match kind:
        "patrol":
            money += 2
            if special:
                money *= 2
            points = 15
        "mail":
            money += 3 + int(special) + int(has("ECO_CALL"))
            points = 35 if special else 25
            runs.mail_cd = 60.0
            runs.route = (int(runs.get("route",0)) + 1) % 3
        "inspect":
            var key := "reports_" + str(chapter)
            var done := int(runs.get(key, 0))
            var penalty := int(errors > int(has("ACH_PRESS")))
            money += (3 if done < 5 else 1) + int(has("ECO_TOWN")) + int(has("ACH_ZERO")) - penalty
            points = 30 if done < 5 else 15
            runs[key] = done + 1
            if errors == 0:
                badge("ACH_ZERO")
        "overclock":
            money += 6 + 2 * int(errors == 0) + 2 * int(has("ECO_ARCHIVE"))
            points = 80 if errors == 0 else 60
            if has("ECO_ARCHIVE"):
                points = roundi(points * 1.2)
            runs.oc_cd = 90.0
            runs.stage = mini(5, int(runs.get("stage", 1)) + 1)
    var multiplier := (1 + (n-1) * 0.25) * (1 + tune("OC_YIELD") * 0.1)
    earn(roundi(money * multiplier), roundi(points * multiplier))
    var label := {"patrol":"황금 균열" if special else "균열 회수", "mail":"배달 S" if special else "배달 완료",
        "inspect":"제보 반박", "overclock":"역전 성공"}
    var combo := "   연계 %d단 +%d%%" % [n, (n-1)*25] if n > 1 else ""
    return label[kind] + combo + "     " + bonus_notice(before[0],before[1],before[2])


func tick(delta: float) -> void:
    for timer in ["mail_cd","oc_cd","chain_time","train_cd","shard_cd","sweep_cd"]:
        if runs.get(timer,0) > 0:
            runs[timer] = maxf(0.0, runs[timer] - delta)
    for area: Dictionary in archive.values():
        if area.delay > 0:
            area.delay = maxf(0.0, area.delay - delta)


func unlock_old(ids: Array) -> void:
    for id in ids:
        owned[id] = true


func migrate_first(stage: int, clues: int, total: int, points: int, spent: int) -> void:
    xp = points
    if clues & 1: badge("ACH_PUSH")
    if clues & 4: badge("ACH_ROOF")
    if clues & 16: badge("ACH_READ")
    if stage >= 2: unlock_old(["MOV_BASE"])
    if stage >= 3: unlock_old(["UI_LENS","UI_RING","GFX_01","GFX_02"])
    if stage >= 4: unlock_old(["SYS_PRESS"])
    if stage == 6: badge("ACH_CASE1")
    _migrate_balance(total,spent)


func migrate_city(step: int, flags: Dictionary, count: int, total: int, points: int) -> void:
    xp = points
    rare = count
    unlock_old(["MOV_BASE","UI_LENS","UI_RING","GFX_01","GFX_02","SYS_PRESS"])
    for id in ["ACH_PUSH","ACH_ROOF","ACH_READ","ACH_CASE1"]:
        badge(id)
    var old := [[],[],["SYS_INTER","UI_GUIDE","UI_MAP","GFX_03"],["MOV_DASH","SYS_THERM"],
        ["SYS_ECHO","UI_BOARD","GFX_04"],["MOV_WIRE","GFX_05"],["SYS_REVERT","GFX_06"],["SYS_OWL","GFX_07"]]
    for i in range(2,step+1):
        unlock_old(old[i])
    for i in range(1,7):
        if flags.has("%d:won" % i):
            badge(STORY_BADGES[i])
    _migrate_balance(total + 12, 12 + (step-1)*10)


func _migrate_balance(total: int, spent: int) -> void:
    var new_cost := 0
    for item in upgrades:
        if has(item.id):
            new_cost += item.cost
    stamps += total - mini(new_cost,spent)
    last_badge = ""


func snapshot() -> Dictionary:
    return {"xp":xp,"stamps":stamps,"owned":owned.keys(),"runs":runs,"archive":archive,
        "settings":settings,"tuning":tuning_levels,"fame":fame}


func restore(data: Variant) -> bool:
    if not data is Dictionary:
        return false
    for key in ["xp","stamps","fame"]:
        if not _integer(data.get(key)):
            return false
    for key in ["settings","tuning","archive","runs"]:
        if not data.get(key) is Dictionary:
            return false
    if not data.get("owned") is Array:
        return false
    for id in data.owned:
        if not id is String or not _data.has(id) or id.begins_with("OC_"):
            return false
    for id in data.tuning:
        if not _data.has(id) or not id.begins_with("OC_") or not _integer(data.tuning[id]) or data.tuning[id] > tune_cap(id):
            return false
    for key in data.archive:
        if key not in ["-1","0","1","2","3","4","5","6"]:
            return false
        var area = data.archive[key]
        if not area is Dictionary or not _integer(area.get("mask")) or area.mask > 15:
            return false
        if typeof(area.get("delay")) not in [TYPE_INT,TYPE_FLOAT] or area.delay < 0 or not is_finite(area.delay):
            return false
        if not area.get("away") is bool or not _integer(area.get("gold")) or area.gold > 15:
            return false
    for key in data.runs:
        var value = data.runs[key]
        match key:
            "mail_cd", "train_cd", "oc_cd", "chain_time", "sweep_cd", "shard_cd", "shard_walk", "sweep_walk", "offer_x":
                if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(value) or value < 0:
                    return false
            "shard_site":
                if not _integer(value) or value > 2:
                    return false
            "question":
                if value != -1 and (not _integer(value) or value >= CATALOG.reports.size()):
                    return false
            "recent":
                if not value is String or value.split(",", false).size() > 3:
                    return false
            "last_kind":
                if value not in ["mail","inspect","patrol","overclock"]:
                    return false
            "missed", "epilogue_pending", "desk_used":
                if not value is bool:
                    return false
            _:
                if not _integer(value):
                    return false
    if data.runs.get("route",0) > 2 or data.runs.get("chain",0) > 3 or data.runs.get("stage",1) not in [1,2,3,4,5]:
        return false
    for key in ["dusk","skip"]:
        if not data.settings.get(key) is bool:
            return false
    if not _integer(data.settings.get("pixel")) or data.settings.pixel > 11:
        return false
    xp = int(data.xp)
    stamps = int(data.stamps)
    fame = int(data.fame)
    owned.clear()
    unlock_old(data.owned)
    runs = data.runs.duplicate(true)
    archive = data.archive.duplicate(true)
    settings = data.settings.duplicate(true)
    settings.pixel = int(settings.pixel)
    tuning_levels.clear()
    for id in data.tuning:
        tuning_levels[id] = int(data.tuning[id])
    for item in tuning:
        item.cost = 5 + 3 * tune(item.id)
    return true


func _integer(value: Variant) -> bool:
    return typeof(value) in [TYPE_FLOAT,TYPE_INT] and value >= 0 and value == int(value)
