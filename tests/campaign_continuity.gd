extends "res://tests/playthrough.gd"
## godot --headless --fixed-fps 60 --script res://tests/campaign_continuity.gd
## Play through the shipping entry point using only keys. No save fixtures, relocations,
## direct purchases, chapter flags, debug travel, or map shortcuts.
const ANSWERS := preload("res://tests/city_play.gd").ANSWERS
var city
var phase := "post office"
var pilot := preload("res://tests/upper_input.gd").new()
var deposits := 0
var rail := false
var boardings := 0
var presses := 0
var spoken := 0
var device_name := "keyboard"


func key(code: Key, pressed: bool) -> void:
    # 여러 물리 틱을 한 프레임에 그릴 때도 누른 순간과 놓은 순간을 구분한다.
    if pressed:
        presses+=1
        if code==KEY_E and is_instance_valid(game):
            var speaker = city if city else game
            if speaker.mode==speaker.Mode.TALK:
                spoken+=1
    send_input(code, pressed)
    Input.flush_buffered_events()


func send_input(code: Key, pressed: bool) -> void:
    super.key(code, pressed)


func check(ok: bool, note: String) -> void:
    if ok:
        return
    var wallet = city.state if city else book.growth
    printerr("FAIL ", phase, " ", note, " hero=", actor.position, " stamps=", wallet.stamps,
            " XP=", wallet.xp, " case=", book.stage, " scene=", game.mode)
    if city:
        printerr("zone=", city.zone, " mode=", city.mode, " level=", city.record.level,
                " nearest=", city._nearest(), " missing=", city.next_feature(), " flags=", city.record.flags)
    quit(1)


func purchase(id: String, sequence: Array = []) -> void:
    for code: Key in sequence:
        await tap(code)
    await ResearchInput.read_offer((city if city else game).growth.shop)
    # After Continue, the original alley and the restored city have separate save objects.
    var wallet = city.state if city else book.growth
    var prior: int = wallet.stamps
    await tap()
    await frames(44)
    check(wallet.has(id) and prior - wallet.stamps == wallet.entry(id).cost, "workshop " + id)


