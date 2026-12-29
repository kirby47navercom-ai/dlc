extends SceneTree
## godot --headless --fixed-fps 60 --script res://tests/city_play.gd
## Warp between interactable points. Advance dialogue, abilities and puzzles with real key events.
## With a renderer, add -- --capture-dir=<absolute directory> to capture critical states.
const Campaign := preload("res://city/campaign.tscn")
const ANSWERS := {
    "board": [KEY_A, KEY_A, KEY_A, KEY_A, KEY_S, KEY_D, KEY_D, KEY_S, KEY_D, KEY_D, KEY_S,
			KEY_D, KEY_D, KEY_D, KEY_D, KEY_D, KEY_E],
    "rail": [KEY_E, KEY_E, KEY_E],
    "scale": [KEY_D, KEY_E, KEY_A, KEY_E, KEY_E],
    "type2": [KEY_S, KEY_S, KEY_A, KEY_A, KEY_S, KEY_E],
    "lens0": [KEY_D, KEY_E],
    "lens1": [KEY_E],
    "lens2": [KEY_A, KEY_E],
    "reverse": [KEY_X],
}

var game
var file := "user://city_play_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var evidence_dir := ""
var checkpoint := "start"


func _initialize() -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture-dir=") and DisplayServer.get_name() != "headless":
            evidence_dir = arg.trim_prefix("--capture-dir=")
    play.call_deferred()


func check(ok: bool, label: String) -> void:
    if ok:
        return
    printerr("FAIL ", label, " at ", checkpoint, " mode=", game.mode,
            " level=", game.record.level, " zone=", game.record.zone,
            " pos=", game.hero.position, " flags=", game.record.flags)
    quit(1)


func frames(n: int) -> void:
    for i in n:
        await physics_frame


func snap(label: String) -> void:
    if evidence_dir.is_empty():
        return
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    image.save_png(evidence_dir.path_join(label + ".png"))
    image.resize(960, 540, Image.INTERPOLATE_LANCZOS)
    image.save_jpg(evidence_dir.path_join(label + ".jpg"), 0.95)


func key(code: Key, pressed: bool) -> void:
    var event := InputEventKey.new()
    event.physical_keycode = code
    event.keycode = code
    event.pressed = pressed
    Input.parse_input_event(event)


func tap(code: Key = KEY_E) -> void:
    for down in [true, false]:
        key(code, down)
        await frames(2)


func finish_lines() -> void:
    for i in 480:
        if game.mode == game.Mode.BUSY:
            await physics_frame
        elif game.mode == game.Mode.TALK:
            if game.get_node("HUD/Dispatch").visible:
                await tap(KEY_R)
                await tap(KEY_A)
                await tap()
                await frames(30)
                continue
            await tap()
        else:
            return
    check(false, "dialogue or transition stalled")


func spawn() -> void:
    game = Campaign.instantiate()
    game.save_path = file
    root.add_child(game)
    await frames(12)
    await finish_lines()
    check(game.mode == game.Mode.FIELD, "enter field")


func reload_case() -> void:
    var before: Dictionary = game.record.flags.duplicate()
    var zone: int = game.record.zone
    var level: int = game.record.level
    var owned: Dictionary = game.state.owned.duplicate()
    var balance: int = game.state.stamps
    game.queue_free()
    await frames(4)
    await spawn()
    check(game.record.zone == zone and game.record.level == level, "resume location")
    check(game.state.owned == owned and game.state.stamps == balance, "resume purchases")
    for tag in before:
        check(game.record.has(tag), "resume " + tag)
    print("PASS city mid-case reload")


func enter(district: int) -> void:
    checkpoint = "district %d" % district
    if game.record.zone != district:
        game.travel(district)
        await frames(8)
        await finish_lines()
    check(game.mode == game.Mode.FIELD and game.record.zone == district, "travel")


