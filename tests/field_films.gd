extends "res://tests/upper_routes.gd"
## 실제 입력으로 큰길에서 단서를 챙기고 샛길의 관찰 지점까지 왕복한다.
## 직전 추론과 무대 진행만 준비한다. 필름 내부 완주는 reconstruction_play가 다룬다.
const Mouse := preload("res://tests/pointer_input.gd")
const Film := preload("res://reconstruction/log.gd")
var visited: Array[String] = []
var frames_in_focus := 0


func check_background() -> void:
    if not is_instance_valid(game) or not game.film_focus.subject:
        return
    var sky: Sprite2D = game.street.get_node("Vista")
    var bounds := sky.get_global_transform_with_canvas() * sky.get_rect()
    check(bounds.encloses(root.get_visible_rect().grow(-1.0)), "sky gap during " + game.film_focus.subject.film)
    frames_in_focus += 1


func frames(n: int) -> void:
    await pause(n)


func capture(id: String) -> void:
    if not live or not (id.begins_with("field_") or id.begins_with("focus_")
            or id.begins_with("inside_") or id in ["cold_pump", "vent_thermal", "canal_plain"]):
        return
    await RenderingServer.frame_post_draw
    var dest := "user://"
    for option in OS.get_cmdline_user_args():
        if option.begins_with("--capture-dir="):
            dest = option.trim_prefix("--capture-dir=")
    check(root.get_texture().get_image().save_png(dest.path_join("approach_" + id + ".png")) == OK, "photo " + id)
    rendered += 1


func find_site(id: String) -> Node2D:
    for site in game._film_sites:
        if site.film == id:
            return site
    return null


func prior(id: String) -> void:
    var proof: Resource = game.growth.dossier.FILES.page(id)
    for item in proof.prior:
        if not game.state.research.proved(item):
            check(game.state.research.prove(item), "prior " + item)
    game.apply_growth()


func unavailable(id: String) -> void:
    var site := find_site(id)
    check(site != null and not site.ready_to_read and not site.get_node("Trace").visible, "premature exposure " + id)
    check(not game.growth.dossier.develop_here(id) and not game.reconstruction.active, "bypassed proof gate " + id)


func study(id: String, click := false) -> void:
    var site := find_site(id)
    var dossier = game.growth.dossier
    var film = game.reconstruction
    var proof: Resource = dossier.FILES.page(id)
    var data = game.state.research
    check(site and site.ready_to_read and site.get_node("Trace").is_visible_in_tree(), "unlit " + id)
    if not proof.tools.is_empty():
        var part: String = proof.tools[0]
        var flag = game.state.owned[part]
        game.state.owned.erase(part)
        check(not dossier.develop_here(id), "missing tool " + part)
        game.state.owned[part] = flag
    if not proof.prior.is_empty():
        var first: String = proof.prior[0]
        data.facts.erase(first)
        check(not dossier.develop_here(id), "missing lead " + first)
        data.facts[first] = true
    if proof.rooftop >= 0:
        data.records.erase(id)
        check(not dossier.develop_here(id), "missing exhibit " + id)
        data.records[id] = true
    elif proof.source:
        var code := "%d:%s" % [dossier.FILES.district(id), proof.source]
        game.record.flags.erase(code)
        check(not dossier.develop_here(id), "missing local evidence " + code)
        game.record.flags[code] = true
    await pilot.walk_to(site.step.global_position.x)
    if id == "replace":
        await pause(12)
        check(not game.film_site(), "do not offer from the pavement")
        await capture("cold_pump")
        await tap(KEY_Q)
        await pause(8)
        check(game.film_site() == site and site.get_node("Detail").visible, "residual heat")
        await capture("vent_thermal")
        await tap(KEY_Q)
        key(KEY_S, true)
    if id == "wing":
        check(not game.pixel and not game.film_site(), "plain reflection")
        await capture("canal_plain")
        await tap(KEY_T)
    await pause(18)
    check(game.film_site() == site and game.hud.prompt.visible and site.action in game.hud._prompt_value, "local action " + id)
    check(game.mode == game.Mode.FIELD and not film.active, "no automatic screening " + id)
    await capture("field_" + id)
    var old_pose := hero.global_position
    var follow: Camera2D = hero.get_node("Follow")
    var old_camera := follow.limit_top
    var zoom := follow.zoom
    var offset := follow.offset
    var layer: bool = game.pixel
    var balance := Vector2i(game.state.stamps, game.state.xp)
    var current := game.street as Node
    if id == "pause":
        await tap(KEY_E)
        await pause(10)
        check(game.film_focus.subject == site and follow.zoom.x > zoom.x, "camera frames the projector")
        await tap(KEY_ESCAPE)
        await pause(3)
        check(not game.film_focus.subject and not film.active and hero.can_move, "abort before film")
        check(follow.zoom == zoom and follow.offset == offset, "cancel restored camera")
    if click:
        await Mouse.hit(game.hud.prompt.get_node("Input/First"))
    else:
        await tap(KEY_ENTER if id == "boots" else KEY_E)
    if id == "replace":
        key(KEY_S, false)
    if id == "paper":
        await tap(KEY_E)
        check(film.active, "skip the camera shot")
    if id in ["punch", "wing", "pause", "replace"]:
        await pause(19)
        check(game.film_focus.subject == site and hero.examining, "observe the fixture " + id)
        if id != "punch":
            await capture("focus_" + id)
    if id == "punch":
        check(site.paper.is_visible_in_tree(), "the window lights the actual sheet only while inspecting")
        await pause(13)
        await capture("focus_punch")
    await pause(41)
    check(film.active and film.episode == Film.PAGES.find(id), "wrong reconstruction " + id)
    check(dossier.page == proof and dossier.ch == dossier.FILES.district(id) and not dossier.visible, "page mismatch " + id)
    check(not current.visible and not game.hud.prompt.visible, "street leaking " + id)
    for n in 36:
        if game.mode != game.Mode.TALK:
            break
        await tap(KEY_E)
    game.state.runs.chain_time = 2.0
    await pause(16)
    check(game.state.runs.chain_time == 2.0, "chain stopped in film " + id)
    check(film.part == film.Part.INVEST, "film choice " + id)
    if id in ["punch", "wing"]:
        await capture("inside_" + id)
    await tap(KEY_ESCAPE)
    await pause(9)
    check(game.state.runs.chain_time < 2.0, "chain restarted after film " + id)
    game.state.runs.chain_time = 0.0
    check(not film.active and game.street == current and current.visible and hero.can_move, "exit " + id)
    check(hero.global_position.distance_to(old_pose) < 3.5 and hero.get_node("Follow").limit_top == old_camera, "return position " + id)
    check(not site.paper or not site.paper.visible, "the evidence returns to the notebook " + id)
    check(follow.zoom == zoom and follow.offset == offset and not hero.examining, "return lens " + id)
    check(layer == game.pixel and game.mode == game.Mode.FIELD, "field layer " + id)
    check(balance == Vector2i(game.state.stamps, game.state.xp) and not data.proved(id), "free economy or proof " + id)
    check(dossier.film_ready(id), "cancel may not close " + id)
    visited.append(id)
    print("Investigated ", id, " from ", old_pose, " and returned")


