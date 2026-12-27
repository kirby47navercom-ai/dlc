extends "res://tests/playthrough.gd"
## godot --headless --fixed-fps 60 --script res://tests/growth_loop.gd
## Spend all six stamps on artwork and investigation, then recover movement via rifts.
## The station fixture isolates repeat payouts.

const Campaign := preload("res://city/campaign.tscn")
var city
var problems := 0


func check(ok: bool, note: String) -> void:
    if not ok:
        problems += 1
        printerr("FAIL growth loop: ", note)


func spend(id: String, sequence: Array) -> void:
    for code: Key in sequence:
        await tap(code)
    await tap()
    await frames(44)
    check(book.growth.has(id), "purchase " + id)


func fragment(index: int) -> void:
    var site: Node2D = game.growth.routes.get_child(index)
    await go(site.position.x, false)
    check(game.growth.nearest() == index, "approach fragment %d" % index)
    var before: int = book.stamps
    await tap()
    check(book.stamps == before + 2, "collect fragment %d" % index)
    await tap()
    check(book.stamps == before + 2, "no farming one position")


func locked_badges() -> void:
    await tap(KEY_B)
    check(game.mode == Mode.FIELD and not game.growth.shop.visible, "B locked with evidence %d" % book.evidence)
    if game.growth.shop.visible:
        await tap(KEY_ESCAPE)


func invest_first() -> void:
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
    check(book.stage == Stage.CENSORED and not actor.mobility, "feature loss")
    await locked_badges()
    await go(alley_x("Hat") - 3)
    await tap()
    await finish_lines()
    await locked_badges()
    await go(1222)
    await tap()
    await finish_lines()
    check(book.evidence == 3 and book.xp == 45 and book.stamps == 6, "first budget")
    await tap(KEY_B)
    check(game.growth.shop.visible and game.growth.shop.get_node("Desk/Badges").visible, "badge page unlocked")
    await tap(KEY_ESCAPE)
    await go(alley_x("Bench") - 61)
    await tap()
    check(game.mode == Mode.BENCH, "workshop")
    var first_budget:int=book.stamps
    for confirm in [KEY_E,KEY_E,KEY_ENTER,KEY_SPACE,KEY_E]:
        await tap(confirm)
        check(book.stamps==first_budget and game.growth.shop._pending.is_empty(),"open desk without spending stamps")
    await ResearchInput.read_offer(game.growth.shop)
    await spend("GFX_01", [])
    await spend("UI_GUIDE", [KEY_A])
    await spend("UI_LENS", [KEY_S])
    await tap(KEY_ESCAPE)
    check(book.stamps == 0 and book.growth.pixels() == 9 and not actor.mobility, "empty budget")
    await tap(KEY_TAB)
    await tap(KEY_F)
    await tap(KEY_B)
    check(game.mode == Mode.BAG and game.hud.exhibit.visible and not game.growth.shop.visible,
            "the letter in the bag owns input")
    await tap(KEY_KP_ENTER)
    check(game.mode == Mode.BAG and not game.hud.exhibit.visible, "keypad closes just the letter")
    await tap(KEY_ESCAPE)
    await snap("free_choice")
    game.queue_free()
    await frames(5)
    spawn()
    await frames(10)
    check(game.mode == Mode.RESUME and book.stamps == 0 and book.stage == Stage.CENSORED, "reload empty budget")
    await tap()
    for id in ["GFX_01", "UI_GUIDE", "UI_LENS"]:
        check(book.growth.has(id), "restore " + id)
    check(not actor.mobility and not game.growth.emergency, "regular fragments first")
    await fragment(0)
    await fragment(1)
    check(book.stamps == 4 and book.xp == 75 and game.growth.area.mask == 3, "normal route recovers movement cost")
    check(game.growth.area.delay > 0 and not game.growth.emergency, "regular cooldown starts")
    # Spend again while both normal pickups are gone. The safety net must now appear.
    await go(alley_x("Bench") - 61)
    await tap()
    await spend("UI_RING", [KEY_D, KEY_D, KEY_S, KEY_S])
    await tap(KEY_ESCAPE)
    check(book.stamps == 1 and game.growth.emergency, "emergency fragment enabled")
    await snap("emergency_fragment")
    await fragment(4)
    check(book.stamps == 3 and not game.growth.emergency, "rescue deactivates at required price")
    var collected: float = actor.position.x
    game.queue_free()
    await frames(5)
    spawn()
    await frames(10)
    await tap()
    var next_rift: Node2D = game.growth.get_node("Rifts").get_child(4)
    check(game.mode == Mode.FIELD and absf(actor.position.x - collected) < 1.0, "resume at collected rift")
    check(next_rift.position.x == game.growth.routes.get_node("Reserve").position.x
            and absf(next_rift.position.x - collected) > 200.0, "reserve location persists across reload")
    await repair(Stage.MOBILITY)
    check(actor.mobility and book.stamps == 0 and book.xp == 90, "recovered movement")
    await tap(KEY_SPACE)
    check(not actor.is_on_floor() and actor.velocity.y < 0, "jump works after rescue")
    game.queue_free()
    await frames(5)
    if not problems:
        print("PASS locked B, optional purchases, reload, regular and emergency fragments, recovered jump")


