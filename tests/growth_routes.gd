extends SceneTree
## godot --headless --fixed-fps 60 --script res://tests/growth_routes.gd
## Warp to each pickup and dispatch desk. Cover the actual mail runs with movement keys.
const Campaign := preload("res://city/campaign.tscn")
var game
var runtime
var state
var path := "user://routes_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL ", label, " zone ", game.zone, " at ", game.hero.position,
                " mode ", game.mode, " clock ", runtime._mail)


func frames(n: int) -> void:
    for i in n:
        await physics_frame


func key(code: Key, down: bool) -> void:
    var event := InputEventKey.new()
    event.physical_keycode = code
    event.keycode = code
    event.pressed = down
    Input.parse_input_event(event)
    Input.flush_buffered_events()


func tap(code: Key = KEY_E) -> void:
    key(code, true)
    await frames(2)
    key(code, false)
    await frames(2)


func at(x: float) -> void:
    game.hero.position = Vector2(x, 772)
    game.hero.velocity = Vector2.ZERO
    await frames(4)


func travel(index: int) -> void:
    game.travel(index)
    await frames(4)
    check(game.zone == index and game.mode == game.Mode.FIELD, "arrive")


func dispatch(code: Key = KEY_E) -> void:
    await travel(1)
    await at(runtime.get_node("Routes/Dispatch").position.x)
    await tap(code)


func mail() -> void:
    for i in 3:
        if i == 1:
            check(state.purchase("MOV_DASH") and state.purchase("MOV_WIRE"), "wire for upper box")
        if i == 2:
            check(state.purchase("MOV_AGILE"), "agility for S rank")
        game.apply_growth()
        var confirm: Key = [KEY_E, KEY_ENTER, KEY_KP_ENTER][i]
        await dispatch(confirm)
        var cutoff: float = [8.68, 13.94, 13.68][i]
        check(game.zone == 0 and runtime._mail > 24.0 and is_equal_approx(runtime._rank_time, cutoff), "mail rank window")
        if i == 0:
            var old_clock := [runtime._mail, runtime._elapsed]
            runtime._mail = 15.
            runtime._elapsed = 3.68
            runtime._show_route()
            var route: Label = runtime.get_node("Overlay/Clock/Route")
            check("15.0" in route.text and " 5.0" in route.text, "rank counts remaining seconds")
            runtime._mail = 9.
            runtime._elapsed = 9.
            runtime._show_route()
            check("9.0" in route.text and tr("일반 완료 가능") in route.text, "no expired S target")
            runtime._mail = old_clock[0]
            runtime._elapsed = old_clock[1]
            runtime._show_route()
        if game.zone != 0:
            return
        if i == 0:
            var start: Vector2 = game.hero.position
            await at(game.points.get_node("Desk").position.x)
            for button in [KEY_ENTER, KEY_KP_ENTER]:
                await tap(button)
                check(game.mode == game.Mode.FIELD and runtime._mail > 0, "delivery blocks workshop shortcut")
                if game.mode != game.Mode.FIELD:
                    await tap(KEY_ESCAPE)
            await at(start.x)
        var target: Vector2 = runtime.get_node("Routes/Mail%d" % i).position
        check(runtime.get_node("Postbox").position == target - Vector2(0, 103), "rotated mailbox")
        var jumps := [[710.0,3790.0],[690.0],[]][i] as Array
        key(KEY_D, true)
        key(KEY_SHIFT, true)
        for f in 1200:
            if game.hero.position.x >= target.x - 12:
                break
            if not jumps.is_empty() and game.hero.position.x >= jumps.front():
                jumps.pop_front()
                await tap(KEY_SPACE)
            await physics_frame
        key(KEY_D, false)
        key(KEY_SHIFT, false)
        await frames(3)
        if i == 1:
            key(KEY_SHIFT, true)
            await frames(2)
            key(KEY_SHIFT, false)
            check(game.hero._dash_time > 0, "dash immediately before the cable")
            var ring = game._hook()
            var landing: float = ring.global_position.x - 64.0 if ring else INF
            await tap(KEY_F)
            check(game.mode == game.Mode.BUSY and game.hero._dash_time == 0 and not game.hero.get_node("Wake").emitting,
                    "the cable takes over the dash")
            await frames(40)
            check(game.hero.is_physics_processing() and absf(game.hero.position.x - landing) < 2.0,
                    "no leftover impulse after leaving the cable")
            key(KEY_D, true)
            for tick in 80:
                if game.hero.position.x >= target.x - 12:
                    break
                await physics_frame
            key(KEY_D, false)
            await frames(3)
        print("Express %d in %.2fs (S %.2fs)" % [i+1, runtime._elapsed, cutoff])
        check(runtime._elapsed > 0.0 and runtime._elapsed < cutoff - 0.4, "S reachable without clock adjustment")
        check(game.hero.position.distance_to(target) < 106, "reach mail target %d" % i)
        # Advance the actual field timer close to either side of the rank boundary.
        var fast := i != 2
        check(runtime._rings>=1 and is_equal_approx(runtime._rank_time,cutoff+runtime._rings*runtime.ring_seconds),"rings extend S once")
        if i < 2:
            check(runtime._rings == 3, "all three rings by jump or cable on route %d" % i)
        runtime.field_tick(runtime._rank_time + (-0.4 if fast else 0.4) - runtime._elapsed)
        var prior: int = state.xp
        await tap(confirm)
        check(state.xp == prior + (35 if fast else 25), "S versus standard XP")
        check(state.runs.get("route") == (i + 1) % 3 and runtime._mail == 0, "complete delivery")
        var district: int = runtime.DESTINATIONS[i]
        var restored = state.get_script().new()
        check(restored.restore(state.snapshot()) and restored.runs.has("thanks_%d" % district),
                "recipient remembers the parcel across a save")
        check(runtime.take_thanks(6) == "" and runtime.take_thanks(district) == runtime.mail_reply[i]
                and runtime.take_thanks(district) == "", "only the intended recipient responds once")
        check(state.runs.get("mail_cd", 0) > 59, "mail cooldown starts")
        await dispatch()
        check(game.zone == 1 and runtime._mail == 0, "cooldown blocks immediate repeat")
        state.tick(60)
    await dispatch()
    var chest = game.points.get_node("chest")
    await at(chest.position.x)
    check(game._nearest()==chest and state.has("SYS_REVERT") and not game.has("chest"),
            "active chest on the timed route")
    var left: float = runtime._mail
    await tap(KEY_X)
    check(not game.has("chest") and game.mode == game.Mode.FIELD and runtime._mail < left,
            "the chest cannot interrupt an express run")
    if game.mode != game.Mode.FIELD:
        game._field()
    await read_during_delivery()
    runtime.field_tick(25.1)
    check(runtime._mail == 0 and state.runs.route == 0 and state.runs.mail_cd == 0, "expired mail")


