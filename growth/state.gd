extends RefCounted
## 작업대의 투자와 현장에서 증명한 규칙이 한 슬롯에 저장된다.
const Research = preload("res://casework/progress.gd")
const PENCIL = preload("res://casework/pencil.tres")
var research := Research.new()
const Press = preload("res://growth/press/editions.tres")
enum Album { NONE, WAITING, CENTER, ANGLED }
const CATALOG = preload("res://growth/catalog.tres")
const STORY_BADGES = ["ACH_CASE1","ACH_TRAIN","ACH_FORGE","ACH_GLASS","ACH_PRESS","ACH_DEEP","ACH_FINAL"]
const SYNERGY = {"MOV":3, "SYS":3, "UI":3, "GFX":4, "ECO":2, "ANI":3}
const JOBS := {"patrol":"균열", "mail":"배달", "inspect":"제보", "overclock":"역전"}
const TIPS = {
    "MOV":"대시·와이어로 지나며 균열 수거",
    "SYS":"제보 오답 한 개 제거, 역전 판정 폭 +15%",
    "UI":"부엉이가 가까운 활동의 방향을 가리킨다.",
    "GFX":"황금 균열 확률 25% · 우표 두 배",
    "ECO":"걸으며 회수 · 균열당 우표 1장 6 XP · 연계 90→130초",
    "ANI":"주홍 균열에서 필름 분석과 검열 지연 해금",
}
var upgrades: Array[Resource] = CATALOG.upgrades
var badges: Array[Resource] = CATALOG.badges
var levels: PackedInt32Array = CATALOG.levels
var chatter: PackedStringArray = CATALOG.chatter
var comments: PackedStringArray = CATALOG.comments
var _tuning: Array[Resource] = []
var tuning: Array[Resource]:
    get:
        if _tuning.is_empty():
            # Only the workbench needs mutable, per-profile price tags.
            for source in CATALOG.tuning:
                var item := source.duplicate()
                item.cost = source.cost + 3 * tune(item.id)
                _tuning.append(item)
        return _tuning
var settings := {"pixel":0, "skip":false, "dusk":false}
var xp := 0
var stamps := 0
var fame := 0
var owned := {}
var tuning_levels := {}
var runs := {}
var archive := {}
var can_fix_owl := false
var prior_film := false
var rare := 0
var last_badge := ""
var _badge_xp := -1
# Mutable tuning prices live in each profile's own copies.
var _data: Dictionary[String, Resource] = CATALOG.item_index()
var _branch_ids: Dictionary[String, Array] = {}


func has(id: String) -> bool:
    return owned.has(id)


func entry(id: String) -> Resource:
    if id.begins_with("OC_"):
        for item in tuning:
            if item.id == id:
                return item
        return null
    return _data.get(id)


func rank() -> int:
    if levels.is_empty():
        return 1
    # The first threshold is zero. Count thresholds up to and including XP.
    if xp >= levels[-1]:
        return levels.size()
    return maxi(1, levels.bsearch(xp, false))


func version() -> String:
    return "v%.1f" % (rank() * 0.1)


func count_branch(branch: String) -> int:
    # Branch membership comes from the catalog. Ownership stays live, even
    # when an old save is migrated or a restored ability changes immediately.
    if not _branch_ids.has(branch):
        var ids: Array[String] = []
        for item in upgrades:
            if item.id.begins_with(branch):
                ids.append(item.id)
        _branch_ids[branch] = ids
    var total := 0
    for id: String in _branch_ids[branch]:
        if owned.has(id):
            total += 1
    return total


func synergy_text(branch: String) -> String:
    return TIPS.get(branch, "")


func linked(branch: String) -> bool:
    return count_branch(branch) >= SYNERGY[branch]


# -1은 압수 직후의 정지 그림. 원본을 갖고 있던 구버전 저장에는 그 그림을 다시 팔지 않는다.
func motion_stage() -> int:
    if not has("MOV_BASE"):
        return -1
    if prior_film or has("ANI_05"):
        return 4
    if has("ANI_03"):
        return 3
    if has("ANI_02"):
        return 2
    return int(has("ANI_01"))