func post_office() -> void:
    spawn()
    await frames(15)
    await finish_lines()
    await go(930, false)
    await tap(KEY_SPACE)
    await go(alley_x("Capsule") - 30)
    await frames(36)
    await tap()
    await frames(66)
    await finish_lines()
    check(book.stage == Stage.CENSORED and not actor.mobility, "censorship")
    for x in [alley_x("Hat") - 3, 1222]:
        await go(x)
        await tap()
        await finish_lines()
    check(book.evidence == 3 and book.stamps == 6, "first budget")
    await go(alley_x("Bench") - 61)
    await tap()
    check(game.growth.shop._recommended=="GFX_01","first offer includes color")
    if rail:
        await purchase("GFX_01")
        check(book.stage==Stage.CENSORED and not actor.mobility,"color does not grant movement")
        for frame in 190:
            if game.growth.shop._recommended=="MOV_BASE": break
            await frames(1)
        check(game.growth.shop._recommended=="MOV_BASE","let the full reaction lead to the jump")
        await purchase("MOV_BASE")
    else:
        await purchase("UI_LENS", [KEY_A, KEY_S])
        await purchase("MOV_BASE", [KEY_A, KEY_A])
    await tap(KEY_ESCAPE)
    await finish_lines()
    check(book.stage == Stage.MOBILITY and actor.mobility, "movement after first choice")
    await go(988)
    await tap(KEY_SPACE)
    await go(854, false)
    await frames(36)
    await tap(KEY_SPACE)
    await frames(8)
    await go(548, false)
    await frames(24)
    await tap()
    await finish_lines()
    check(book.stage == Stage.MOBILITY and book.evidence == 7, "roof before drain")
    await tap(KEY_TAB)
    if rail:
        check(game.mode==Mode.FIELD and not book.growth.has("UI_LENS"),"restored colors do not restore the bag")
    else:
        await tap(KEY_D)
        await tap(KEY_D)
        check(game.mode == Mode.BAG and game.choice == 2, "select early invoice")
        check(not "송장 판독" in game.hud.card.get_node("Keys").text, "premature read action advertised")
        await tap()
    check(book.evidence == 7 and game.mode == Mode.FIELD, "early read does not bypass drain")
    await go(alley_x("Drain") - 2)
    key(KEY_S, true)
    await frames(12)
    await tap()
    key(KEY_S, false)
    if not rail:
        check(game.text.open_book in "\n".join(game.hud._lines), "a lens bought early still gets its errand")
    await finish_lines()
    var expected:=Stage.MOBILITY if rail else Stage.DETAIL
    check(book.stage == expected and book.evidence == 15, "lens advances only when owned")
    await go(alley_x("Bench") - 61)
    await tap()
    investigate.use(self,game)
    # The workbench and the casebook point at the same next tool.
    check(game.next_feature() == game.growth.dossier.registry.next_tool(), "one next tool " + game.next_feature())
    if rail: await investigate.purchase("UI_LENS")
    await investigate.purchase("UI_RING")
    await investigate.purchase("SYS_PRESS")
    if not rail: await investigate.purchase("GFX_01")
    await tap(KEY_ESCAPE)
    if rail:
        var lines: PackedStringArray=game.text.detail_strap.split("\n",false)
        check(game.mode==Mode.TALK and game.hud._spoken==lines[0].get_slice("|",1)
                and "\n".join(game.hud._lines)=="\n".join(lines.slice(1)),"color-first lens errand at the desk")
        await finish_lines()
    check(book.stage == Stage.DETAIL, "purchase cannot skip the invoice")
    await investigate.prove("hat")
    await investigate.prove("strap")
    await tap(KEY_TAB)
    check("송장 판독" in game.hud.card.get_node("Keys").text, "read after drain found")
    await tap()
    await investigate.prove("ink")
    check(book.stage==Stage.TRACE and book.stamps==4,"ink result after advance purchase")
    await tap()
    await investigate.purchase("ANI_01")
    await tap(KEY_ESCAPE)
    await investigate.prove("trail")
    await investigate.prove("tube")
    await go(alley_x("Drain") - 5)
    await submit(3)
    await go(alley_x("Capsule") - 10)
    await submit(2)
    await go(alley_x("Hat") + 4)
    await submit(0)
    check(book.solved == 7 and book.growth.has("ACH_ZERO"), "flawless first case")
    await go(alley_x("Lever") + 2)
    await tap()
    await frames(130)
    await finish_lines()
    await go(alley_x("Gate") - 60)
    await tap()
    await frames(292)
    await finish_lines()
    check(book.stage == Stage.SOLVED and game.mode == Mode.END, "train departure")
    var initial: Dictionary = book.growth.snapshot().duplicate(true)
    deposits=initial.runs.get("posted",0)
    check(initial.xp==175+6*deposits and initial.stamps==5+deposits,"net first case reward")
    var previous_screen: WeakRef = weakref(game.hud)
    await tap()
    await frames(8)
    city = game.city
    actor = city.hero
    check(city.music.get_node("Life/Terminal").playing and not city.music.get_node("Score/Terminal").playing,
        "the first station continues the pipe ambience without granting the score")
    check(city.story.weigh_first in city._arrival_lines(), "one bridge to the remaining weight test")
    await dialogue()
    check(city.state == book.growth and city.record.growth == book.growth, "handoff instance")
    check(not previous_screen.get_ref() and game.hud == city.hud and game.growth == city.growth,
            "only the current city's interface and input handlers survive the tram")
    check(not game.has_node("Sound") and not game.has_node("Epilogue") and not game.has_node("PixelLayer"),
            "first street audio and screen effects are released")
    check(city.state.xp == initial.xp and city.state.stamps == initial.stamps, "handoff balance")
    check(city.state.owned.keys() == initial.owned and city.state.pixels() == 9 and not city.state.research.closed(0) and not city.state.research.proved("weight"), "the last alley record waits for the station")
    await tap(KEY_M)
    check(city.mode == city.Mode.FIELD and not city.state.has("UI_MAP"), "map locked")
    investigate.use(self,city)
    pilot.bind(self,city)
    print("PASS crossing the first case ",city.state.xp," XP · ",city.state.stamps," stamps")


