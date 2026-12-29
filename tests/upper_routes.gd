extends "res://tests/city_platforms.gd"
## 한 지점도 영웅 좌표를 쓰지 않는다. 출발점부터 키 입력으로 직접 올라간다.
var pilot := preload("res://tests/upper_input.gd").new()
var live := DisplayServer.get_name() != "headless"
var rendered := 0


func pause(n: int) -> void:
    for i in n:
        await physics_frame


func capture(id: String) -> void:
    if not live:
        return
    await RenderingServer.frame_post_draw
    var dest := OS.get_environment("DLC_ARTIFACTS")
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture-dir="):
            dest = arg.trim_prefix("--capture-dir=")
    if dest.is_empty():
        dest = "user://"
    check(root.get_texture().get_image().save_png(dest.path_join("route_" + id + ".png")) == OK,"capture")
    rendered += 1


func begin_route(level: int) -> void:
    game = Campaign.instantiate()
    game.save_path = file
    root.add_child(game)
    hero = game.hero
    pilot.bind(self,game)
    game.record.level = level
    for z in 7:
        for event in ["visited","npc","a","b","asked"]:
            game.record.mark("%d:%s" % [z,event])
    # The city decoder requires the four milestones of every prior case.
    for district in range(1,game.record.level):
        game.record.flags["%d:won"%district]=true
    game.state.earn(400,2000)