func people_restored() -> bool:
    return prior_film or has("ANI_04")


func owl_moving() -> bool:
    return has("ANI_01") or (prior_film and has("GFX_03"))


func sweep_distance() -> float:
    return CATALOG.motion_sweep_walk if has("ANI_05") else CATALOG.sweep_walk


func catch_seconds() -> float:
    return CATALOG.motion_catch_seconds if has("ANI_05") else CATALOG.high_five_seconds


func sweep_time(tier: int) -> float:
    var base := float(CATALOG.sweep_seconds[tier - 1])
    return base * CATALOG.linked_cooldown if resonance() >= 2 else base


func invested() -> Dictionary:
    var result := {}
    for code in SYNERGY:
        result[code] = 0
    for item in upgrades:
        if has(item.id):
            result[item.id.get_slice("_", 0)] += item.cost
    return result


func backups() -> int:
    return int(rank() >= 10) + int(has("ACH_COUNTER3"))


func resonance() -> int:
    var threes := 0
    var fours := 0
    var complete := true
    var counts := {}
    for item in upgrades:
        if not has(item.id):
            complete = false
            continue
        var branch: String = item.id.get_slice("_", 0)
        counts[branch] = counts.get(branch, 0) + 1
        threes += int(counts[branch] == 3)
        fours += int(counts[branch] == 4)
    return 3 if complete else (2 if fours >= 5 else int(threes >= 3))


func has_report(index: int) -> bool:
    return index>=0 and index<CATALOG.report_pages.size() and (int(runs.get("witnesses",0)) & (1<<index))!=0


func keep_report(index: int) -> bool:
    if index<0 or index>=CATALOG.report_pages.size() or has_report(index):
        return false
    runs.witnesses=int(runs.get("witnesses",0)) | (1<<index)
    return true


func report_pool(zone: int, limit: int) -> Array[int]:
    # Keep three recent questions out of rotation and exhaust unseen local material first.
    var recent:=str(runs.get("recent","")).split(",",false)
    var pool: Array[int]=[]
    var best:=-1
    for i in CATALOG.report_pages.size():
        var district:=research.chapter(CATALOG.report_pages[i])
        if district<0 or district>limit or str(i) in recent:
            continue
        var priority:=2*int(not has_report(i))+int(district==zone)
        if priority>best:
            pool.clear()
            best=priority
        if priority==best:
            pool.append(i)
    return pool


func pending_case() -> int:
    for index in CATALOG.breach_level.size():
        if not has("ACH_COUNTER%d" % (index + 1)):
            return index
    return -1


func case_ready(index: int) -> bool:
    if index < 0 or index != pending_case() or not has("ACH_CASE1"):
        return false
    if has("ACH_FINAL") and not has("SYS_OWL"):
        return false
    return rank() >= CATALOG.breach_level[index] or count_branch("") >= CATALOG.breach_count[index]


func claim_case(index: int) -> String:
    if not case_ready(index):
        return ""
    var before := [stamps, xp, rank()]
    var prize: Vector2i = CATALOG.breach_reward[index]
    earn(prize.x + int(has("ANI_06")), prize.y)
    badge("ACH_COUNTER%d" % (index + 1))
    return bonus_notice(before[0], before[1], before[2])


# 한 장의 의뢰에 서로 다른 도장 두 개. 냉각은 필드에서만 흐른다.
func commission() -> PackedStringArray:
    if not has("ACH_CASE1") or not has("SYS_INTER"):
        return PackedStringArray()
    var pairs := CATALOG.commission_pairs
    var turn := int(runs.get("commission", 0)) % pairs.size()
    return pairs[turn].split("|")


func commission_line() -> String:
    var pair := commission()
    if pair.is_empty():
        return ""
    var wait := ceili(runs.get("commission_cd", 0))
    if wait > 0:
        return "다음 의뢰까지 %d초" % wait
    var tasks := PackedStringArray()
    for i in pair.size():
        tasks.append(("완료 " if int(runs.get("seals", 0)) & (1 << i) else "") + JOBS[pair[i]])
    var bonus: Vector2i = CATALOG.commission_reward
    return "%s    ·    우표 %d장과 %d XP" % [" + ".join(tasks), bonus.x, bonus.y]


