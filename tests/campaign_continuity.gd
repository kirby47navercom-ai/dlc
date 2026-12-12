extends "res://tests/playthrough.gd"
## godot --headless --fixed-fps 60 --script res://tests/campaign_continuity.gd
## Play through the shipping entry point using only keys. No save fixtures, relocations,
## direct purchases, chapter flags, debug travel, or map shortcuts.
const ANSWERS := preload("res://tests/city_play.gd").ANSWERS
var city
var phase := "post office"


func key(code: Key, pressed: bool) -> void:
    # 여러 물리 틱을 한 프레임에 그릴 때도 누른 순간과 놓은 순간을 구분한다.
    super.key(code, pressed)
    Input.flush_buffered_events()


func check(ok: bool, note: String) -> void:
    if ok:
        return
    printerr("FAIL ", phase, " ", note, " hero=", actor.position, " stamps=", book.stamps,
            " XP=", book.xp, " case=", book.stage, " scene=", game.mode)
    if city:
        printerr("zone=", city.zone, " mode=", city.mode, " level=", city.record.level,
                " nearest=", city._nearest(), " missing=", city.next_feature(), " flags=", city.record.flags)
    quit(1)


func purchase(id: String, sequence: Array = []) -> void:
    for code: Key in sequence:
        await tap(code)
    var prior: int = book.stamps
    await tap()
    await frames(44)
    check(book.growth.has(id) and prior - book.stamps == book.growth.entry(id).cost, "workshop " + id)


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
    await purchase("UI_LENS", [KEY_D, KEY_D, KEY_S])
    await purchase("MOV_BASE", [KEY_A, KEY_A])
    await tap(KEY_ESCAPE)
    await finish_lines()
    check(book.stage == Stage.MOBILITY and actor.mobility, "lens-first movement")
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
    await finish_lines()
    check(book.stage == Stage.DETAIL and book.evidence == 15, "prepaid lens")
    await go(alley_x("Bench") - 61)
    await tap()
    await purchase("UI_RING")
    await purchase("SYS_PRESS", [KEY_A])
    await tap(KEY_ESCAPE)
    check(book.stage == Stage.DETAIL, "purchase cannot skip the invoice")
    await tap(KEY_TAB)
    check("송장 판독" in game.hud.card.get_node("Keys").text, "read after drain found")
    await tap()
    await finish_lines()
    check(book.stage == Stage.TRACE and book.stamps == 6, "read after advance purchase")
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
    check(initial.xp == 175 and initial.stamps == 10, "net first case reward")
    await tap()
    await frames(8)
    city = game.city
    actor = city.hero
    await dialogue()
    check(city.state == book.growth and city.record.growth == book.growth, "handoff instance")
    check(city.state.xp == initial.xp and city.state.stamps == initial.stamps, "handoff balance")
    check(city.state.owned.keys() == initial.owned and city.state.pixels() == 11, "no legacy grants")
    await tap(KEY_M)
    check(city.mode == city.Mode.FIELD and not city.state.has("UI_MAP"), "map locked")
    print("PASS real first case, alternate purchases, 175 XP and 10 stamps retained")


func dialogue() -> void:
    for i in 420:
        if city.mode == city.Mode.BUSY:
            await physics_frame
        elif city.mode == city.Mode.TALK:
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


func exit_at(id: String, zone: int) -> void:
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


func gather() -> void:
    await inspect("NPC")
    check(city.has("npc"), "interview")
    if city.zone != 1:
        await tap()
        check(city.mode == city.Mode.ASK, "follow-up questions")
        await tap()
        if city.zone == 5:
            check(city.mode == city.Mode.PROOF,"first-case evidence independent of optional upgrades")
            await tap(KEY_D)
            await tap()
        await dialogue()
        check(city.has("asked"), "question recorded")
    await inspect("a", KEY_Q if city.zone in [3, 6] else KEY_NONE)
    if city.zone == 4:
        await walk(platform_x("RoofStart") - 220)
        await leap()
        await walk(platform_x("RoofStart") + 140)
        await leap(true)
    await inspect("b", KEY_R if city.zone in [4, 6] else KEY_NONE)
    check(city.has("a") and city.has("b"), "evidence")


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
        await frames(84)
    for code: Key in ANSWERS[id]:
        await tap(code)
    await frames(42)
    await dialogue()
    if id != "reverse":
        check(city.has(id), "complete " + id)


