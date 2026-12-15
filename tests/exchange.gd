extends "res://tests/automation.gd"
## 수첩의 같은 재생을 동작 복원 단계마다 끝까지 보거나 중간에 끊는다.
const RECORD = preload("res://reconstruction/files/boots.tres")
const LEVELS = ["MOV_BASE", "ANI_01", "ANI_02", "ANI_03", "ANI_05"]
const EXPOSURES = [1, 5, 6, 11, 20]


func next_line() -> void:
    city.hud.finish_line()
    await tap()


func cycle(stage:int) -> void:
    var cinema = city.reconstruction
    var progress:Dictionary = city.state.research.snapshot()
    var hero_at:Vector2 = city.hero.position
    city.state.owned[LEVELS[stage]] = true
    city.apply_growth()
    check(city.state.motion_stage() == stage, "fixture motion level "+str(stage))
    cinema.replay("boots", city._field)
    await frames(15)
    var pair = cinema.room.exchange
    check(pair.texture.resource_path == RECORD.film and pair.visible, "only the selected field sheet")
    check(not cinema.still.visible and not cinema.still.is_processing(), "no paper in the field")
    check(pair.beat == 0 and pair.frame < 20, "no early handoff")
    await next_line()
    check(pair.beat == 0 and pair.frame < 20, "Toby keeps his hand inside his coat")
    for step in range(1,4):
        await next_line()
        check(pair.beat == step, "line cue "+str(step))
        var seen := {}
        var previous := -1
        var reversed := false
        for i in 120:
            if pair.frame < previous: reversed = true
            previous = pair.frame
            seen[pair.frame] = true
            await physics_frame
        check(not reversed and pair.frame == step*20+19, "no reverse or loop "+str(step))
        check(seen.size() == EXPOSURES[stage], "drawings at level %d, beat %d: %d"%[stage,step,seen.size()])
        check(city.hero.global_position.distance_to(pair.get_node("Nora").global_position)<1.0,
                "actor holds the same floor mark")
        if step == 2:
            var foot:Vector2 = pair.get_global_transform_with_canvas().origin
            check(city.hud.talk.get_global_rect().end.y < foot.y-210, "hand and hat clearance")
            check(not city.hero.art.visible and not cinema.room.resident.visible, "no duplicate idle")
            if stage == 4:
                for setting in [1,0]:
                    city.hud.preferences.change("motion",setting,false)
                    check(city.hud.talk.position.y == city.hud.motion.exchange_y, "motion setting leaves the handoff visible")
            await snap("exchange_"+str(stage))
    await next_line()
    check(not cinema.active and city.hero.art.visible and city.hero.can_move, "gameplay resumes")
    check(city.hero.position.distance_to(hero_at)<2.0 and progress == city.state.research.snapshot(),
            "archive stays read-only")


func play() -> void:
    file = "user://exchange_%d_%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
    var preferences := preload("res://interface/front/preferences.gd").new()
    preferences.use_window = false
    preferences.storage = file+".preferences"
    root.add_child(preferences)
    await station()
    city.state.research.inherit_until(7)
    city.state.owned["UI_GUIDE"] = true
    city.state.prior_film = false
    for id in LEVELS: city.state.owned.erase(id)
    for stage in LEVELS.size():
        await cycle(stage)
    var cinema = city.reconstruction
    for line in 5:
        cinema.replay("boots",city._field)
        for i in line: await next_line()
        await tap(KEY_ESCAPE)
        check(not cinema.active and not cinema.room and city.hero.art.visible, "cancel line "+str(line+1))
    city._say(RECORD.finish)
    await frames(16)
    check(city.hud.talk.position.y >= 690.0, "next dialogue uses its original baseline")
    for i in 5: await next_line()
    await unload()
    preferences.queue_free()
    await process_frame
    Slot.clear(file+".preferences")
    await drain_audio()
    print("Field exchange · 5 levels, 5 exits, ",failures," failures")
    quit(int(failures>0))
