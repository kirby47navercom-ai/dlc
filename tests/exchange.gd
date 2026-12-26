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
    var camera: Camera2D = city.hero.get_node("Follow")
    var before := Vector4(camera.zoom.x,camera.zoom.y,camera.offset.x,camera.offset.y)
    var progress:Dictionary = city.state.research.snapshot()
    var hero_at:Vector2 = city.hero.position
    city.state.owned[LEVELS[stage]] = true
    city.apply_growth()
    check(city.state.motion_stage() == stage, "fixture motion level "+str(stage))
    cinema.replay("boots", city._field)
    await frames(15)
    var pair = cinema.room.exchange
    var clicks := []
    pair.contact.connect(func(): clicks.append(pair.frame))
    var shots = pair.get_node("../Framing")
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
        var prior_zoom := camera.zoom.x
        var biggest_shift := 0.
        for i in 120:
            if pair.frame < previous: reversed = true
            biggest_shift = maxf(biggest_shift,absf(camera.zoom.x-prior_zoom))
            prior_zoom = camera.zoom.x
            previous = pair.frame
            seen[pair.frame] = true
            await physics_frame
        check(not reversed and pair.frame == step*20+19, "no reverse or loop "+str(step))
        check(seen.size() == EXPOSURES[stage], "drawings at level %d, beat %d: %d"%[stage,step,seen.size()])
        check(city.hero.global_position.distance_to(pair.get_node("Nora").global_position)<1.0,
                "actor holds the same floor mark")
        check(biggest_shift<.09,"no snap between adjacent shots")
        var aim = shots.shots[step]
        check(is_equal_approx(camera.zoom.x,lerpf(1.,aim.zoom,shots.restored[stage])),"restored camera travel")
        var picture := Rect2(camera.get_screen_center_position()-Vector2(800,450)/camera.zoom,
                Vector2(1600,900)/camera.zoom)
        check(Rect2(-1,-1,cinema.room.stage_width+2,902).encloses(picture),"no world edge in frame")
        if step == 2:
            var foot:Vector2 = pair.get_global_transform_with_canvas().origin
            check(city.hud.talk.get_global_rect().end.y < foot.y-210, "hand and hat clearance")
            check(not city.hero.art.visible and not cinema.room.resident.visible, "no duplicate idle")
            check(clicks.is_empty() if stage==0 else (clicks.size()==1 and clicks[0]>=50 and clicks[0]<=52),
                    "brass contact once, at the first overlapping drawing")
            await snap("exchange_"+str(stage))
            if stage == 4:
                var brass := (aim as Marker2D).get_global_transform_with_canvas().origin
                check(brass.distance_to(Vector2(800,aim.screen_y))<2.,"hand in focus")
                check(city.owl.get_global_transform_with_canvas().origin.y>400,"Otto under the raised dialogue")
                for setting in [1,0]:
                    city.hud.preferences.change("motion",setting,false)
                    await frames(3)
                    check(city.hud.talk.position.y == city.hud.motion.exchange_y, "motion setting leaves the handoff visible")
                    if setting:check(camera.zoom.is_equal_approx(Vector2.ONE),"stop the camera immediately")
    await next_line()
    check(not cinema.active and city.hero.art.visible and city.hero.can_move, "gameplay resumes")
    check(before.is_equal_approx(Vector4(camera.zoom.x,camera.zoom.y,camera.offset.x,camera.offset.y)),
            "return to the previous lens")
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
    var camera: Camera2D = city.hero.get_node("Follow")
    for line in 5:
        cinema.replay("boots",city._field)
        for i in line: await next_line()
        await tap(KEY_ESCAPE)
        check(not cinema.active and not cinema.room and city.hero.art.visible, "cancel line "+str(line+1))
        check(camera.zoom.is_equal_approx(Vector2.ONE) and camera.offset.is_zero_approx(),
                "cancel restores camera "+str(line+1))
    city._say(RECORD.finish)
    await frames(16)
    # Large subtitles extend the paper upwards. Its bottom edge must still
    # return to the authored baseline when the field exchange is over.
    var letter: Rect2 = city.hud.talk.get_rect()
    check(is_equal_approx(letter.end.y,874.0) and letter.size.y >= 178.0,
            "next dialogue uses its original baseline")
    for i in 5: await next_line()
    await unload()
    var bag := preload("res://reconstruction/view/Drawer.tscn").instantiate()
    root.add_child(bag)
    for calm in [0,1]:
        preferences.values.motion = calm
        bag.dismiss(true)
        bag.appear()
        await process_frame
        check((bag.position == bag.origin and bag.modulate.a == 1.0) == (calm == 1), "reduced motion opens the device sheet in place")
    bag.dismiss()
    check(not bag.visible, "reduced motion closes the device sheet at once")
    bag.free()
    preferences.queue_free()
    await process_frame
    Slot.clear(file+".preferences")
    await drain_audio()
    print("Field exchange · 5 levels, 5 exits, ",failures," failures")
    quit(int(failures>0))