func report(zone: int) -> void:
    check(city.has("won"), "resolution")
    await reach("Desk")
    await tap()
    check(city.mode == city.Mode.REPAIR, "report chapter")
    await tap()
    await dialogue()
    check(city.record.level == zone + 1, "next chapter")
    if zone != 4:
        await tap()
        check(city.mode == city.Mode.WORKSHOP, "normal workshop after report")
        match zone:
            1:
                await purchase("SYS_THERM", [KEY_D, KEY_S, KEY_S])
                await purchase("MOV_DASH", [KEY_A, KEY_S, KEY_S])
            2:
                await purchase("SYS_ECHO")
            3:
                await purchase("MOV_WIRE")
            5:
                await purchase("SYS_REVERT")
        await tap(KEY_ESCAPE)
    print("PASS district ", zone, " on foot; XP ", city.state.xp, " stamps ", city.state.stamps)


func districts() -> void:
    phase = "station"
    await exit_at("West", 0)
    await exit_at("East", 1)
    await gather()
    await inspect("board")
    check(city.mode == city.Mode.FIELD and not city.has("board"), "board blocked without interrogation")
    await exit_at("Copper", 1)
    await reach("Desk")
    await tap()
    await purchase("SYS_INTER")
    await tap(KEY_ESCAPE)
    await solve("board")
    await solve("rail")
    await report(1)
    await exit_at("Copper", 2)
    phase = "foundry"
    await gather()
    await solve("scale")
    await report(2)
    await exit_at("East", 3)
    phase = "garden"
    await gather()
    await walk(platform_x("Step") - 220)
    await leap()
    await walk(platform_x("Step") + 100)
    await leap()
    for i in 3:
        for j in i + 1:
            await inspect("prism%d" % i)
    await inspect("Vault")
    await report(3)
    await exit_at("East", 4)
    phase = "press"
    await gather()
    for i in 3:
        await walk(actor.position.x + 145)
        await leap()
        await solve("type%d" % i)
    await report(4)
    await exit_at("East", 5)
    phase = "canal"
    await gather()
    await inspect("switch0")
    await leap()
    await walk(platform_x("Lost1") + 50)
    await leap()
    for i in range(1, 4):
        await inspect("switch%d" % i)
    await inspect("Archive")
    await report(5)
    await exit_at("East", 6)
    phase = "council tower"
    await gather()
    for i in 3:
        await solve("lens%d" % i)
    await solve("reverse")
    check(city.zone == 0 and city.record.has("square"), "return via central square")
    await reach("Desk")
    await tap()
    await purchase("SYS_OWL")
    check(city.state.runs.get("epilogue_pending", false), "ending saved during final purchase")
    await resume_city()
    await dialogue()
    check(city.mode == city.Mode.CREDITS, "credits")
    await tap()
    await dialogue()
    check(city.record.level == 7 and city.mode == city.Mode.FIELD, "free exploration")
    check(city.state.xp == 865 and city.state.stamps == 37, "clean campaign totals")
    check(not city.state.has("UI_MAP") and city.state.pixels() == 11, "pure utility route")
    await resume_city()
    check(city.mode == city.Mode.FIELD and city.zone == 0, "ending runs only once")
    await exit_at("Lift", 1)
    await exit_at("Lift", 6)
    await exit_at("West", 1)
    await exit_at("Glass", 3)
    await exit_at("West", 1)
    await exit_at("News", 4)
    await exit_at("West", 1)
    await exit_at("West", 0)
    await exit_at("Drain", 5)
    await exit_at("Canal", 2)
    check(city.state.xp == 865 and city.state.stamps == 37, "no duplicate endgame rewards")
    print("PASS interrupted final repair, credits once, map-free revisits")


func resume_city() -> void:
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
    check(city.record.level == 7 and city.state.has("SYS_OWL"), "final purchase persisted")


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
    print("PASS keyboard-only campaign, natural exits, 865 XP, 37 stamps in ", Engine.get_physics_frames(), " ticks")
    quit()


func _finalize() -> void:
    for path in [file, file + ".city"]:
        preload("res://case/save_slot.gd").clear(path)