## 필름 속에서 검증한 다음에만 수첩의 근거 실험으로 넘어간다.
func finish_on_site(id: String) -> void:
    var reader = preload("res://tests/evidence_input.gd").new()
    reader.use(self, game)
    var data = game.state.research
    var docket = game.growth.dossier
    var landing := hero.position
    await tap(KEY_E)
    await pause(64 if id == "punch" else 41)
    check(game.reconstruction.active, "resume at the fixture " + id)
    await preload("res://tests/reconstruction_walk.gd").new().run(reader)
    await reader.read_lines()
    check(docket.visible and docket.view == docket.View.LAB and docket.page.id == id, "matching lab " + id)
    check(not data.proved(id) and not docket.film_ready(id), "film alone does not finish proof " + id)
    await reader.prove(id)
    await pause(7)
    check(hero.position.distance_to(landing) < 3.5 and game.film_site() == null, "no repeat at the landing " + id)
    unavailable(id)
    var copy := preload("res://casework/progress.gd").new()
    check(copy.restore(data.snapshot()) and copy.proved(id) and not copy.negatives.pending(id), "shared field and book record " + id)


## A changed option must not wait for the next conversation or district.
func motion_option() -> void:
    var original = game.hud.preferences
    var options := preload("res://interface/front/preferences.gd").new()
    options.values = options.DEFAULTS.duplicate()
    game.hud.preferences = options
    for kind in [1, 0]:
        options.values.motion = kind
        game._motion_preference()
        var traces := 0
        for spot in game.points.get_children():
            var residue: Node = spot.get_node_or_null("Residue")
            if residue:
                traces += 1
                check(residue.get_node("Motion").visible == (kind == 0), "street trace follows reduced motion")
        check(traces > 0, "a trace to compare")
    game.hud.preferences = original
    options.free()