func _stamp_job(kind: String) -> String:
    if runs.get("commission_cd", 0) > 0:
        return ""
    var pair := commission()
    var index := pair.find(kind)
    if index == -1:
        return ""
    var prior := int(runs.get("seals", 0))
    runs.seals = prior | (1 << index)
    if prior == runs.seals:
        return ""
    if runs.seals != 3:
        return "의뢰 도장 1/2  다음은 " + JOBS[pair[1-index]]
    runs.seals = 0
    var limit := CATALOG.commission_pairs.size() if has("SYS_OWL") else 3
    runs.commission = (int(runs.get("commission", 0)) + 1) % limit
    runs.commission_cd = CATALOG.commission_seconds
    var bonus: Vector2i = CATALOG.commission_reward
    earn(bonus.x, bonus.y)
    return "의뢰 완료"


func can_switch_layers(district: int) -> bool:
    return research.proved("bridge") or (district == 5 and has("ACH_DEEP"))


## The Glasshouse and canal deductions combine. An early canal shortcut
## permits a switch, but does not stand in for either investigation.
func echo_decks() -> bool:
    return has("SYS_ECHO") and research.proved("loop") and research.proved("bridge")


func can_hear_metal() -> bool:
    return research.proved("lead") or PENCIL.learned(runs,"backlog")


func magnetic_strike() -> bool:
    return research.proved("trail") and research.proved("hat")


func thermal_glide() -> bool:
    return has("SYS_THERM") and research.proved("glass") and research.proved("cool")


func pixels() -> int:
    if has("ACH_100") and settings.pixel > 0:
        return settings.pixel
    return CATALOG.pixels[count_branch("GFX")]


func tune(id: String) -> int:
    return tuning_levels.get(id, 0)


func field_skill(id: String) -> bool:
    var item: Resource = _data.get(id)
    return item != null and item.field_at > 0 and tune(id) >= item.field_at


func tuning_open() -> bool:
    return rank() >= _data["OC_AUTO"].level or (has("ECO_CALL") and has("UI_MAP"))


func tune_cap(id: String) -> int:
    return CATALOG.sweep_radius.size() if id == "OC_AUTO" else 10


func full_tuning_open() -> bool:
    return rank() >= 11 or count_branch("") == upgrades.size()


func last_tool() -> String:
    for part in upgrades:
        if part.id!="SYS_OWL" and not has(part.id):
            return part.id
    return ""


func reason(id: String) -> String:
    var item: Resource = entry(id)
    if not item or id.begins_with("ACH_"):
        return "복원 목록에 없다."
    if has(id):
        return "복원 완료"
    if id.begins_with("OC_"):
        if id == "OC_AUTO":
            if not tuning_open():
                return "Lv. %d 또는 휴대 작업대와 노선 지도가 필요하다." % item.level
            if tune(id) == tune_cap(id):
                return "자율 회수 범위가 최대에 도달했다."
        elif not full_tuning_open():
            return "레벨 11 또는 모든 기능 복원이 필요하다."
    elif rank() < item.level:
        return "레벨 %d까지 경험치 %d 필요" % [item.level, levels[item.level-1] - xp]
    if item.need and not has(item.need):
        return "먼저 복원할 기능   " + entry(item.need).title
    if item.also_need and not has(item.also_need):
        return "먼저 복원할 기능   " + entry(item.also_need).title
    if id == "SYS_OWL" and not can_fix_owl:
        return "의회 사건 해결 후 우체국 작업대에서 수리한다."
    if id == "SYS_OWL":
        if research.sealed!=127:
            return "수사 수첩에서 일곱 사건의 가설을 입증한다."
        var missing := last_tool()
        if missing:
            return "남은 기능 복원   ·   "+entry(missing).title
    if stamps < item.cost:
        return "우표 %d장 부족   ·   균열을 수거하면 우표를 얻는다." % (item.cost - stamps)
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
            item.cost = _data[id].cost + 3 * tune(id)
            if id == "OC_AUTO":
                var delay := sweep_time(tune(id))
                runs.sweep_cd = minf(runs.get("sweep_cd", delay), delay)
    else:
        owned[id] = true
        if resonance() == 3 and not runs.has("album"):
            runs.album = Album.WAITING
        if tune("OC_AUTO") and runs.has("sweep_cd"):
            runs.sweep_cd = minf(runs.sweep_cd, sweep_time(tune("OC_AUTO")))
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
    _badge_xp = xp