func dialogue() -> void:
    for i in 420:
        if city.mode == city.Mode.BUSY:
            await physics_frame
        elif city.mode == city.Mode.TALK:
            if city.get_node("HUD/Dispatch").visible:
                await tap(KEY_Q)
                await tap(KEY_D)
                await tap()
                await frames(30)
                continue
            await tap()
        else:
            return
    check(false, "dialogue stalled")


func platform_x(id: String) -> float:
    return city.street.get_node("Paths/" + id).position.x


func walk(x: float) -> void:
    check(city.mode == city.Mode.FIELD, "walk")
    var direction := signf(x - actor.position.x)
    if absf(actor.position.x - x) < 5:
        return
    var code := KEY_D if direction > 0 else KEY_A
    key(code, true)
    var steps := ceili(absf(x - actor.position.x) / actor.walk_speed * Engine.physics_ticks_per_second)
    for i in steps + 95:
        if (x - actor.position.x) * direction <= 3:
            break
        await physics_frame
    key(code, false)
    await frames(3)
    check(absf(actor.position.x - x) < 13, "walk to %d" % x)


func reach(id: String) -> void:
    var spot: Node2D = city.points.get_node(id)
    await walk(spot.position.x)
    for i in 65:
        if actor.is_on_floor():
            break
        await physics_frame
    check(actor.is_on_floor() and city._nearest() == spot, "reach " + id)


func inspect(id: String, ability: Key = KEY_NONE) -> void:
    await reach(id)
    if ability != KEY_NONE:
        await tap(ability)
    await tap()
    await dialogue()


func ride(zone: int) -> void:
    check(city.state.has("UI_MAP") and city.mode==city.Mode.FIELD,"map access")
    await tap(KEY_M)
    var route = city.get_node("Book")
    check(route.visible and route._map,"map visible")
    for i in 7:
        if route._at==zone:
            break
        await tap(KEY_D if route._at<zone else KEY_A)
    check(route._at==zone,"destination")
    await tap()
    await dialogue()
    check(city.zone==zone and city.mode==city.Mode.FIELD,"tram to "+str(zone))
    boardings+=1


func exit_at(id: String, zone: int) -> void:
    if rail and city.state.has("UI_MAP") and zone!=city.zone and city.record.level<7:
        await ride(zone)
        return
    await inspect(id)
    check(city.zone == zone and city.mode == city.Mode.FIELD, "exit " + id)


func leap(dash := false) -> void:
    if city.zone == 4:
        for i in 310:
            var wind := fmod(city.clock, 4.8)
            if wind > 1.91 and wind < 3.55 and actor.wind == 0:
                break
            await physics_frame
    key(KEY_D, true)
    key(KEY_SPACE, true)
    if dash:
        key(KEY_SHIFT, true)
    await frames(2)
    key(KEY_SPACE, false)
    check(not actor.is_on_floor(), "jump")
    for i in 76:
        if actor.is_on_floor():
            break
        await physics_frame
    key(KEY_D, false)
    if dash:
        key(KEY_SHIFT, false)
    await frames(2)
    check(actor.is_on_floor() and actor.position.y < 750, "upper platform")


func expect_missing(id: String, clue: String) -> void:
    var guide = city.growth.dossier.registry
    var page: Resource = guide.FILES.page(id)
    var interview := clue=="NPC"
    var label: String = city.chapter.speaker+"의 증언" if interview else city.chapter.clue_names[int(clue=="b")]
    check(not guide.exists(id) and not guide.can_open(page),id+" needs both sources")
    check(guide.location(page)==label and guide.target(page)==city.points.get_node(clue),id+" tracks missing clue")
    check(guide.route_tip(page).contains("주민")==interview,id+" asks only when testimony is missing")
    if id=="key" and not city.thermal:
        check("Q" in guide.route_tip(page),"show thermal control before inspection")