func run() -> void:
    begin_route(5)
    if live:
        RenderingServer.frame_post_draw.connect(check_background)
    var state = game.state
    state.unlock_old(["MOV_BASE","GFX_01","GFX_02","GFX_03","ANI_01","ANI_02","UI_GUIDE"])
    state.research.prove("weight")
    await enter(1)
    prior("pause")
    unavailable("pause")
    var cinema=game.reconstruction
    cinema.prepare_clipping("pause")
    check(not cinema.is_processing() and cinema.loader._room=="","a missing record never opens a room")
    await pilot.walk_to(3730)
    await pilot.jump("ClockStep")
    await pilot.jump("Clock")
    await pilot.jump("Signal", true)
    await pilot.pick("pause")
    check(not game.film_site(), "the reel is not a projector")
    var pending:String=cinema.Kit.file(0).street
    check(cinema.is_processing() and cinema.loader._room==pending and not cinema.active,"prime the next room during the witness line")
    cinema._process(cinema.clipping_grace+.1)
    check(not cinema.is_processing() and cinema.loader._room=="" and cinema.loader._textures.is_empty(),"walking away releases the selection")
    cinema.prepare_clipping("pause")
    cinema.prepare_page("pause")
    check(not cinema.is_processing() and cinema.loader._room==pending,"the notebook owns the preview until closed")
    cinema.prepare_page("")
    await pilot.jump("RecordingBooth", true)
    await study("pause")
    await finish_on_site("pause")
    await pilot.jump("Signal", true)

    state.unlock_old(["MOV_AGILE","MOV_DASH","ANI_03","GFX_04","ECO_TOWN","SYS_THERM"])
    state.research.prove("cool")
    await enter(2)
    await pilot.walk_to(5214)
    unavailable("replace")
    prior("replace")
    await study("replace")

    state.unlock_old(["ANI_04","GFX_05","ECO_CALL"])
    await enter(3)
    motion_option()
    prior("cups")
    unavailable("cups")
    await pilot.current("Lantern")
    unavailable("flower")
    await pilot.jump("Loft", true, false, true)
    await pilot.pick("cups")
    unavailable("cups")
    var file: Resource = game.growth.dossier.FILES.page("cups")
    var registry = game.growth.dossier.registry
    var lab: Dictionary = state.research.work
    lab["cups"] = {"step":1}
    check(registry.can_open(file), "prior notebook investigation stays open")
    lab.erase("cups")
    var shots: Dictionary = state.research.negatives.entries
    shots["cups"] = {}
    check(registry.can_open(file), "prior room film stays open")
    shots.erase("cups")
    check(not registry.can_open(file), "a new reader must first visit the room")
    for i in 3:
        game.mark("prism%d"%i)
    game.mark("room")
    game._visuals()
    await study("cups", true)
    await enter(3)
    prior("flower")
    await pilot.current("Lantern")
    await study("flower")

    state.unlock_old(["MOV_WIRE","GFX_06","ANI_05"])
    await enter(4)
    prior("draft")
    prior("punch")
    unavailable("punch")
    await enter(0)
    await pilot.walk_to(868)
    await pilot.leap_to(game.street.get_node("Paths/Awning"))
    await pilot.walk_to(868)
    await pilot.jump("PunchLoft", true, true)
    await pilot.pick("punch")
    check(not find_site("punch") and not game.growth.dossier.film_ready("punch"), "carry the test sheet back to Leo")
    await enter(4)
    unavailable("paper")
    await pilot.wire("Hanger")
    await pilot.jump("Manuscript", true, false, true)
    await study("punch")
    await finish_on_site("punch")
    prior("paper")
    game.apply_growth()
    await pilot.jump("Errata", true, false, true)
    await study("paper")
    # 맞바람을 타고 낮은 초고 지붕으로 되돌아올 때는 활공을 접는다.
    await pilot.walk_to(game.roofs.get_node("Decks/Errata").global_position.x - 140)
    await pilot.jump("Manuscript")

    state.unlock_old(["SYS_REVERT","GFX_07","ANI_06"])
    await enter(5)
    prior("boots")
    unavailable("boots")
    await pilot.walk_to(3480)
    await tap(KEY_E)
    await pause(2)
    await pilot.leap_to(game.street.get_node("Paths/Lost2"), true)
    await pilot.jump("Sluice", true, true)
    await pilot.pick("boots")
    await pilot.jump("WaterWatch", true)
    await study("boots")
    await pilot.jump("Sluice", true)
    state.research.prove("bridge")
    await enter(5)
    unavailable("wing")
    prior("wing")
    await study("wing", true)
    game.record.flags["5:won"] = true
    game.record.level = 6
    state.unlock_old(["MOV_FLOW","ECO_ARCHIVE"])
    state.research.prove("wing")
    await enter(6)
    prior("consent")
    unavailable("consent")
    await enter(4)
    await pilot.walk_to(7060)
    await pilot.jump("Blank", true)
    await pilot.jump("Press", true)
    await pilot.jump("Attic", true)
    await pilot.jump("Ballot", true)
    await pilot.pick("consent")
    check(not find_site("consent"), "a petition is not the place that stamped it")
    await enter(6)
    await pilot.walk_to(3580)
    await pilot.jump("Tint")
    await pilot.jump("Beam", true)
    await pilot.jump("Aurora", true)
    await pilot.jump("Dome", true)
    await pilot.jump("Backdrop", true)
    await study("consent")
    await pilot.jump("Dome", true)
    for episode in Film.PAGES:
        check(visited.count(episode) == 1, "one site per film " + episode)
    if live:
        RenderingServer.frame_post_draw.disconnect(check_background)
        check(frames_in_focus >= 200, "did not sample the camera move")
        check(rendered == 18, "field film captures " + str(rendered))
    print("PASS 9 street films, field evidence, tool and layer gates, same landing and no reward on cancel")
    await finish_route()