func completion() -> void:
    if rare == 15 and count_branch("") == upgrades.size():
        badge("ACH_100")


func bonus_notice(old_stamps: int, old_xp: int, old_rank: int, job_paid := false) -> String:
    var labels := PackedStringArray()
    # A badge from an earlier transaction must not be credited to the next
    # rift. Badge XP is added immediately and XP never decreases during play.
    var earned := not last_badge.is_empty() and _badge_xp > old_xp
    var gain := "우표 +%d     XP +%d" % [stamps-old_stamps, xp-old_xp]
    labels.append("합계  " + gain if earned or job_paid else gain)
    if earned:
        labels.append("업적 달성  " + last_badge)
    last_badge = ""
    if rank() != old_rank:
        labels.append("게임 " + version() + "   " + CATALOG.level_effects[rank()-1])
    return "     ·     ".join(labels)


func chain_limit() -> float:
    return 130.0 if linked("ECO") else 90.0


func sweep_yield(tier: int) -> Vector2i:
    var boost := 1.0 + tune("OC_YIELD") * 0.1
    return Vector2i(roundi(CATALOG.sweep_stamps[tier-1] * boost), roundi(CATALOG.sweep_xp[tier-1] * boost))


func current_chain() -> int:
    return int(runs.get("chain",0)) if runs.get("chain_time",0) > 0 else 0


func relay_open() -> bool:
    return has("SYS_OWL") and has("ACH_COUNTER3")


func relay_reward(cards: PackedInt32Array, errors: int) -> String:
    if not relay_open() or runs.get("oc_cd",0) > 0 or errors < 0 or errors >= Press.miss_limit:
        return ""
    if cards.size() != Press.counts.size():
        return ""
    for id in cards:
        if id < 0 or id >= Press.card_names.size():
            return ""
    return _reward("overclock",errors,false,7,false,false,cards)


func reward(kind: String, errors := 0, special := false, chapter := 1, precise := false, emergency := false, passive := false, all_rings := false) -> String:
    return _reward(kind, errors, special, chapter, precise, emergency, PackedInt32Array(),passive,all_rings)