func read_during_delivery() -> void:
    state.unlock_old(["SYS_ECHO"])
    state.research.prove("time")
    state.tuning_levels["OC_AUTO"] = 1
    state.runs.chain_time = 3.0
    state.runs.chain = 2
    runtime.salvage.catch_left = 1.0
    var street: float = runtime._mail
    await tap(KEY_R)
    check(game.echo_left > 0 and not game.film_paused and runtime._mail < street,
        "a moving street echo does not stop a delivery")
    await tap(KEY_R)
    check(game.film_paused and not game.hero.can_move, "open frame review while delivering")
    var before := [runtime._mail, runtime._elapsed, state.runs.chain_time, runtime.salvage.catch_left]
    var first: float = game.echo_left
    await tap(KEY_D)
    await frames(90)
    check(game.echo_left < first and game.film_paused, "step to a different frame")
    check(not runtime.get_node("Visuals/Patch/Catch").visible and not game.hud.prompt.visible,
        "no street actions in a paused frame")
    check(before == [runtime._mail, runtime._elapsed, state.runs.chain_time, runtime.salvage.catch_left],
        "stop delivery, rank, chain and high-five clocks during inspection")
    await tap(KEY_ESCAPE)
    check(not game.film_paused and game.hero.can_move and runtime._mail < before[0]
            and runtime._mail > before[0] - 0.3 and state.runs.chain_time < before[2]
            and runtime.salvage.catch_left > before[3] - 0.3, "resume without charging review time")
    state.tuning_levels.erase("OC_AUTO")
    state.runs.chain_time = 0.0
    state.runs.chain = 0
    runtime.salvage.catch_left = 0


func pickups() -> void:
    state.tick(130)
    # Supply the air upgrade so the late legacy profile needs the five-stamp interview.
    state.unlock_old(["SYS_REVERT","MOV_FLOW"])
    check(state.purchase("ECO_STAMP"), "third rift")
    for district in range(7):
        await travel(district)
        for i in 3:
            var marker: Vector2 = runtime.routes.get_child(i).position
            if marker.y != 772:
                continue
            await at(marker.x)
            var label := "rift %d:%d" % [district, i]
            check(runtime.nearest() == i and not runtime._story_priority(), label + " priority")
            var before: int = state.xp
            if district == 1 and i == 0:
                check(game.hud.prompt.visible, "stopping to inspect the seam offers an action")
                key(KEY_D, true)
                await frames(5)
                check(not runtime.studying() and not game.hud.prompt.visible, "walking over paving is not an invitation")
                check(state.xp == before and runtime.nearest() == i, "walking does not collect before automation")
                await tap()
                key(KEY_D, false)
            elif district == 0 and i == 1:
                await tap(KEY_ENTER)
            else:
                await tap()
            check(state.xp == before + 15 and (int(runtime.area.mask) & (1 << i)) != 0, label + " collection")
            if game.mode != game.Mode.FIELD:
                game._field()
        # Model an unfunded legacy tool while both ordinary rifts are gone.
        game.record.level = 6
        state.stamps = 0
        runtime.refresh()
        for x in [runtime.routes.get_node("Rescue").position.x, runtime.routes.get_node("Reserve").position.x]:
            await at(x)
            check(runtime.nearest() == 4 and not runtime._story_priority(), "rescue point blocked")
            var prior: int = state.xp
            await tap()
            check(state.xp == prior + 15, "rescue pickup")
            check(runtime.nearest() != 4, "second rescue needs movement")
        check(not runtime.emergency, "rescue ends when funded")


