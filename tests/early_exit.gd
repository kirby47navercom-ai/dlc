extends "res://tests/automation.gd"
## Leaves the city in the middle of a scene whose progress is already stored.
## The rest of the scene waits for the next visit, and nothing is paid twice.


func enter() -> void:
    city = City.instantiate()
    city.save_path = file + ".city"
    root.add_child(city)
    actor = city.hero
    await frames(8)


func leave_and_return() -> void:
    check(city.record.save_game(), "the scene can be stored")
    await unload()
    await enter()


func words() -> String:
    return city.hud._spoken


func read_out(label: String) -> void:
    for i in 160:
        if city.mode != city.Mode.TALK:
            break
        await tap()
    check(city.mode == city.Mode.FIELD and not city.state.runs.has("untold"), label + " ends in the street")


func resumes(label: String, script: String) -> void:
    check(city.mode == city.Mode.TALK, label + " opens")
    var first := words()
    var wallet := Vector2i(city.state.stamps, city.state.xp)
    await leave_and_return()
    check(city.mode == city.Mode.TALK and not words().is_empty() and (words() == first or words() in script), label + " waits for the next visit")
    check(wallet == Vector2i(city.state.stamps, city.state.xp), label + " pays once")
    await read_out(label)
    await leave_and_return()
    check(city.mode == city.Mode.FIELD, label + " is not repeated")


func fixture(level: int) -> void:
    file = "user://early_exit_%d_%d_%d.json" % [level, OS.get_process_id(), Time.get_ticks_usec()]
    await enter()
    await read_out("first street")
    city.state.earn(500, 2000)
    for k in range(1, level + 1):
        for id in city.record.REWARDS:
            if k < level or id != "won":
                city.record.mark("%d:%s" % [k, id])
        city.record.mark("%d:asked" % k)
        city.record.mark("%d:visited" % k)
    city.record.level = level
    city.state.research.inherit_until(level + 1)
    for entry in city.state.upgrades:
        if entry.id != "SYS_OWL" and city.state.reason(entry.id) == "":
            city.state.purchase(entry.id)
    city.record.zone = level
    await leave_and_return()
    await read_out("fixture")


func chapters() -> void:
    for level in range(1, 6):
        var name := "episode %d " % (level + 1)
        await fixture(level)
        var solved: String = city.chapter.solved
        var restored: String = city.chapter.restored
        city._reward("won", solved)
        await frames(4)
        await resumes(name + "verdict", solved)
        city._repair()
        await frames(4)
        await resumes(name + "repair", restored)
        if level < 5:
            city.record.flags.erase("%d:visited" % (level + 1))
            await city.travel(level + 1)
            await frames(20)
            await resumes(name + "next arrival", city.chapter.intro)
        await unload()


func ending() -> void:
    await fixture(6)
    city._reward("won", city.chapter.solved)
    await frames(4)
    await leave_and_return()
    check(city.zone == 6 and city.mode == city.Mode.TALK, "the tower scene resumes at the tower")
    for i in 200:
        if city.zone == 1:
            break
        if city.get_node("HUD/Dispatch").visible:
            await tap(KEY_Q)
            await tap(KEY_D)
            await tap()
            await frames(30)
            continue
        await tap()
    await frames(20)
    await leave_and_return()
    check(city.zone == 1 and city.mode == city.Mode.TALK and not city.record.has("square"), "the square scene resumes at the square")
    var before := Vector2i(city.state.stamps, city.state.xp)
    for i in 160:
        if city.zone == 0 and city.mode == city.Mode.FIELD:
            break
        await tap()
    var notice: String = city.hud.notice.get_node("Line").text
    check(city.zone == 0 and city.hud.notice.visible and notice == city.goal().strip_edges(),
            "after resuming, the way home shows Otto's repair and no receipt")
    check(before == Vector2i(city.state.stamps, city.state.xp), "the square never rewards a replay")
    await tap(KEY_V)
    check(city.state.has("ACH_FINAL") and city.mode == city.Mode.FIELD, "no practice with Otto asleep in her arms")
    var shop: Node = city.growth.shop
    city.growth.open()
    shop._write_note("MOV_BASE", "")
    check(shop.otto_still and not shop.get_node("Banner/Otto").visible, "a restored part gets no answer from a silent Otto")
    await unload()


func credits() -> void:
    await fixture(6)
    city._roll()
    for i in 12:
        await tap()
        await frames(6)
    check(city.mode == city.Mode.CREDITS, "keys left from the last conversation keep the credits")
    await frames(ceili(city.credits_quiet * 60.0) + 6)
    await tap()
    check(city.mode == city.Mode.FIELD, "a deliberate key closes the credits")
    var notice: String = city.hud.notice.get_node("Line").text
    check(not city.state.has("ACH_FINAL") or (city.state.entry("ACH_FINAL").title in notice and "+" not in notice),
            "after the credits, show the earned badge")
    city._roll()
    await tap(KEY_ESCAPE)
    check(city.mode == city.Mode.FIELD, "Esc closes the credits at once")
    await unload()


func overclock() -> void:
    await fixture(6)
    city.state.runs.erase("oc_cd")
    var before := Vector2i(city.state.stamps, city.state.xp)
    city.growth.overclock()
    await frames(3)
    await tap()
    var game_panel: Node = city.growth.games.get_node("Overclock")
    game_panel._score = game_panel._needed - 1
    game_panel._charged = true
    game_panel._floor = game_panel._goal
    game_panel._actor.position = game_panel._pads[game_panel._goal].position
    await frames(4)
    var paid := Vector2i(city.state.stamps, city.state.xp)
    check(paid.x > before.x and paid.y > before.y, "the goal pays at once")
    await tap(KEY_ESCAPE)
    await frames(4)
    check(city.mode == city.Mode.FIELD and paid == Vector2i(city.state.stamps, city.state.xp), "closing the finished run pays nothing more")
    await unload()
    await enter()
    check(paid == Vector2i(city.state.stamps, city.state.xp), "the reward was stored")
    await unload()


func play() -> void:
    await chapters()
    await ending()
    await credits()
    await overclock()
    await drain_audio()
    print("Early exit · 14 scenes, square, credits, overclock · %d failures" % failures)
    quit(1 if failures else 0)