func open_report() -> void:
    await tap(KEY_V)
    check(city.growth.games.visible, "open NPC report")


func argue(correct: bool, close_key: Key = KEY_E) -> void:
    var panel: Control = city.get_node("Growth/Challenges/Report")
    var question: PackedStringArray = city.state.CATALOG.reports[int(city.state.runs.question)].split("|")
    key(KEY_E, true)
    await frames(24)
    var cards: Node = panel.get_node("Ring/Choices")
    for i in 4:
        var shown: String = cards.get_child(panel._cursor).get_node("Name").text
        if (shown == question[1]) == correct:
            break
        await tap(KEY_D)
    key(KEY_E, false)
    await frames(3)
    if correct:
        check(panel.get_node("Explanation").visible, "evidence accepted")
        var paid := Vector2i(city.state.stamps,city.state.xp)
        check(city.state.runs.question == -1, "settled before closing the explanation")
        await tap(close_key)
        check(Vector2i(city.state.stamps,city.state.xp) == paid, "closing never pays twice")
        check(city.mode == city.Mode.FIELD, "back to field")
    else:
        check(panel.get_node("Hint").text.replace("\n"," ") == tr(question[5]), "error hint")


func spawn_station() -> void:
    city = Campaign.instantiate()
    city.save_path = file + ".city"
    root.add_child(city)
    await frames(12)
    for i in 15:
        if city.mode != city.Mode.TALK:
            break
        await tap()
    actor = city.hero


func repeated_reports() -> void:
    await spawn_station()
    # Supply the press achievement to test how the first error is treated on resume.
    check(city.state.purchase("SYS_INTER"), "interrogation node")
    city.state.badge("ACH_PRESS")
    city.apply_growth()
    await go(city.growth.routes.get_child(0).position.x, false)
    await tap()
    check(city.state.current_chain() == 1, "patrol starts chain")
    check(city.state.runs.seals == 1, "first commission stamp")
    await go(city.points.get_node("NPC").position.x - 75, false)
    var recent: Array[int] = []
    var before: int = city.state.stamps
    for i in 6:
        await open_report()
        if not city.growth.games.visible:
            break
        var question := int(city.state.runs.question)
        check(question not in recent, "last three questions excluded")
        recent.push_back(question)
        if recent.size() > 3:
            recent.pop_front()
        var prior_xp: int = city.state.xp
        var prior_stamps: int = city.state.stamps
        if i < 2:
            await argue(false)
            check(city.get_node("Growth/Challenges/Report/Letter/Shield").text == "우표 차감 면제\n무오답 보너스 제외", "first error shields stamps only")
            await tap(KEY_ESCAPE)
            check(city.state.stamps == prior_stamps and city.state.xp == prior_xp, "no cancellation payout")
            check(city.state.runs.mistakes == 1, "mistake saved")
            check(not city.state.has_report(question),"no clipping for an abandoned answer")
            if i == 0:
                city.music.stop_all()
                city.queue_free()
                await frames(6)
                await spawn_station()
                check(city.state.runs.mistakes == 1 and city.state.stamps == prior_stamps, "retry survives reload")
                await go(city.points.get_node("NPC").position.x - 75, false)
            await open_report()
            check(city.state.runs.question == question, "same question on retry")
            var panel: Control = city.get_node("Growth/Challenges/Report")
            check(panel.get_node("Letter/Shield").text == "우표 차감 면제\n무오답 보너스 제외"
                    and panel.get_node("Letter/Task").text == "재검토", "retry keeps the previous mistake and hint")
            if i == 1:
                await argue(false)
                check(panel.get_node("Letter/Shield").text == "오답  2회",
                        "cannot reuse shield by cancelling")
        await argue(true, KEY_ESCAPE if i == 5 else KEY_E)
        check(city.state.has_report(question),"evidence filed with the right resolution")
        check(city.state.runs.mistakes == 0 and city.state.runs.reports_1 == i + 1, "report count")
        match i:
            0:
                check(city.state.stamps == before + 4 + 2 and city.state.xp == prior_xp + 38 + 25,
                        "protected report, 25 percent chain and commission")
                check(city.state.runs.seals == 0 and city.state.runs.commission == 1 and city.state.runs.commission_cd > 0, "commission once after reload")
            1:
                check(city.state.stamps == prior_stamps + 2 and city.state.current_chain() == 1,
                        "second error penalty, same-kind reset")
            2:
                check(city.state.has("ACH_ZERO"), "achievement on first mistake-free report")
            5:
                check(city.state.stamps == prior_stamps + 2 and city.state.xp == prior_xp + 15,
                        "sixth report diminished, permanent bonus retained")
    city.music.stop_all()
    city.queue_free()
    await frames(6)
    if not problems:
        print("PASS report chain, cancellation, error protection, unique history, sixth-report payout")


func play() -> void:
    file = "user://growth_loop_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
    await invest_first()
    await repeated_reports()
    var deadline := Time.get_ticks_msec() + 250
    while Time.get_ticks_msec() < deadline:
        OS.delay_msec(2)
        await process_frame
    print("Growth loop: %d failures" % problems)
    quit(1 if problems else 0)


func _finalize() -> void:
    for path in [file, file + ".city"]:
        preload("res://case/save_slot.gd").clear(path)