func overclock() -> void:
    state.tick(150)
    state.can_fix_owl = true
    game.record.level = 7
    state.unlock_old(["SYS_OWL"])
    state.prior_film = false
    await travel(6)
    await at(game.points.get_node("reverse").position.x)
    await tap()
    var layer: CanvasLayer = game.get_node("Growth/Challenges")
    check(layer.visible and state.rank() == 10, "tower overclock at level 10")
    if not layer.visible:
        return
    var clock := layer.get_node("Overclock")
    check(clock._actor.film_stage() == 0 and not clock._actor.clip.is_playing(), "No free full animation on tower entry")
    await tap(KEY_ESCAPE)
    check(not layer.visible and state.runs.get("oc_cd", 0) == 0, "cancel is free")
    await tap()
    await tap()
    var target := 0
    var moving: Key = KEY_NONE
    var before: int = state.xp
    for f in 3650:
        if not layer.visible:
            break
        if clock._score == clock._needed:
            await tap(KEY_ESCAPE)
            break
        if clock._travel > 0.0 and clock._travel < clock._window * 0.75:
            key(KEY_X, true)
            key(KEY_X, false)
        if moving != KEY_NONE and absf(clock._actor.position.x - clock._pads[target].position.x) < 7:
            key(moving, false)
            moving = KEY_NONE
        if moving == KEY_NONE and clock._floor == target and target != clock._goal and clock._score < clock._needed:
            var direction := 1 if clock._goal > target else -1
            target += direction
            if not clock._exists(target):
                key(KEY_E, true)
                key(KEY_E, false)
            moving = KEY_D if direction == 1 else KEY_A
            key(moving, true)
            key(KEY_SPACE, true)
            key(KEY_SPACE, false)
        await physics_frame
    check(not layer.visible and state.xp == before + 80, "tower perfect payout")
    check(state.runs.get("oc_cd", 0) > 89, "tower cooldown")
    await tap()
    check(not layer.visible, "cannot replay immediately")
    state.tick(90)
    check(state.rank() >= 11, "overclock reaches the next rank")
    check(state.purchase("ANI_01"), "restore more frames between runs")
    await tap()
    check(clock._actor.film_stage() == 1 and clock._actor.art._stage == 1, "Replay uses upgraded film")
    check(layer.visible and clock._rank == 1, "level 11 unlocks the next pattern after cooldown")
    await tap(KEY_ESCAPE)


func interview_with_magnet() -> void:
    state.research.inherit_until(7)
    game.record.flags.erase("0:after")
    game.record.flags.erase("0:npc")
    await travel(0)
    runtime.area.mask = 0
    runtime.refresh()
    var witness: Node2D = game.points.get_node("NPC")
    await at(witness.position.x + witness.reach - 2.0)
    check(game._nearest() == witness and runtime.nearest() == 0, "magnet reaches a distant rift beside Toby")
    check(runtime._story_priority() and not runtime._story_priority(true),
        "the local action owns E without blocking passive bonuses")
    await tap()
    check(game.mode == game.Mode.TALK and game.has("npc") and int(runtime.area.mask) == 0,
        "E at the edge of the interview starts the conversation")
    for line in 24:
        if game.mode != game.Mode.TALK:
            break
        await tap()
    await at(runtime.routes.get_child(0).position.x)
    check(runtime.nearest() == 0 and not runtime._story_priority(), "rift available after leaving the interview")
    await tap()
    check((int(runtime.area.mask) & 1) != 0, "rift still collectible after the conversation")


func run() -> void:
    game = Campaign.instantiate()
    game.save_path = path
    root.add_child(game)
    await frames(8)
    game.record.level = 6
    game.state.unlock_old(["SYS_REVERT"])
    game.record.flags.square = true
    for district in range(1, 7):
        for event in game.record.REWARDS:
            game.record.flags["%d:%s" % [district,event]] = true
        game.record.flags["%d:visited" % district] = true
    runtime = game.growth
    state = game.state
    state.earn(35, 300)
    game._field()
    await mail()
    await pickups()
    await overclock()
    await interview_with_magnet()
    game.music.stop_all()
    game.queue_free()
    await frames(5)
    var deadline := Time.get_ticks_msec() + 250
    while Time.get_ticks_msec() < deadline:
        OS.delay_msec(2)
        await process_frame
    print("Growth routes: three deliveries, seven districts, overclock, %d failures" % failures)
    quit(1 if failures else 0)


func _finalize() -> void:
    preload("res://case/save_slot.gd").clear(path)
