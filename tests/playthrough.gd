extends SceneTree
## Run with --fixed-fps 60. Key events drive the scene, including its collision shapes.
## Pass -- --capture-dir=<absolute directory> with a renderer for review images.
const CaseScene = preload("res://scenes/main.tscn")
const Game = preload("res://case/game.gd")
const Stage = preload("res://case/investigation.gd").Stage
const Mode = Game.Mode

const ResearchInput = preload("res://tests/evidence_input.gd")
var investigate := ResearchInput.new()
var game
var book
var actor
var evidence_dir := ""
var file := "user://playtest_%d.json" % OS.get_process_id()


func _initialize() -> void:
    node_added.connect(preload("res://tests/checkpoint_guard.gd").watch)
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture-dir="):
            evidence_dir = arg.trim_prefix("--capture-dir=")
    play.call_deferred()


func check(ok: bool, note: String) -> void:
    if not ok:
        printerr("FAIL ", note, " stage=", book.stage, " mode=", game.mode, " pos=", actor.position,
                " proofs=", book.solved, " items=", book.evidence)
        quit(1)


func spawn() -> void:
    game = CaseScene.instantiate()
    book = game.get_node("Investigation")
    book.save_path = file
    actor = game.get_node("World/Detective")
    root.add_child(game)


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
    var input := InputEventKey.new()
    input.physical_keycode = code
    input.keycode = code
    input.pressed = pressed
    Input.parse_input_event(input)


func tap(code: Key = KEY_E) -> void:
    key(code, true)
    await frames(2)
    key(code, false)
    await frames(2)


func finish_lines() -> void:
    for i in 16:
        if game.mode != Mode.TALK:
            return
        await tap()
    check(false, "dialogue did not close")


func alley_x(spot: String) -> float:
    return game.world.spots.get_node(spot).position.x


func go(x: float, sprint := true) -> void:
    var dir := signf(x - actor.position.x)
    var code := KEY_D if dir > 0 else KEY_A
    if sprint:
        key(KEY_SHIFT, true)
    key(code, true)
    var max_walk := ceili(absf(x - actor.position.x) / actor.stripped_speed * Engine.physics_ticks_per_second)
    for i in max_walk + 80:
        if (x - actor.position.x) * dir < 4.0:
            break
        await physics_frame
    key(code, false)
    if sprint:
        key(KEY_SHIFT, false)
    # This helper injects the release inside a physics callback. Deliver it
    # on that tick even when one rendered frame contains four physics steps.
    Input.flush_buffered_events()
    await frames(4)
    check(absf(x - actor.position.x) < 28.0, "walk to %d" % x)


func repair(expected: int) -> void:
    await go(alley_x("Bench") - 61)
    await tap()
    check(game.mode == Mode.BENCH, "bench")
    var guard: Timer = game.growth.shop.get_node("EntryGuard")
    check(not guard.is_stopped(), "guard the suggested purchase after opening the bench")
    await ResearchInput.read_offer(game.growth.shop)
    check(guard.is_stopped(), "a pause enables the suggested purchase")
    await snap("bench%d" % expected)
    if expected==Stage.MOBILITY:
        if not book.growth.has("GFX_01") and book.stamps>=5:
            check(game.growth.shop._recommended=="GFX_01","color on first visit")
            for i in 3: await tap(KEY_A)
        else:
            check(game.growth.shop._recommended=="MOV_BASE","offer jump after an early detour")
    await tap()
    await frames(45)
    await tap(KEY_ESCAPE)
    check(book.stage == expected, "repair")
    await finish_lines()


func submit(index: int) -> void:
    key(KEY_E, true)
    await frames(27)
    check(game.mode == Mode.RING, "hold E to open ring")
    for i in index:
        await tap(KEY_D)
    await snap("ring%d" % index)
    var previous: int = book.solved
    key(KEY_E, false)
    await frames(6)
    check(game.mode == Mode.TALK, "feedback")
    var match_mark := game.hud.get_node("Screen/Matched") as Panel
    if previous == book.solved:
        check(not match_mark.visible and not game.hud.insight.visible,"wrong answer never signals a hit")
    elif book.solved == 7:
        check(game.hud.insight.visible and not match_mark.visible,"case conclusion replaces evidence")
    else:
        check(match_mark.visible and not game.hud.insight.visible,"clue match only")
        check(match_mark.get_node("Icon").texture == game.hud.ring.get_node("Slot%d/Icon"%index).texture,"the submitted evidence is visible")
        await frames(8)
        await snap("matched%d" % book.solved)
    await finish_lines()