func _reward(kind: String, errors: int, special: bool, chapter: int, precise: bool,
        emergency: bool, cards: PackedInt32Array, passive := false, all_rings := false) -> String:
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
    var red := false
    var printing := not cards.is_empty()
    match kind:
        "patrol":
            money=1 if passive else money+2
            if special:
                money *= 2
            points = 6 if passive else 15
            if not emergency and has("ACH_COUNTER1"):
                runs.red = (int(runs.get("red", 0)) + 1) % CATALOG.red_interval
                red = runs.red == 0
        "mail":
            money += 3 + int(special) + int(has("ECO_CALL"))
            points = 35 if special else 25
            runs.mail_cd = 60.0
            runs.route = (int(runs.get("route",0)) + 1) % 3
        "inspect":
            var key := "reports_" + str(chapter)
            var done := int(runs.get(key, 0))
            var penalty := int(errors > int(has("ACH_PRESS")))
            money += (3 if done < 5 else 1) + int(has("ECO_TOWN")) + int(has("ACH_ZERO")) + int(has("ANI_04")) - penalty
            points = 30 if done < 5 else 15
            runs[key] = done + 1
            if errors == 0:
                badge("ACH_ZERO")
        "overclock":
            runs.oc_cd = Press.cooldown
            if printing:
                var pay: Vector2i = Press.base + (Press.flawless if errors == 0 else Vector2i.ZERO)
                money += pay.x
                points = pay.y
                runs.relay_wins = int(runs.get("relay_wins", 0)) + 1
                runs.relay_best = mini(errors, int(runs.get("relay_best", Press.miss_limit)))
            else:
                money += 6 + 2 * int(errors == 0) + 2 * int(has("ECO_ARCHIVE"))
                points = 80 if errors == 0 else 60
                if has("ECO_ARCHIVE"):
                    points = roundi(points * 1.2)
                runs.stage = mini(5, int(runs.get("stage", 1)) + 1)
    var multiplier := (1 + (n-1) * 0.25) * (1 + tune("OC_YIELD") * 0.1)
    var experience := multiplier
    if has("ACH_COUNTER2"):
        experience *= 1.0 + CATALOG.report_xp_boost
    if precise and kind == "patrol" and has("ANI_03"):
        experience *= 1.0 + CATALOG.precision_gain
    var correction := kind=="inspect" and errors==0 and research.proved("paper")
    var extra := int(not passive and has("ANI_06")) + (CATALOG.red_stamps if red else 0) + 2*int(correction)
    if kind == "mail" and all_rings:extra += 1
    var type_bonus: Vector2i = Press.extra(cards) if printing else Vector2i.ZERO
    earn(roundi(money * multiplier) + extra + type_bonus.x, roundi(points * experience) + type_bonus.y)
    var job := _stamp_job(kind)
    var label := {"patrol":"황금 균열" if special else "균열 회수", "mail":"배달 S" if special else "배달 완료",
        "inspect":"제보 반박", "overclock":"역전 성공"}
    if printing:
        label.overclock = "연쇄 역전" if errors else "연쇄 역전 무실수"
    var combo := "   연계 %d단 +%d%%" % [n, (n-1)*25] if n > 1 else ""
    if passive:
        label.patrol="황금 균열 자동 회수" if special else "균열 자동 회수"
    if correction:
        label.inspect+="  호외 +2장"
    if red:
        label.patrol += "  주홍 파편 +%d" % CATALOG.red_stamps
    if precise and kind == "patrol" and has("ANI_03"):
        label.patrol += "  정밀 회수"
    var job_paid := not job.is_empty() and int(runs.seals) == 0
    var first: String = label[kind] + combo + "   ·   " + bonus_notice(before[0],before[1],before[2],job_paid)
    if not job.is_empty():
        first += "   ·   " + job
    return first


func tram_wait() -> int:
    var left: float = runs.get("train_cd",0)
    return ceili(left) if left > 0 and rank() < 13 else 0


func tick_tram(delta: float) -> void:
    if runs.get("train_cd",0) > 0:
        runs.train_cd = maxf(0.0, runs.train_cd - delta)


func tick(delta: float) -> void:
    tick_tram(delta)
    for timer in ["mail_cd","oc_cd","chain_time","shard_cd","sweep_cd","commission_cd"]:
        if runs.get(timer,0) > 0:
            runs[timer] = maxf(0.0, runs[timer] - delta)
    for area: Dictionary in archive.values():
        if area.delay > 0:
            area.delay = maxf(0.0, area.delay - delta)


## 모두 거둔 구역을 떠나 있는 동안 대기 시간이 끝나면 다음 방문에 새 균열이 열린다.
func reopens(area: Dictionary, sites: int) -> bool:
    return area.get("away",false) and area.get("delay",0.0) <= 0 and (int(area.get("mask",0)) & sites) == sites


func unlock_old(ids: Array) -> void:
    if "MOV_BASE" in ids:
        prior_film = true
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
        "settings":settings,"tuning":tuning_levels,"fame":fame,"prior_film":prior_film,
        "research":research.snapshot()}