func gather() -> void:
    # 전차 경로는 열쇠와 가방을 먼저 줍고, 도보 경로는 대화와 벽부터 조사한다.
    if rail and city.zone == 3:
        await inspect("b", KEY_Q)
        if city.thermal:
            await tap(KEY_Q)
        expect_missing("key","a")
    if rail and city.zone == 5:
        await inspect("a")
        expect_missing("toby","NPC")
    await inspect("NPC")
    check(city.has("npc"), "interview")
    if city.state.has("SYS_INTER"):
        await tap()
        if city.zone==3:
            check(city.mode==city.Mode.TALK and not city.has("greeted"), "Clara starts over only on the second visit")
            await dialogue()
            check(city.has("greeted"),"repeated greeting complete")
        check(city.mode == city.Mode.ASK, "follow-up questions")
        await tap()
        if city.zone == 5:
            check(city.mode == city.Mode.PROOF,"first-case evidence independent of optional upgrades")
            await tap(KEY_D)
            await tap()
        await dialogue()
        check(city.has("asked"), "question recorded")
    if not city.has("a"):
        if city.zone == 5:
            expect_missing("toby","a")
        await inspect("a", KEY_Q if city.zone in [3, 6] else KEY_NONE)
    if city.zone == 1 and not city.state.research.closed(0):
        await first_memo()
    if city.zone == 3 and not city.has("b"):
        expect_missing("key","b")
    if city.zone == 4:
        await walk(platform_x("RoofStart") - 220)
        await leap()
        await walk(platform_x("RoofStart") + 140)
        await leap(true)
    if not city.has("b"):
        await inspect("b", KEY_R if city.zone in [4, 6] else KEY_NONE)
    check(city.has("a") and city.has("b"), "evidence")


func first_memo() -> void:
    var lead = city.growth.dossier.registry
    check(lead.chapter() == 0 and lead.blocked_device("board"), "the station devices wait for both memos")
    if city.has("asked"):
        check("남지 않은 무게" in city.goal(), "resume the alley question at the station " + city.goal())
    else:
        check(lead.recommend() == 5, "the notebook opens on the unfinished alley record")
    var copy: Dictionary = city.record._decode(JSON.parse_string(JSON.stringify(city.record.snapshot())))
    check(not copy.is_empty() and copy.growth.research.alley_ready() and not copy.growth.research.closed(0),
            "a station save keeps the unfinished memo")
    await investigate.prove("weight")
    await investigate.seal(0,true)
    check(lead.chapter() == 1 and lead.blocked_device("board"), "the station case opens after the first memo")


func solve(id: String) -> void:
    if id == "lens2":
        await walk(city.points.get_node("Hook").position.x)
        await tap(KEY_F)
        await frames(45)
    await reach(id)
    if id in ["scale", "lens0"] and not city.thermal:
        await tap(KEY_Q)
    elif id == "lens1":
        await tap(KEY_R)
    await tap()
    check(city.mode == city.Mode.MACHINE, "open " + id)
    if id == "reverse":
        var panel=city.get_node("Machines")
        check(panel.assembly.fitting,"seat original core")
        await tap(KEY_D)
        await tap(KEY_D)
        await tap()
        for plate in 3:
            for i in 850:
                if panel._golden and not panel._busy and panel.plates.phase == plate:
                    break
                await frames(1)
            check(panel._golden and not panel._busy and panel.plates.phase == plate, "reach plate %d" % plate)
            await tap(KEY_X)
        check(city.state.runs.has("fitted_axis"),"retained original core")
        for i in 350:
            if city.mode != city.Mode.MACHINE:
                break
            await frames(1)
    else:
        for code: Key in ANSWERS[id]:
            await tap(code)
        await frames(84 if id=="type2" else 42)
    await dialogue()
    if id != "reverse":
        check(city.has(id), "complete " + id)
    if id=="lens0":
        check(not city.thermal and city.state.has("ACH_FORGE"),"clear heat overlay, keep unlimited toggle")