func play() -> void:
    spawn()
    await frames(15)
    check(game.mode == Mode.TALK and game.hud.talk.visible, "opening")
    await snap("opening")
    await tap()
    await frames(10)
    await snap("portrait")
    await finish_lines()
    await tap(KEY_TAB)
    check(game.mode == Mode.BAG, "initial bag")
    await tap(KEY_TAB)
    await go(930, false)
    await tap(KEY_SPACE)
    await go(alley_x("Capsule") - 30)
    await frames(36)
    await snap("station")
    await tap()
    await frames(16)
    await snap("red_seal")
    await frames(50)
    check(book.stage == Stage.CENSORED and not actor.mobility, "loss")
    await finish_lines()
    await tap(KEY_SPACE)
    await tap(KEY_TAB)
    check(actor.is_on_floor() and game.mode == Mode.FIELD, "locked jump and bag")
    await go(alley_x("Hat") - 3)
    await frames(8)
    await snap("censored")
    check(game.growth.get_node("Prototype").rate == 6 and not game.world.get_node("City").visible, "stripped")
    await tap()
    await finish_lines()
    await go(1222)
    await tap()
    await finish_lines()
    check(book.evidence == 3 and book.xp == 45 and book.stamps == 6, "strap and plate")
    await repair(Stage.MOBILITY)
    print("PASS loss, both clues, mobility")
    await go(alley_x("Drain") - 2)
    await tap()
    check(book.evidence == 3, "drain needs crouch")
    key(KEY_S, true)
    await frames(12)
    await snap("crouch")
    await tap()
    key(KEY_S, false)
    await finish_lines()
    await go(988)
    await tap(KEY_SPACE)
    await go(854, false)
    await frames(36)
    check(absf(actor.position.y - 606) < 4, "land on moved crate")
    await tap(KEY_SPACE)
    await frames(8)
    await snap("jump")
    await go(548, false)
    await frames(24)
    await snap("roof")
    check(absf(actor.position.y - 435) < 4, "land on canopy")
    await tap()
    await finish_lines()
    check(book.xp == 110 and book.stamps == 11, "roof and drain")
    await repair(Stage.DETAIL)
    await frames(40)
    investigate.use(self,game)
    await tap(KEY_TAB)
    await snap("invoice")
    check("턱끈 대조" in game.hud.card.get_node("Keys").text and "문서 대조" in game.hud._body, "show why the strap comes first")
    await tap()
    check(game.growth.dossier.visible and not book.found(16),"no free invoice")
    check(game.growth.dossier.choice==1,"open the advertised strap record")
    await tap(KEY_N)
    await tap()
    await investigate.purchase("GFX_01")
    await tap(KEY_ESCAPE)
    await investigate.prove("strap")
    await tap(KEY_TAB)
    await tap()
    await investigate.prove("ink")
    check(book.xp == 145 and book.stamps == 11, "read invoice through the ink")
    await tap()
    await ResearchInput.read_offer(game.growth.shop)
    await tap()
    await tap(KEY_ESCAPE)
    await finish_lines()
    check(book.growth.has("UI_RING"), "ring")
    await tap()
    await ResearchInput.read_offer(game.growth.shop)
    await tap()
    await tap(KEY_ESCAPE)
    await finish_lines()
    check(book.stage == Stage.TRACE and book.stamps == 4, "trace")
    await tap()
    await investigate.purchase("ANI_01")
    await tap(KEY_ESCAPE)
    await investigate.prove("hat")
    await investigate.prove("trail")
    print("PASS both jumps, crouch, detail and trace")
    await go(alley_x("Lever"))
    await tap()
    check(book.stage == Stage.TRACE, "lever before proof")
    await go(alley_x("Drain") - 5)
    await submit(0)
    check(book.solved == 0, "wrong evidence")
    await submit(3)
    check(book.solved == 4, "drain proof")
    game.queue_free()
    await frames(4)
    spawn()
    await frames(10)
    check(game.mode == Mode.RESUME and book.solved == 4, "mid-case reload")
    await snap("resume")
    await tap(KEY_R)
    await tap(KEY_ESCAPE)
    await tap()
    check(game.mode == Mode.FIELD and book.solved == 4, "resume after cancelled reset")
    await go(alley_x("Capsule") - 10)
    await submit(2)
    await frames(15)
    check(game.nearby_proof()=="tube","the untested capsule leads to its own record")
    await tap(KEY_N)
    check(game.growth.dossier.visible and game.growth.dossier.choice==4,"open the tube notes from the field")
    await tap(KEY_N)
    await frames(20)
    await go(alley_x("Hat") + 4)
    await submit(0)
    check(book.solved == 7, "all three proofs")
    await go(alley_x("Lever") + 2)
    check(not game.world.through_pipe.playing, "no sound from the sealed rail line")
    await tap()
    check(game.growth.dossier.visible and book.stage==Stage.TRACE, "lever waits for the five records")
    investigate.use(self,game)
    await investigate.prove("tube")
    check(not game.growth.dossier.registry.needs_board(), "leave the weight test for the station")
    await tap()
    await frames(45)
    await snap("release")
    await frames(85)
    check(book.stage == Stage.RELEASED, "release")
    var ambience: AudioStreamPlayer = game.world.through_pipe
    check(ambience.playing and ambience.bus == &"Effects" and ambience.volume_linear > 0., "train through the opened pipe")
    for i in 10:
        if "완료 도장" in game.hud._spoken or game.mode != Mode.TALK: break
        game.hud.finish_line()
        await tap()
    check("완료 도장" in game.hud._spoken and game.hud.exhibit_open() and game.hud.exhibit.shot == game.hud.exhibit.Shot.OPEN,
        "show the empty delivery stamp on the right line")
    await finish_lines()
    await go(alley_x("Gate") - 60)
    await tap()
    await frames(292)
    await snap("train")
    await finish_lines()
    check(book.stage == Stage.SOLVED and game.mode == Mode.END, "ending")
    await snap("resolved")
    await tap(KEY_R)
    await tap(KEY_R)
    check(book.stage == Stage.NORMAL and not FileAccess.file_exists(file), "replay")
    check(not game.world.through_pipe.playing, "the old pipe is quiet on replay")
    game.queue_free()
    # The audio mixer runs in wall time even when fixed-fps advances faster.
    var until := Time.get_ticks_msec() + 200
    while Time.get_ticks_msec() < until:
        OS.delay_msec(2)
        await process_frame
    print("PASS incorrect and correct proofs, reload, lever, gate, ending, replay")
    quit()
