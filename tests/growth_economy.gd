extends SceneTree
## godot --headless --script res://tests/growth_economy.gd
## Expected numbers are independent of the editable catalog and save migration defaults.

const Growth := preload("res://growth/state.gd")
const Investigation := preload("res://case/investigation.gd")
const City := preload("res://city/record.gd")
const XP := [0, 30, 80, 130, 220, 330, 450, 570, 700, 840, 1020, 1240, 1500, 1800, 2150]
const PIXELS := [11, 9, 7, 5, 4, 3, 2, 1]
const TOTALS := {"MOV": 27, "SYS": 36, "UI": 17, "GFX": 33, "ECO": 21, "ANI": 28}
const SYNERGIES := {"MOV": 3, "SYS": 3, "UI": 3, "GFX": 4, "ECO": 2, "ANI": 3}
var failures := 0
var opening_saves := 0
var opening_sets := {}


func check(ok: bool, description: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL ", description)


func catalog() -> void:
    var state := Growth.new()
    check(state.upgrades.size() == 33 and state.badges.size() == 15, "33 upgrades and 15 badges")
    var index := state.CATALOG.item_index()
    check(index.is_read_only() and is_same(index, Growth.new().CATALOG.item_index()),
            "profiles share one immutable index on the catalog resource")
    var totals := {}
    var seen := {}
    var cost := 0
    var used:=[0,0,0,0,0,0,0]
    var files=preload("res://casework/files.tres")
    for entry in state.upgrades + state.badges + state.tuning:
        check(not seen.has(entry.id) and state.entry(entry.id) == entry, "unique " + entry.id)
        seen[entry.id] = true
    for entry in state.upgrades:
        var branch: String = entry.id.get_slice("_", 0)
        totals[branch] = totals.get(branch, 0) + entry.cost
        cost += entry.cost
        var first: int=files.first_use(entry.id)
        if entry.id=="SYS_OWL":
            check(first==0 and entry.cost==6,"final repair")
        else:
            check(first in range(1,8),"first investigation for "+entry.id)
            if first:
                used[first-1]+=entry.cost
    check(totals == TOTALS and cost == 162, "branch totals")
    check(used==[17,26,25,29,24,28,7],"postage by first field use")
    check(files.first_use("GFX_03")==2 and state.entry("GFX_03").cost==4 and state.entry("GFX_03").level==5,"see the station without altering the purchase")
    for item in state.badges:
        state.badge(item.id)
        state.badge(item.id)
        check(state.has(item.id) and not item.effect.is_empty(), "permanent benefit " + item.id)
    check(state.stamps == 30 and state.xp == 225, "each achievement pays once")
    check(Array(state.levels) == XP and state.CATALOG.level_effects.size() == XP.size(), "XP table and previews")
    for i in XP.size():
        state.xp = XP[i] - 1
        check(state.rank() == maxi(1, i), "rank immediately below threshold %d" % i)
        state.xp += 1
        check(state.rank() == i + 1, "rank %d" % (i + 1))
    state.stamps = 0
    state.earn(0, 399)
    check(state.fame == 0 and state.stamps == 0, "fame threshold")
    state.earn(0, 801)
    check(state.rank() == 15 and state.fame == 3 and state.stamps == 15, "400 XP prestige intervals")
    check(state.count_branch("") == 0, "badges are not restored parts")
    var restored := Growth.new()
    var empty := restored.snapshot().duplicate(true)
    for branch: String in SYNERGIES:
        var amount := 0
        for part in restored.upgrades:
            if not part.id.begins_with(branch):
                continue
            check(restored.count_branch(branch) == amount, "live branch count before " + part.id)
            restored.unlock_old([part.id])
            amount += 1
            check(restored.linked(branch) == (amount >= SYNERGIES[branch]), "live synergy after " + part.id)
    check(restored.count_branch("") == 33 and restored.restore(empty), "restore a second profile into the same model")
    for branch: String in SYNERGIES:
        check(not restored.linked(branch) and restored.count_branch(branch) == 0, "no previous purchases in " + branch)


func choices() -> void:
    var state := Growth.new()
    state.earn(6, 29)
    check(not state.purchase("MOV_BASE") and not state.purchase("ACH_PUSH"), "rank and badge locks")
    state.earn(0, 1)
    check(not state.purchase("UI_RING") and not state.purchase("OC_SPEED"), "prerequisite and tuning locks")
    check(state.stamps == 6 and state.xp == 30, "denied purchases cost nothing")
    for id in ["MOV_BASE", "GFX_01", "UI_LENS", "UI_GUIDE", "ECO_STAMP"]:
        check(state.reason(id) == "", "first choice " + id)
    for id in ["GFX_01", "UI_LENS", "UI_GUIDE"]:
        check(state.purchase(id) and not state.purchase(id), "one purchase " + id)
    check(not state.purchase("MOV_BASE") and state.stamps == 0, "insufficient stamps")
    state.reward("patrol")
    state.reward("patrol")
    check(state.purchase("MOV_BASE") and state.stamps == 1, "recover mobility through patrol")
    state = Growth.new()
    state.earn(162, 1020)
    check(state.pixels() == 11, "initial pixels")
    for i in range(1, 8):
        check(state.purchase("GFX_%02d" % i) and state.pixels() == PIXELS[i], "graphics step %d" % i)
        check(state.linked("GFX") == (i >= 4), "four graphics upgrades")
    check(state.purchase("ECO_STAMP"), "economy upgrade")
    state.earn(0, 20, true)
    check(state.xp == 1043, "15 percent clue multiplier")


func _resume_choice(state: RefCounted, file: String, order: Array) -> void:
    var key := order.duplicate()
    key.sort()
    opening_sets[str(key)] = true
    opening_saves += 1
    var original := Investigation.new()
    original.stage = Investigation.Stage.CENSORED
    original.evidence = 3
    original.growth = state
    original.sync()
    original.save_path = file
    check(original.save_at(1222.0), "save opening investments " + str(order))
    original.free()

    var loaded := Investigation.new()
    loaded.save_path = file
    check(loaded.restore() and not loaded.restored_from_backup, "recover latest starting choice")
    var restored = loaded.growth
    check(restored.stamps == state.stamps and restored.xp == 45 and restored.owned == state.owned,
            "opening balance and parts " + str(order))
    if not restored.has("MOV_BASE"):
        check(loaded.next_feature() == "MOV_BASE", "recommend movement after detour")
        for i in 2:
            if restored.reason("MOV_BASE").is_empty():
                break
            restored.reward("patrol")
        check(restored.purchase("MOV_BASE"), "two ground pickups cover movement " + str(order))
    loaded.sync()
    check(loaded.stage == Investigation.Stage.MOBILITY, "can climb the awning " + str(order))
    loaded.free()

    for part in state.upgrades:
        if state.has(part.id) or not state.reason(part.id).is_empty():
            continue
        var branch := Growth.new()
        if branch.restore(state.snapshot()) and branch.purchase(part.id):
            _resume_choice(branch, file, order + [part.id])
        else:
            check(false, "available first purchase " + part.id)


func opening_budget() -> void:
    var file := "user://opening_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
    for id in ["hat","strap"]:
        var page: Resource = preload("res://casework/files.tres").page(id)
        check(page.tools.is_empty() and page.prior.is_empty(), "first two records need no tool")
    # Include closing the desk early as well as every order that spends all six.
    for route in [[1,2],[2,1]]:
        var book := Investigation.new()
        book.stage = Investigation.Stage.CENSORED
        for clue in route:
            check(book.collect(clue), "opening clue")
        check(book.xp == 45 and book.stamps == 6, "opening budget")
        _resume_choice(book.growth, file, [])
        book.free()
    check(opening_saves == 68 and opening_sets.size() == 19, "all opening orders and combinations")
    check(preload("res://case/save_slot.gd").clear(file), "remove isolated test save")


func _final_gate(state: RefCounted) -> void:
    var before: int = state.stamps
    for part in state.upgrades:
        if part.id == "SYS_OWL":
            continue
        state.owned.erase(part.id)
        check(not state.purchase("SYS_OWL") and state.stamps == before, "needs " + part.id)
        state.owned[part.id] = true
    var sealed: int = state.research.sealed
    for i in 7:
        state.research.sealed = sealed & ~(1 << i)
        check(not state.purchase("SYS_OWL") and state.stamps == before, "needs case %d" % (i+1))
    state.research.sealed = sealed


func direct_path() -> void:
    var state := Growth.new()
    state.earn(12, 100)
    for id in ["ACH_PUSH", "ACH_ROOF", "ACH_READ", "ACH_CASE1"]:
        state.badge(id)
    for id in ["MOV_BASE", "UI_LENS", "UI_RING", "SYS_PRESS"]:
        check(state.purchase(id), "first case " + id)
    check(state.stamps == 8 and state.xp == 160, "first case net")
    var city := City.new()
    city.growth = state
    state.research.inherit_until(1)
    var steps := [[], ["SYS_INTER"], ["MOV_DASH", "SYS_THERM"], ["SYS_ECHO"], ["MOV_WIRE"], ["SYS_REVERT"]]
    for district in range(1, 7):
        for key in ["npc", "a", "b", "won"]:
            if district==6 and key=="won":
                continue
            check(city.mark("%d:%s" % [district, key]), "credit " + key)
        check(not city.repair(), "flags and stamps cannot substitute for a conclusion")
        state.research.inherit_until(district+1)
        if district == 6:
            check(not state.purchase("SYS_OWL"), "finale gate")
            state.can_fix_owl = true
            check(not state.purchase("SYS_OWL"),"may not omit tools")
            break
        check(state.xp == 160 + 115 * district, "chapter XP %d" % district)
        for id in steps[district]:
            check(state.purchase(id), "direct purchase " + id)
        check(city.repair(), "chapter progression %d" % district)
    check(state.stamps == 35 + 6 and state.xp == 795 and state.rank() == 9, "pre-tower balance")
    for tag in City.RARE:
        check(city.mark(tag) and not city.mark(tag), "unique collectible " + tag)
    check(state.stamps == 52 + 6 and state.xp == 955 and city.count_rare() == 15, "17 stamps and 160 XP from collectibles")
    state.badge("ACH_ZERO")
    check(state.rank() == 10 and not state.has("ACH_100"), "late upgrades unlocked")
    for i in 3:
        check(state.pending_case() == i and state.case_ready(i), "optional investigation %d" % i)
        check(not state.claim_case(i).is_empty() and state.claim_case(i).is_empty(), "unique case prize %d" % i)
    check(state.stamps == 84 + 6 and state.xp == 1225 and state.pending_case() == -1, "three cases with badges")
    for i in 6:
        state.reward("patrol")
    for entry in state.upgrades:
        if entry.id=="SYS_OWL":
            continue
        if not state.has(entry.id):
            check(state.purchase(entry.id), "full restoration " + entry.id)
        var branch: String = entry.id.get_slice("_", 0)
        check(state.linked(branch) == (state.count_branch(branch) >= SYNERGIES[branch]), "synergy " + branch)
    check(state.last_tool().is_empty() and not state.has("SYS_OWL"),"all 32 tools in play")
    check(city.mark("6:won") and state.can_fix_owl, "only the last repair remains")
    _final_gate(state)
    check(state.purchase("SYS_OWL") and city.repair(),"last repair closes the story")
    check(state.has("ACH_100") and state.stamps == 143 + 6 + 24 + 4 - 162, "all fixed stamps and 6 patrols")
    check(state.xp == 1295 + 108, "all fixed XP and 6 patrols")
    state.settings.pixel = 9
    check(state.pixels() == 9, "postgame pixel override")
    city.free()


func split_postage() -> void:
    for page in ["cups","punch"]:
        var city := City.new()
        var old := City.new()
        var tag: String = City.ADVANCES[page] + ":won"
        var before: int = city.stamps()
        check(city.advance_postage(page) and city.stamps()==before+2,"halfway stamps " + page)
        check(not city.advance_postage(page) and city.stamps()==before+2,"no repeated advance")
        check(city.mark(tag) and old.mark(tag), "finish both editions")
        check(not old.advance_postage(page), "old solved save cannot claim an advance")
        check(city.stamps()==old.stamps() and city.xp()==old.xp(), "identical chapter totals")
        city.free()
        old.free()
    var base := Growth.new()
    var full := Growth.new()
    base.reward("mail",0,true)
    full.reward("mail",0,true,1,false,false,false,true)
    check(full.stamps==base.stamps+1 and base.xp==full.xp,"one stamp for all three rings")


func receipts() -> void:
    var state := Growth.new()
    state.badge("ACH_CASE1")
    state.badge("ACH_DEEP")
    state.unlock_old(["SYS_INTER"])
    var notice := state.reward("patrol",0,false,1,false,false,true)
    check(not "업적" in notice and notice.begins_with("균열 자동 회수   ·   우표 +1     XP +6"), "source of passive pickup")
    check("의뢰 도장 1/2  다음은 제보" in notice, "first seal tells which task remains")
    var old := Vector2i(state.stamps,state.xp)
    notice = state.reward("inspect")
    var delta := Vector2i(state.stamps,state.xp) - old
    check("합계  우표 +%d     XP +%d" % [delta.x,delta.y] in notice and "의뢰 완료" in notice
            and "업적 달성" in notice, "one total includes the new badge and commission")
    check(not "업적" in state.reward("patrol"), "one-time badge notice")
    var snapshot := state.snapshot()
    state.badge("ACH_READ")
    check(state.restore(snapshot) and not state.last_badge and not "업적" in state.reward("mail"), "restore discards transient receipt")


func activities() -> void:
    var state := Growth.new()
    state.reward("patrol")
    check(state.current_chain() == 1 and state.stamps == 2 and state.xp == 15, "base patrol")
    state.reward("mail")
    check(state.current_chain() == 2 and state.stamps == 6 and state.xp == 46, "25 percent chain")
    state.reward("overclock", 1)
    check(state.current_chain() == 3 and state.stamps == 15 and state.xp == 136, "50 percent chain")
    state.archive["1"] = {"mask": 3, "delay": 45.0, "away": false, "gold": 0}
    state.tick(45)
    check(state.archive["1"].delay == 0 and state.runs.mail_cd == 15 and state.runs.oc_cd == 45, "cooldown clocks")
    state.tick(15)
    check(state.runs.mail_cd == 0 and state.runs.oc_cd == 30, "mail cooldown")
    state.tick(30)
    check(state.current_chain() == 0 and state.runs.oc_cd == 0, "chain and overclock expiration")
    state.reward("mail", 0, true)
    check(state.stamps == 19 and state.xp == 171 and state.runs.route == 2, "special delivery")
    state.tick(60)
    state.reward("mail")
    check(state.current_chain() == 1 and state.runs.route == 0, "same activity resets chain and rotates route")
    state = Growth.new()
    state.badge("ACH_PRESS")
    for i in 5:
        state.reward("inspect", 1, false, 3)
    check(state.stamps == 17 and state.xp == 165, "five protected reports")
    state.reward("inspect", 1, false, 3)
    check(state.stamps == 18 and state.xp == 180, "sixth report diminished")
    state.reward("inspect", 2, false, 4)
    check(state.stamps == 20 and state.xp == 210, "new district, second error penalized")
    state.reward("inspect", 0, false, 4)
    check(state.has("ACH_ZERO") and state.stamps == 25 and state.xp == 255, "perfect report badge")
    state = Growth.new()
    state.reward("overclock")
    check(state.stamps == 8 and state.xp == 80, "perfect reflection")
    for i in range(1, 6):
        state.tick(90)
        state.reward("overclock", 1)
        check(state.runs.stage == mini(5, i + 2), "capped pattern stage")
    state = Growth.new()
    state.earn(21, 1020)
    for id in ["ECO_STAMP", "ECO_TOWN", "ECO_CALL", "ECO_ARCHIVE"]:
        check(state.purchase(id), "economy " + id)
    state.reward("overclock")
    check(state.stamps == 12 and state.xp == 1116, "late-game reward and 20 percent archive")
    state.tick(91)
    check(state.current_chain() == 1, "extended chain")
    state.tick(39)
    check(state.current_chain() == 0, "130 second expiration")
    state.reward("patrol", 0, true)
    check(state.stamps == 20, "double golden patrol")


func persistence() -> void:
    var state := Growth.new()
    state.earn(1000, 1020)
    for id in ["OC_SPEED", "OC_YIELD", "OC_GOLD", "OC_WORLD"]:
        for i in 10:
            var prior := state.stamps
            check(state.purchase(id) and prior - state.stamps == 5 + 3 * i, "cost curve " + id)
            check(state.tune(id) == i + 1, "tuning level " + id)
        var prior := state.stamps
        var fame := state.fame
        check(state.purchase(id) and prior - state.stamps == 35 and state.tune(id) == 10
                and state.fame == fame + 1, "post-cap prestige " + id)
    var direct := Growth.new()
    direct.tuning_levels.OC_SPEED = 1
    check(Growth.new().restore(direct.snapshot()), "live tuning names before JSON conversion")
    var other := Growth.new()
    check(other.entry("OC_YIELD").cost == 5 and other.tune("OC_YIELD") == 0, "separate tuning per profile")
    var initial := state.stamps
    state.reward("patrol")
    check(state.stamps == initial + 8 and state.xp == 1050, "max yield")
    state.settings.skip = true
    state.archive["0"] = {"mask": 1, "delay": 33.25, "away": true, "gold": 2}
    state.badge("ACH_READ")
    var data = JSON.parse_string(JSON.stringify(state.snapshot()))
    check(other.restore(data) and other.stamps == state.stamps and other.xp == state.xp, "JSON roundtrip")
    var cold := Growth.new()
    check(cold.restore(data) and cold.entry("OC_SPEED").cost == 35 and other.entry("OC_SPEED").cost == 35,
            "opening a price list before or after restoring gives the same costs")
    check(cold.entry("OC_SPEED") != other.entry("OC_SPEED") and Growth.new().entry("OC_SPEED").cost == 5,
            "restored tuning is private to each save")
    check(other.fame == 4 and other.has("ACH_READ") and other.settings.skip, "badges and preferences")
    check(other.current_chain() == 1 and other.archive["0"].delay == 33.25, "activity snapshot")
    check(other.tune("OC_SPEED") == 10 and other.entry("OC_SPEED").cost == 35, "restore tuning cost")
    other.tick(34)
    check(other.archive["0"].delay == 0 and state.archive["0"].delay == 33.25, "independent state")
    for invalid in [{"xp": -1}, {"stamps": 0.25}, {"owned": ["BOGUS"]}, {"tuning": {"OC_SPEED": 11}},
            {"tuning": {1: 1}},
            {"runs":{"route":3}}, {"runs":{"question":18}}, {"runs":{"oc_cd":"bad"}},
            {"runs":{"read_sample":-1}}, {"runs":{"read_sample":"1"}}, {"runs":{"read_sample":0.5}},
            {"runs":{"stage":0}}, {"archive":{"-1":{"gold":1,"away":false,"mask":24,"delay":0}}}]:
        var bad: Dictionary = data.duplicate(true)
        bad.merge(invalid, true)
        check(not other.restore(bad) and other.xp == state.xp, "corrupt snapshot")


func proof_history() -> void:
    var later := Growth.Research.new()
    var earlier := Growth.Research.new()
    var bound: Dictionary = earlier.facts
    later.inherit_until(7)
    var snapshot := later.snapshot()
    check(earlier.restore(snapshot) and bound.size() == 42, "all proofs reach the bound notebook")
    for ch in later.TOPICS.size():
        for id in later.TOPICS[ch]:
            check(earlier.chapter(id) == ch and earlier.proved(id), "restored proof " + id)
    snapshot.facts.erase("strap")
    check(not earlier.restore(snapshot) and earlier.proved("strap"), "a sealed chapter needs every proof")
    check(earlier.restore(Growth.Research.new().snapshot()) and bound.is_empty() and later.facts.size() == 42,
            "switching to an earlier save replaces only that profile's proofs")


func _initialize() -> void:
    proof_history()
    catalog()
    choices()
    opening_budget()
    direct_path()
    split_postage()
    receipts()
    activities()
    persistence()
    print("Growth economy: 33 upgrades, 15 badges, 15 levels, 68 opening saves, 39 finale locks, %d failures" % failures)
    quit(1 if failures else 0)