func report(zone: int) -> void:
    check(city.has("won"), "resolution")
    await reach("Desk")
    await tap()
    check(city.mode == city.Mode.REPAIR, "report chapter")
    await tap()
    await dialogue()
    check(city.record.level == zone + 1, "next chapter")
    print("PASS district ", zone, " · XP ",city.state.xp," stamps ",city.state.stamps)


func gather_rifts() -> void:
    var field = city.growth
    for i in 3:
        var rift: Node2D=field.get_node("Rifts").get_child(i)
        if rift.visible and field.routes.get_child(i).position.y==772:
            await walk(rift.position.x)
            if rift.visible:
                check(field.nearest()==i,"reach seam")
                await tap()
            check(not rift.visible,"collect seam")


func buy_list(parts: Array) -> void:
    if city.state.has("ECO_CALL"):
        await tap(KEY_C)
    else:
        await reach("Desk")
        await tap()
    check(city.growth.shop.visible,"open tools")
    var linking: bool = "UI_BOARD" in parts and not city.state.has("UI_BOARD")
    for id in parts:
        if not city.state.has(id):
            await investigate.purchase(id)
    await tap(KEY_ESCAPE)
    if linking:
        await frames(32)
        check(city.mode == city.Mode.BOOK and city.notebook._at == 0 and city.notebook._pair == 3
                and city.notebook._thread.is_visible_in_tree(), "show the first pair without proving a new case")
        await tap(KEY_ESCAPE)
    await dialogue()


func ask_again() -> void:
    await reach("NPC")
    await tap()
    check(city.mode==city.Mode.ASK,"interrogate")
    await tap()
    await dialogue()
    check(city.has("asked"),"interrogated")


func collect_proof(id: String, held := false) -> void:
    if not held:
        await pilot.pick(id)
    await investigate.prove(id)


func landing_walk(x: float) -> void:
    await pilot.walk_to(x)
    if not actor.is_on_floor():
        await tap(KEY_S)
    for t in 200:
        if actor.is_on_floor():
            break
        await physics_frame
    check(actor.is_on_floor(),"land "+str(x))


func equipment() -> void:
    print("Proofs ",city.state.research.facts.size()," tools ",city.state.count_branch("")," stamps ",city.state.stamps," XP ",city.state.xp," mail ",city.state.runs.get("posted",0))


func early_terminals() -> void:
    await pilot.leap_to(city.street.get_node("Paths/Lost2"),true)
    for i in range(1,4):
        await inspect("switch%d" % i)
    check(city._all("switch",4) and not city.pixel and not city.state.research.proved("bridge"),"terminals before deduction")
    await reach("Archive")
    await tap()
    check(city.growth.dossier.visible and not city.has("won"),"archive waits for proof even after all four switches")
    await tap(KEY_N)
    for i in [3,2,1]:
        await inspect("switch%d" % i)
    check(city.pixel,"return to the sluice in pixel view")
    await landing_walk(city.points.get_node("switch0").position.x)


func climb_sluice() -> void:
    await pilot.leap_to(city.street.get_node("Paths/Lost2"),true)
    await pilot.jump("Sluice",true,true)