func restore(data: Variant) -> bool:
    if not data is Dictionary:
        return false
    for key in ["xp","stamps","fame"]:
        if not _integer(data.get(key)):
            return false
    for key in ["settings","tuning","archive","runs"]:
        if not data.get(key) is Dictionary:
            return false
    if data.has("prior_film") and not data.prior_film is bool:
        return false
    if not data.get("owned") is Array:
        return false
    for id in data.owned:
        if not id is String or not _data.has(id) or id.begins_with("OC_"):
            return false
    for id in data.tuning:
        if typeof(id) not in [TYPE_STRING, TYPE_STRING_NAME] or not _data.has(id) or not id.begins_with("OC_"):
            return false
        if not _integer(data.tuning[id]) or data.tuning[id] > tune_cap(id):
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
        if not area.get("reserve", false) is bool:
            return false
    for key in data.runs:
        var value = data.runs[key]
        # A late investigation contains hundreds of read-line counters.
        # They follow the ordinary counter rule, without any special cases.
        if key is String and key.begins_with("read_"):
            if not _integer(value):
                return false
            continue
        match key:
            "mail_cd", "train_cd", "oc_cd", "chain_time", "sweep_cd", "shard_cd", "shard_walk", "sweep_walk", "offer_x", "commission_cd":
                if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(value) or value < 0:
                    return false
            "album":
                if not _integer(value) or int(value) not in [Album.WAITING,Album.CENTER,Album.ANGLED]:
                    return false
                for item in upgrades:
                    if not item.id in data.owned:
                        return false
            "stamp_set":
                if not _integer(value) or value > 2:
                    return false
            "stamp_spent":
                if not _integer(value) or value > 3:
                    return false
            "stamp_misses":
                if not _integer(value) or value > 12:
                    return false
            "stamp_wait", "stamp_loss":
                if not _integer(value) or value > 1:
                    return false
            "relay_best":
                if not _integer(value) or value >= Press.miss_limit:
                    return false
            "relay_seen":
                if not value is bool:
                    return false
            "unread_case":
                if not _integer(value) or value < 1 or value > 3 or "ACH_COUNTER%d" % int(value) not in data.owned:
                    return false
            "untold":
                if not _integer(value) or value < 1 or value > 3:
                    return false
            "commission":
                if not _integer(value) or value >= CATALOG.commission_pairs.size():
                    return false
            "seals":
                if not _integer(value) or value > 2:
                    return false
            "red":
                if not _integer(value) or value >= CATALOG.red_interval:
                    return false
            "prism0", "prism1", "prism2":
                if not _integer(value) or value > 3:
                    return false
            "shard_site":
                if not _integer(value) or value > 2:
                    return false
            "witnesses":
                if not _integer(value) or value>=(1<<CATALOG.report_pages.size()):
                    return false
            "question":
                if not _integer(value, -1) or value >= CATALOG.reports.size():
                    return false
            "recent":
                if not value is String:
                    return false
                var recent: PackedStringArray = value.split(",", false)
                if recent.size() > 3:
                    return false
                for id in recent:
                    if not id.is_valid_int() or int(id) < 0 or int(id) >= CATALOG.reports.size():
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
    if data.runs.get("route",0) > 2 or data.runs.get("chain",0) > 3 or int(data.runs.get("stage",1)) not in [1,2,3,4,5]:
        return false
    for key in ["dusk","skip"]:
        if not data.settings.get(key) is bool:
            return false
    if not _integer(data.settings.get("pixel")) or data.settings.pixel > 11:
        return false
    var proofs := Research.new()
    if data.has("research") and not proofs.restore(data.research):
        return false
    research = proofs
    last_badge = ""
    _badge_xp = -1
    xp = int(data.xp)
    stamps = int(data.stamps)
    fame = int(data.fame)
    owned.clear()
    for id in data.owned:
        owned[id] = true
    prior_film = data.get("prior_film", has("MOV_BASE"))
    runs = data.runs.duplicate(true)
    archive = data.archive.duplicate(true)
    settings = data.settings.duplicate(true)
    settings.pixel = int(settings.pixel)
    tuning_levels = {}
    for id in data.tuning:
        tuning_levels[id] = int(data.tuning[id])
    for item in _tuning:
        item.cost = _data[item.id].cost + 3 * tune(item.id)
    return true


func _integer(value: Variant, minimum := 0) -> bool:
    return typeof(value) in [TYPE_FLOAT,TYPE_INT] and is_finite(value) and value >= minimum and value == int(value)