func approach(id: String, from_ground := false) -> void:
    checkpoint = "%d:%s" % [game.record.zone, id]
    check(game.mode == game.Mode.FIELD, "field control")
    var target: Vector2 = game.street.get_node("Points/" + id).position
    if id == "NPC":
        target.x -= 125.0
    if from_ground:
        target.y = game.street.get_node("Street/Ground").position.y
    game.hero.velocity = Vector2.ZERO
    game.hero.position = target
    game.hero.get_node("Follow").reset_smoothing()
    await frames(4)


func interact(id: String, ability: Key = KEY_NONE) -> void:
    await approach(id)
    if ability != KEY_NONE:
        await tap(ability)
    await tap()
    await finish_lines()


func buy(id: String) -> void:
    check(game.state.purchase(id), "purchase " + id)
    game.apply_growth()


func gather(district: int) -> void:
    match district:
        2:
            buy("MOV_DASH")
            buy("SYS_THERM")
        3:
            buy("SYS_ECHO")
        4:
            buy("MOV_WIRE")
    var prefix := "%d:" % district
    await approach("NPC")
    await snap("district_%d" % district)
    await tap()
    await finish_lines()
    if district == 1:
        buy("SYS_INTER")
    else:
        await tap()
        if district==3:
            await finish_lines()
        check(game.mode == game.Mode.ASK, "interrogate")
        await snap("ask_%d" % district)
        await tap()
        if district == 5:
            check(game.mode == game.Mode.PROOF, "present the first parcel")
            await tap(KEY_D)
            await tap()
        await finish_lines()
        check(game.record.has(prefix + "asked"), "interrogation recorded")
    check(game.record.has(prefix + "npc"), "testimony")
    await interact("a", KEY_Q if district in [3, 6] else KEY_NONE)
    check(game.record.has(prefix + "a"), "first evidence")
    if district == 2:
        await reload_case()
    await interact("b", KEY_R if district in [4, 6] else KEY_NONE)
    check(game.record.has(prefix + "b"), "second evidence")


func solve(id: String) -> void:
    if id == "lens2":
        await approach("Hook", true)
        await tap(KEY_F)
        await frames(9)
        await snap("tower_ascent")
        await frames(51)
        var lens: Vector2 = game.street.get_node("Points/lens2").position
        check(game.hero.position.distance_to(lens) < 100, "wire ascent")
        await snap("tower_wire")
    else:
        await approach(id)
    if id in ["lens0", "scale"] and not game.thermal:
        check("Q   " in game.goal(), "%s guide names the heat sight: %s" % [id, game.goal()])
        await tap(KEY_Q)
    elif id == "lens1":
        await tap(KEY_R)
    await tap()
    check(game.mode == game.Mode.MACHINE, "open " + id)
    if id == "lens0":
        await tap(KEY_ESCAPE)
        check(game.mode==game.Mode.FIELD and game.thermal and not game.has(id),"cancel keeps heat for retry")
        await tap()
        check(game.mode==game.Mode.MACHINE,"reopen the unaligned lens")
    if id == "board":
        await tap()
        check(game.mode == game.Mode.MACHINE, "retry wrong arrival")
        await tap(KEY_ESCAPE)
        check(game.mode == game.Mode.FIELD and not game.record.has("1:board"), "cancel station")
        await tap()
        check(game.mode == game.Mode.MACHINE, "reopen station")
    if id == "reverse":
        await tap(KEY_X)
        check(game.mode == game.Mode.MACHINE, "reject early counter")
        var panel=game.get_node("Machines")
        if panel.assembly.fitting:
            await tap(KEY_A)
            await tap(KEY_A)
            await tap()
        for plate in 3:
            for i in 850:
                if panel._golden and not panel._busy and (not panel.plates.active or panel.plates.phase == plate):
                    break
                await frames(1)
            if plate == 0:
                await snap(id)
            check(panel._golden and not panel._busy, "gold signal %d" % plate)
            await tap(KEY_X)
            if not panel.plates.active:
                break
        for i in 350:
            if game.mode != game.Mode.MACHINE:
                break
            await frames(1)
    else:
        await snap(id)
        for code: Key in ANSWERS[id]:
            await tap(code)
        await frames(84 if id=="type2" else 36)
    check(game.mode != game.Mode.MACHINE, "complete " + id)
    if id == "type2":
        check(game.mode == game.Mode.TALK and not game.hud.notice.visible, "nothing covers the printed extra")
    if id == "lens0":
        check(not game.thermal and game.get_node("Effects/Light").color.a==0,"successful lens clears heat")
    await finish_lines()
    if id != "reverse":
        check(game._prompt(game.points.get_node(id)) == "", "solved %s offers nothing to press" % id)