func districts() -> void:
    phase="station"
    if not rail:
        await exit_at("West",0)
        await exit_at("East",1)
    await gather_rifts()
    await gather()
    await reach("board")
    await tap()
    check(not city.has("board") and city.growth.dossier.visible,"board waits for research")
    await tap(KEY_N)
    await exit_at("Copper",1)
    await buy_list(["SYS_INTER","UI_GUIDE","GFX_02","MOV_AGILE"])
    await ask_again()
    var lead=city.growth.dossier.registry
    await investigate.prove("watch")
    check(lead.blocked_device("rail"),"no switch setting before inspecting the track")
    await investigate.prove("iron")
    check(not lead.blocked_device("rail") and lead.blocked_device("board") and "분기 레버" in city.goal(),
            "follow wheel marks to the switch")
    await solve("rail")
    check(not city.has("won") and lead.blocked_device("board"),"route alone does not close the case")
    var mid: Dictionary=city.record._decode(JSON.parse_string(JSON.stringify(city.record.snapshot())))
    check(not mid.is_empty() and mid.flags.has("1:rail") and not mid.flags.has("1:board"),"switch-only checkpoint")
    await investigate.prove("rails")
    await buy_list(["UI_MAP","ANI_02","GFX_03"])
    check(city.street.get_node("Vista").visible and city.state.has("GFX_03"),"panorama in the station")
    await pilot.walk_to(3730)
    await pilot.jump("ClockStep")
    await pilot.jump("Clock")
    await collect_proof("time")
    await investigate.prove("tape")
    await pilot.jump("Signal",true)
    await collect_proof("pause")
    await investigate.seal(1,true)
    await landing_walk(3560)
    check(city._next_device()=="board","finish on the interval between two consignments")
    await solve("board")
    await report(1)
    equipment()
    await exit_at("Copper",2)
    phase="foundry"
    await gather_rifts()
    await gather()
    await buy_list(["SYS_THERM","ECO_STAMP","MOV_DASH","ANI_03","ECO_TOWN"])
    await investigate.prove("lead")
    await pilot.walk_to(3500)
    await pilot.leap_to(city.street.get_node("Paths/Step"))
    await pilot.jump("Sluice",true)
    await collect_proof("mold")
    await investigate.prove("cool")
    await landing_walk(4100)
    await pilot.current("Chimney")
    await collect_proof("ticket")
    await investigate.prove("replace")
    await landing_walk(900)
    await exit_at("West",1)
    await pilot.current("Freight")
    await collect_proof("cart")
    check(city.growth.dossier.registry.return_for_survey(2),"the shelf cannot be inspected at the freight depot")
    await landing_walk(6100)
    await exit_at("Copper",2)
    check(not city.growth.dossier.registry.return_for_survey(2),"the cart leads back to Greta")
    await investigate.seal(2)
    await solve("scale")
    await report(2)
    equipment()
    await buy_list(["SYS_ECHO","GFX_04"])
    await exit_at("East",3)
    phase="garden"
    await gather_rifts()
    await gather()
    await investigate.prove("loop")
    await investigate.prove("key")
    await buy_list(["UI_BOARD"])
    await investigate.prove("glass")
    await buy_list(["ANI_04","ECO_CALL"])
    await pilot.current("Lantern")
    await pilot.jump("Mirror",true,false,true)
    await collect_proof("wall")
    await landing_walk(4435)
    await pilot.current("Lantern")
    await pilot.jump("Loft",true,false,true)
    await pilot.pick("cups")
    var notebook = city.growth.dossier
    var cup_page: Resource = notebook.FILES.page("cups")
    check(notebook.registry.exists("cups") and not notebook.registry.can_open(cup_page), "a receipt cannot open the back room")
    check(not notebook.film_ready("cups") and city.goal()==city.terrace_tip(), "the terrace is the next stop")
    await investigate.focus(3,4)
    await tap()
    check(city.mode==city.Mode.FIELD and not city.reconstruction.active,"book points back to the mirrors")
    await landing_walk(platform_x("Step")-220)
    await pilot.leap_to(city.street.get_node("Paths/Step"))
    for i in 3:
        await pilot.leap_to(city.street.get_node("Paths/Terrace"+str(i)),true)
        await inspect("prism%d" % i)
        check(city.mode==city.Mode.MACHINE, "open terrace mirror %d"%i)
        for j in i+1:
            await tap(KEY_A)
        await tap()
        check(city.mode==city.Mode.FIELD and city.angles[i]==i+1, "set terrace mirror %d"%i)
    check(city._all("prism",3), "all reflected rays converge")
    check(not notebook.film_ready("cups"),"the detective must cross the threshold")
    await reach("Vault")
    await tap()
    check(city.has("room") and city.reconstruction.active and notebook.page.id=="cups","glasshouse opens onto the tea table")
    await collect_proof("cups",true)
    await investigate.prove("flower")
    await investigate.seal(3)
    await inspect("Vault")
    check(city.has("won") and city.points.get_node("NPC").global_position.distance_to(actor.global_position)<520.0,"Clara at the door")
    await report(3)
    equipment()
    await buy_list(["MOV_WIRE","GFX_05"])
    await exit_at("East",4)
    phase="press"
    await gather()
    await investigate.prove("type")
    await buy_list(["ANI_05"])
    await investigate.prove("roller")
    await buy_list(["GFX_06"])
    await pilot.wire("Hanger")
    await pilot.jump("Manuscript",true,false,true)
    await collect_proof("draft")
    await pilot.jump("Type",true,true)
    await collect_proof("edit")
    if rail:
        check(not city.has("won") and city.growth.dossier.registry.blocked_device("type2"),
                "the press cannot print before the film and the case are proved")
    await landing_walk(830)
    if not rail:
        await exit_at("West",1)
    await exit_at("West",0)
    await pilot.walk_to(868)
    await pilot.leap_to(city.street.get_node("Paths/Awning"))
    await pilot.walk_to(868)
    await pilot.jump("PunchLoft",true,true)
    check(city.story.conclusion(city.record)==0,"hypothesis pending comparison")
    await pilot.pick("punch")
    var index = city.growth.dossier.registry
    check(index.exists("punch") and index.room_locked(index.FILES.page("punch")) and not city.growth.dossier.film_ready("punch"),
            "at the post office the test sheet stays in the bag")
    await landing_walk(3410)
    if not rail:
        await exit_at("East",1)
    await exit_at("News",4)
    check(city.growth.dossier.film_ready("punch"),"the originals are kept at the press")
    await collect_proof("punch",true)
    check(city.story.conclusion(city.record)==1,"revise the first hypothesis before publication")
    await investigate.prove("paper")
    await investigate.seal(4)
    await walk(platform_x("RoofStart")-220)
    await leap()
    await walk(platform_x("RoofStart")+140)
    await leap(true)
    for i in 3:
        await walk(actor.position.x+145)
        await leap()
        await reach("type%d" % i)
        if rail and i==0:
            # A save that set the first word under the old presses continues here.
            city.record.mark("4:type0")
        if i==2:
            await solve("type2")
            check(city._all("type",3),"one bed holds all three words")
        else:
            check(city._prompt(city.points.get_node("type%d"%i)).is_empty(),"only the last press takes type")
    await report(4)
    equipment()
    await buy_list(["SYS_REVERT"])
    await exit_at("East",5)
    phase="canal"
    await gather()
    await investigate.prove("toby")
    await buy_list(["ANI_06","GFX_07","ECO_ARCHIVE"])
    await investigate.prove("ledger")
    await inspect("switch0")
    if rail:
        await early_terminals()
    await climb_sluice()
    await collect_proof("boots")
    await investigate.prove("bridge")
    var bridge: Resource = city.growth.dossier.registry.FILES.page("bridge")
    check(city.points.get_node("Archive").caption in bridge.result,"deduction names the remaining archive")
    await pilot.jump("Slip",true,false,true)
    await pilot.jump("Shaft",true)
    await pilot.jump("Log",true)
    await collect_proof("diary")
    await investigate.prove("wing")
    await investigate.seal(5)
    if city.pixel:
        await tap(KEY_T)
    await landing_walk(4640)
    if rail:
        # 단말기는 이미 맞췄다. 추리로 되찾은 전환 기능으로 보관소까지 건넌다.
        for i in [2,3]:
            await reach("switch%d" % i)
            await tap(KEY_T)
    else:
        for i in range(1,4):
            await inspect("switch%d" % i)
    check(city._all("switch",4) and not city.pixel and not city.has("won"),"terminals alone do not restore the archive")
    await inspect("Archive")
    check(city.has("won"),"restore the family record at the archive")
    await report(5)
    await buy_list(["MOV_FLOW"])
    equipment()
    await exit_at("East",6)
    phase="council tower"
    await gather()
    await pilot.walk_to(3580)
    await pilot.jump("Tint")
    await pilot.jump("Beam",true)
    await pilot.jump("Aurora",true)
    await pilot.jump("Dome",true)
    await collect_proof("sun")
    await investigate.prove("order")
    await landing_walk(2230)
    if not rail:
        await exit_at("West",1)
    await exit_at("News",4)
    await pilot.walk_to(7060)
    await pilot.jump("Blank",true)
    await pilot.jump("Press",true)
    await pilot.jump("Attic",true)
    await pilot.jump("Ballot",true)
    await pilot.pick("consent")
    await landing_walk(6630)
    if not rail:
        await exit_at("West",1)
    await exit_at("Lift",6)
    await collect_proof("consent",true)
    await investigate.prove("double")
    await pilot.wire("Winch")
    await pilot.jump("Finial",true,true,false,true)
    await collect_proof("spare")
    await investigate.prove("reverse")
    await investigate.seal(6,true)
    check(city.state.count_branch("")==32 and city.state.research.sealed==127,"all tools in use before showdown")
    await landing_walk(2810)
    for i in 3:
        await solve("lens%d" % i)
    await solve("reverse")
    check(city.zone==0 and city.record.has("square"),"return via central square")
    await reach("Desk")
    var purse: int = city.state.stamps
    await tap()
    check(city.state.has("SYS_OWL") and not city.growth.workshop_open()
            and purse - city.state.stamps == city.state.entry("SYS_OWL").cost, "the desk repairs Otto at once")
    check(city.state.runs.get("epilogue_pending",false),"ending saved during final purchase")
    await resume_city()
    await preload("res://tests/last_proof_input.gd").run(self,city)
    await dialogue()
    check(city.mode==city.Mode.CREDITS,"credits")
    await tap(KEY_ESCAPE)
    await dialogue()
    check(city.mode == city.Mode.FIELD and not city.growth.press.visible, "credits release the street")
    await tap(KEY_TAB)
    await dialogue()
    check(city.growth.press.visible,"album on first notebook visit")
    await tap(KEY_ESCAPE)
    check(city.mode == city.Mode.BOOK and city.notebook.visible, "skipping the stamp keeps the chosen notebook")
    await tap(KEY_ESCAPE)
    await dialogue()
    check(city.record.level==7 and city.mode==city.Mode.FIELD,"free exploration")
    check(city.state.count_branch("")==33 and city.state.pixels()==1,"original image at final repair")
    check(investigate.trials==50 and investigate.opened==42 and investigate.turns==25 and pilot.visited==15,"all proofs")
    if rail:
        check(boardings>=10,"tram revisits")
        print("PASS tram boardings ",boardings)
    equipment()
    await resume_city()
    check(city.mode==city.Mode.FIELD and city.zone==0,"ending runs only once")
    await exit_at("Lift",1)
    await exit_at("Lift",6)
    await exit_at("West",1)
    await exit_at("Glass",3)
    await exit_at("West",1)
    await exit_at("News",4)
    await exit_at("West",1)
    await exit_at("West",0)
    await exit_at("Drain",5)
    await exit_at("Canal",2)
    print("PASS interrupted final repair, credits once, map-free revisits")


func resume_city() -> void:
    await reload_city()
    check(city.record.level == 7 and city.state.has("SYS_OWL"), "final purchase persisted")


func reload_city() -> void:
    city.music.stop_all()
    game.queue_free()
    city = null
    await frames(6)
    spawn()
    await frames(8)
    check(game.mode == Mode.END, "continue prompt")
    await tap()
    await frames(8)
    city = game.city
    actor = city.hero
    pilot.bind(self,city)
    investigate.use(self,city)


func play() -> void:
    file = "user://continuity_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
    await post_office()
    await districts()
    city.music.stop_all()
    game.queue_free()
    await frames(5)
    var deadline := Time.get_ticks_msec() + 250
    while Time.get_ticks_msec() < deadline:
        OS.delay_msec(2)
        await process_frame
    print("PASS ", device_name, "-only campaign, natural exits, 42 proofs, 33 tools in ",Engine.get_physics_frames()," ticks, ",presses," presses, ",spoken," dialogue advances")
    quit()


func _finalize() -> void:
    for path in [file, file + ".city"]:
        preload("res://case/save_slot.gd").clear(path)