func run() -> void:
    begin_route(5)
    var data = game.state
    data.unlock_old(["MOV_BASE","GFX_01","GFX_02","GFX_03","ANI_01","ANI_02","UI_GUIDE"])
    data.research.prove("weight")
    await enter(1)
    var reading: Label = game.roofs.get_node("Records/time/Paper/Arrival")
    check(not reading.visible, "the rooftop cannot give away the watch reading")
    data.research.prove("watch")
    game.apply_growth()
    check(reading.visible and reading.text == "10:20", "the stop is readable after the watch proof")
    await pilot.walk_to(3730)
    await pilot.jump("ClockStep")
    await pilot.jump("Clock")
    await pilot.pick("time")
    data.research.prove("rails")
    game.apply_growth()
    await pilot.jump("Signal",true)
    await pilot.pick("pause")

    data.unlock_old(["MOV_AGILE","MOV_DASH","ANI_03","GFX_04"])
    await enter(2)
    await pilot.walk_to(3500)
    # 'Step'은 원래 주조소 거리의 발판이다.
    await pilot.leap_to(game.street.get_node("Paths/Step"))
    await pilot.jump("Sluice",true)
    await pilot.pick("mold")
    data.research.prove("cool")
    game.apply_growth()
    await pilot.walk_to(4100)
    await pause(48)
    await pilot.current("Chimney")
    await pilot.pick("ticket")
    await enter(1)
    await pilot.current("Freight")
    await pilot.pick("cart")

    data.unlock_old(["ANI_04","GFX_05"])
    data.research.prove("glass")
    await enter(3)
    await pilot.current("Lantern")
    await pilot.jump("Mirror",true,false,true)
    await pilot.pick("wall")
    await enter(3)
    await pilot.current("Lantern")
    await pilot.jump("Loft",true,false,true)
    await pilot.pick("cups")

    data.unlock_old(["MOV_WIRE","GFX_06","ANI_05"])
    await enter(4)
    await pilot.wire("Hanger")
    await pilot.jump("Manuscript",true,false,true)
    await pilot.pick("draft")
    data.research.prove("roller")
    game.apply_growth()
    await pilot.jump("Type",true,true)
    await pilot.pick("edit")
    await enter(0)
    var note=game.get_node("HUD/ClimbNote")
    await pilot.walk_to(868)
    check(game.roofs.toward("punch",hero)==game.street.get_node("Paths/Awning"),"ground to awning")
    await pilot.leap_to(game.street.get_node("Paths/Awning"))
    await pilot.walk_to(868)
    await pause(3)
    check(note.visible and note.step_key.visible and note.jet.visible and not note.swap.visible,"loft combo")
    key(KEY_S,true)
    await pause(26)
    await tap(KEY_SPACE)
    await pause(ceili(note.release_delay*Engine.physics_ticks_per_second)+4)
    check(not hero.is_on_floor() and note.release_key.visible and not note.charge.visible,"release down before aiming up")
    key(KEY_S,false)
    await pause(4)
    check(not note.release_key.visible and note.charge.visible,"release replaces only the charge row")
    for tick in 150:
        if hero.is_on_floor():break
        await physics_frame
    check(hero.is_on_floor() and note.visible,"rehearse the launch without leaving the awning")
    await pilot.jump("PunchLoft",true,true)
    check(not note.visible,"no extra prompt on the record")
    var site: Node = game.roofs.get_node("Records/punch")
    var proof: Resource = game.growth.dossier.registry.FILES.page("punch")
    check(site.description==proof.exhibit and site.get_node("Paper").texture==proof.art,"same punch sample in the loft and notebook")
    await pilot.pick("punch")

    data.unlock_old(["SYS_REVERT","GFX_07","ANI_06"])
    await enter(5)
    var guide = game.growth.dossier.registry
    var film: Resource = guide.FILES.page("boots")
    check(guide.field_route(proof) == guide.route_tip(proof) and not proof.approach in guide.field_route(proof),
            "give the map destination once and defer the local approach")
    check(film.approach in guide.field_route(film), "restore local directions on arrival")
    guide.focus(film)
    game.record.flags.erase("5:b")
    check(guide.target(film)==game.points.get_node("b") and "기억 회로" in game.goal(),
            "collect missing field evidence before using the terminal")
    game.record.mark("5:b")
    check(guide.target(film)==game.points.get_node("switch0") and "단말기 1" in game.goal(),
            "guide starts at the first terminal while the bridge is hidden")
    data.unlock_old(["ACH_DEEP"])
    check(guide.target(film)==game.roofs.get_node("Starts/CanalBank") and "T   " in game.goal(),
            "remote switching starts on solid ground")
    data.owned.erase("ACH_DEEP")
    await pilot.walk_to(3480)
    await tap(KEY_E)
    await pause(2)
    check(game.pixel,"start bridge")
    check(guide.target(film)==game.roofs.route("boots") and not "단말기" in game.goal(),
            "the launch point becomes the next step as the bridge opens")
    await tap(KEY_E)
    await pause(2)
    check(not game.pixel and guide.target(film)==game.points.get_node("switch0"),
            "guide follows the current bridge, not just a remembered switch flag")
    await tap(KEY_E)
    await pause(2)
    await pilot.leap_to(game.street.get_node("Paths/Lost2"),true)
    check(guide.target(film)==game.roofs.get_node("Decks/Sluice"),"next landing after the bridge")
    await pilot.jump("Sluice",true,true)
    await pilot.pick("boots")
    check(guide.tracking.is_empty(), "end tracking on collection")
    check(not note.visible,"do not teach a missing layer switch")
    data.research.prove("bridge")
    game.apply_growth()
    await pilot.jump("Slip",true,false,true)
    # 활공 지름길과 별개로 길 안내가 가리키는 바닥에서 출발한다.
    await enter(5)
    await pilot.walk_to(5300)
    var console=game.street.get_node("Paths/Control2")
    check(game.roofs.toward("diary",hero)==console,"canal first landing")
    await pilot.leap_to(console)
    check(note.visible and note.swap.visible and not note.step_key.visible,"jump then switch to dot")
    await pilot.jump("Slip")
    check(note.visible and "선화" in note.swap.caption and note.step_key.visible,"leave Slip before changing layer")
    await tap(KEY_T)
    await pause(12)
    check(not hero.is_on_floor() and note.visible and "공중" in note.swap.caption,"recover from grounded swap")
    await pause(37)
    check(hero.is_on_floor() and absf(hero.position.y-console.position.y)<2.0,"catch on control deck")
    await pilot.jump("Slip")
    await pilot.jump("Shaft",true)
    check("도트" in note.swap.caption and not note.jet.visible,"next layer reverses")
    await pilot.jump("Log",true)
    await pilot.pick("diary")

    # Keep the canal open while testing its first switch. File it before the tower.
    game.record.flags["5:won"]=true
    game.record.level=6
    data.unlock_old(["MOV_FLOW","ECO_ARCHIVE"])
    data.research.prove("wing")
    await enter(6)
    await pilot.walk_to(3580)
    await pause(4)
    check(note.visible and note.swap.visible and not note.step_key.visible,"tower first leap")
    await pilot.jump("Tint")
    check(note.visible and note.step_key.visible and not note.jet.visible,"tower apex step")
    await pilot.jump("Beam",true)
    await pilot.jump("Aurora",true)
    await pilot.jump("Dome",true)
    check(not note.visible,"hide at dome")
    await pilot.pick("sun")
    await enter(4)
    await pilot.walk_to(7060)
    await pilot.jump("Blank",true)
    await pilot.jump("Press",true)
    await pilot.jump("Attic",true)
    await pilot.jump("Ballot",true)
    await pilot.pick("consent")
    await enter(6)
    await pilot.wire("Winch")
    await pilot.jump("Finial",true,true,false,true)
    await pilot.pick("spare")
    if live:
        check(rendered == 12, "screenshot count %d" % rendered)
    check(pilot.visited==15,"all sites")
    var replay := preload("res://city/record.gd").new()
    replay.save_path=file
    check(replay.restore() and not replay.restored_from_backup,"latest rooftop save")
    check(replay.growth.research.records==data.research.records and replay.growth.research.records.size()==15,"all 15 records reload")
    replay.free()
    check(pilot.lowest_headroom>275,"upper jump clearance %.0f" % pilot.lowest_headroom)
    print("PASS 15 upper records, 7 streets, %d screenshots. Minimum height %.1f" % [rendered,pilot.lowest_headroom])
    await finish_route()


func finish_route() -> void:
    game.music.stop_all()
    game.queue_free()
    await drain_route_audio()
    quit()


func drain_route_audio() -> void:
    # The audio thread releases playback references in wall time even at fixed FPS.
    var until := Time.get_ticks_msec() + 250
    while Time.get_ticks_msec() < until:
        OS.delay_msec(2)
        await process_frame