func puzzle(district: int) -> void:
    match district:
        1:
            await solve("rail")
            await solve("board")
        2:
            await solve("scale")
        3:
            for i in 3:
                await interact("prism%d" % i)
                check(game.mode==game.Mode.MACHINE, "open mirror")
                for turn in 3-i:
                    await tap(KEY_D)
                await tap()
                check(game.mode==game.Mode.FIELD and game.angles[i]==i+1, "store mirror direction")
            check(game._all("prism",3),"all beams reach one point")
            await snap("garden_prisms")
            await interact("Vault")
        4:
            await solve("type2")
            check(game._all("type",3), "one bed holds all three words")
            await frames(12)
            check(game.hud.notice.visible and "업적" in game.hud.notice.get_node("Line").text, "the badge waits until the extra is put away")
            await snap("city_receipt")
        5:
            for i in 4:
                await interact("switch%d" % i)
            await snap("canal_switches")
            await interact("Archive")
            buy("SYS_REVERT")
        6:
            for i in 3:
                await solve("lens%d" % i)
            await solve("reverse")
    check(game.record.has("%d:won" % district), "case resolution")


func repair(district: int) -> void:
    if district == 6:
        check(game.record.zone == 0 and game.record.has("square"), "automatic return to post")
    await approach("Desk")
    if district == 6:
        check(not game.record.can_repair(), "owl purchase required")
        await tap()
        await frames(12)
        await snap("city_repair_6")
        check(game.state.has("SYS_OWL") and not game.growth.workshop_open(), "repair the owl without a shop")
        await preload("res://tests/last_proof_input.gd").run(self,game)
    else:
        check(game.record.can_repair(), "repair unlocked")
        await tap()
        check(game.mode == game.Mode.REPAIR, "chapter preview")
        await snap("city_repair_%d" % district)
        await tap()
    await finish_lines()
    check(game.record.level == district + 1, "upgrade")
    if district == 6:
        check(game.mode == game.Mode.CREDITS, "staff roll")
        if not evidence_dir.is_empty():
            await snap("city_credits_begin")
            await frames(380)
            await snap("city_credits")
        await tap(KEY_ESCAPE)
        await finish_lines()
        if game.growth.press.visible:
            await tap(KEY_ESCAPE)
            await finish_lines()
    check(game.mode == game.Mode.FIELD, "return to exploration")


func play() -> void:
    await spawn()
    await tap(KEY_M)
    check(game.mode == game.Mode.FIELD, "locked map")
    check(game.state.stamps == 8 and game.state.xp == 160, "standalone first-case fixture")
    for district in range(1, 7):
        await enter(district)
        await gather(district)
        # This scene fixture focuses on the old street devices. The continuity test plays all proofs.
        game.state.research.inherit_until(district+1)
        if district==6:
            for part in game.state.upgrades:
                if part.id!="SYS_OWL":
                    game.state.unlock_old([part.id])
        await puzzle(district)
        await repair(district)
        print("PASS district ", district, " level ", game.record.level,
                " XP ", game.record.xp(), " stamps ", game.record.stamps())
    check(game.record.xp() == 850 and game.record.stamps() == 35+6, "story and three paired deliveries")
    check(game.state.rank() == 10 and not game.record.can_repair(), "final progression")
    await snap("city_epilogue")
    game.queue_free()
    await frames(4)
    # Like the original case test, give the audio thread wall time to release its last buffers.
    var until := Time.get_ticks_msec() + 250
    while Time.get_ticks_msec() < until:
        OS.delay_msec(2)
        await process_frame
    preload("res://case/save_slot.gd").clear(file)
    print("PASS city campaign, episodes 2–7 and post-credits free exploration")
    quit()
