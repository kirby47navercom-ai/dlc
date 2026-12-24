extends "res://tests/automation.gd"
## 같은 창에서 일곱 거리와 네거티브를 연속 재생한다. 다음 장소에 이전 필름이 남지 않아야 한다.
var optics
var glass: ShaderMaterial
var cinema
var options
var shots := 0


func photo(id:String) -> void:
    if evidence_dir.is_empty(): return
    await snap("optics_"+id)
    shots += 1


func doorstep() -> void:
    # 혼자 열린 완성 필름과 달리 실제 조작 중에는 수로가 비 오던 거리로 바뀐다.
    await station()
    city.state.earn(180,1380)
    for item in city.state.upgrades:
        if item.id!="SYS_OWL":city.state.unlock_old([item.id])
    city.apply_growth()
    city.growth.refresh()
    var journal=city.state.research.negatives
    check(journal.choose(7,0) and journal.step(7,0) and journal.step(7,1),"both observations available")
    var lens=city.get_node("PixelLayer/Optics")
    var trail=city.hero.get_node("Trail")
    var prior:bool=trail.visible
    city.reconstruction.begin("wing",city._field)
    await frames(44)
    check(lens.plate.get_shader_parameter("wet")==0. and not trail.visible,"dry canal without street particles")
    var ruin:Node2D=city.reconstruction.room.get_node("Instruments/First")
    var delivered:Sprite2D=city.reconstruction.room.memory.get_node("Delivered")
    check(is_equal_approx(ruin.modulate.a,1.) and is_zero_approx(delivered.get_parent().modulate.a),
            "before the memory, show the envelope at the submerged threshold")
    await photo("j_before")
    key(KEY_A,true)
    for i in 222:
        if actor.position.x<1227:break
        await physics_frame
    key(KEY_A,false)
    await frames(18)
    await tap()
    await frames(30)
    var wet:float=lens.plate.get_shader_parameter("wet")
    check(wet>.2 and wet<.8,"rain and backdrop crossfade together")
    var emulsion:ShaderMaterial=city.reconstruction.room.memory.material
    check(emulsion.get_shader_parameter("opening") and lens.plate.get_shader_parameter("opening")
            and lens.plate.get_shader_parameter("projector")==emulsion.get_shader_parameter("projector"),
            "the aperture starts at the projector and drives the same boundary on the street and the glass")
    check(is_equal_approx(ruin.modulate.a+delivered.get_parent().modulate.a,1.),
            "current threshold fades as the old entrance returns")
    await photo("k_mix")
    await frames(59)
    check(lens.plate.get_shader_parameter("wet")>.99 and city.reconstruction.step==1,"rain after the first lever")
    check(is_equal_approx(lens.plate.get_shader_parameter("ground"),815./900.),"puddles at boot level")
    check(is_zero_approx(ruin.modulate.a) and delivered.is_visible_in_tree()
            and is_equal_approx(delivered.get_parent().modulate.a,1.),
            "only the original doorstep remains")
    await photo("l_door")
    await tap(KEY_ESCAPE)
    await frames(8)
    check(trail.visible==prior and lens.plate.get_shader_parameter("wet")==0.,"release all borrowed effects")
    await unload()
    Slot.clear(file+".city")


func streets() -> void:
    var expected := ["Post","Station","Foundry","Garden","Press","Canal","Tower"]
    for zone in expected.size():
        city.record.mark("%d:visited"%zone)
        city.travel(zone)
        await frames(52)
        check(city.mode==city.Mode.FIELD and city.zone==zone,"arrived in "+expected[zone])
        check(optics.visible and optics._lamp.name==expected[zone],"lamp "+expected[zone])
        check((glass.get_shader_parameter("heat")>0.)==(zone==2),"heat "+expected[zone])
        check((glass.get_shader_parameter("glass")>0.)==(zone==3),"refraction "+expected[zone])
        check((glass.get_shader_parameter("water")>0.)==(zone==5),"water "+expected[zone])
        check(glass.get_shader_parameter("wet")==0. and glass.get_shader_parameter("print_weight")==0.,
                "no rain or tape left here")
        await photo(str(zone)+"_"+expected[zone])
        if zone==0:
            check(glass.get_shader_parameter("daylight")==1.,"clouds can now move")
            var daylight:float=glass.get_shader_parameter("light")
            city.state.settings.dusk=true
            city.growth.refresh()
            await frames(24)
            check(glass.get_shader_parameter("light")<daylight,"dusk dims the real light")
            await photo("7_dusk")
            city.state.settings.dusk=false
            city.growth.refresh()
        if zone==2:
            city._shine_in()
            city._dawn()
            await frames(3)
            options.change("motion",1,false)
            options.change("soft_light",1,false)
            check(not city.entry_lit() and city._daybreak == null and city.get_node("Effects/Light").color == city._light,
                    "changing preferences interrupts an existing flash")
            await frames(5)
            check(glass.get_shader_parameter("heat")==0. and glass.get_shader_parameter("clock")==0.,
                    "lock the moving air")
            check(glass.get_shader_parameter("sensitivity")<.5,"gentle light")
            await photo("8_quiet")
            options.change("motion",0,false)
            options.change("soft_light",0,false)


func coverage() -> void:
    var cover = city.get_node("PixelLayer")
    var layer: int = city.visibility_layer
    city.visibility_layer = 5
    await tap(KEY_M)
    var route: Control = city.get_node("Book/Route")
    await frames(42)
    cover._before_draw()
    check(route.is_visible_in_tree() and city.visibility_layer == 0 and optics.visibility_layer == 0,
            "a settled opaque map skips both the street and its lens")
    check(city.hero.is_visible_in_tree() and optics.is_processing(), "skip drawing without suspending the scene")
    route.scale.x = 0.98
    cover._before_draw()
    check(city.visibility_layer == 5 and optics.visibility_layer != 0, "unfolding edges restore the previous mask")
    route.scale.x = 1.0
    route.modulate.a = 0.9
    cover._before_draw()
    check(city.visibility_layer == 5, "translucent paper keeps the street")
    route.modulate.a = 1.0
    await tap(KEY_ESCAPE)
    cover._before_draw()
    check(city.visibility_layer == 5 and city.mode == city.Mode.FIELD, "leave the route without a blank frame")
    city.visibility_layer = layer


func reading_motion() -> void:
    await tap(KEY_TAB)
    await frames(20)
    var cover = city.get_node("PixelLayer")
    cover._before_draw()
    check(city.visibility_layer != 0, "the open notebook still shows the street around its edges")
    var book_view: Node = city.get_node("Book")
    await tap(KEY_LEFT)
    var chosen: int = book_view._at
    options.change("motion",1,false)
    check(not book_view.get_node("Turn").visible and book_view.get_node("Notes").scale==Vector2.ONE,
            "stop a turn on the chosen page")
    await tap(KEY_RIGHT)
    check(book_view._at != chosen and not book_view.get_node("Turn").visible,"read the next page without a curl")
    await tap(KEY_F1)
    var insert: Control = book_view.get_node("Notes/Insert")
    check(insert.visible and insert.scale==Vector2.ONE and insert.modulate.a==1.,"insert opens at its rest pose")
    await tap(KEY_ESCAPE)
    await tap(KEY_ESCAPE)
    await tap(KEY_C)
    var desk = city.growth.shop
    var motion = desk.get_node("Motion")
    check(desk.visible and not motion.is_processing() and desk.get_node("Desk").modulate.a==1.,
            "workshop opens without a slide")
    cover._before_draw()
    check(city.visibility_layer == 0, "opaque desk with reduced motion")
    desk.get_node("Shade").modulate.a = 0.5
    cover._before_draw()
    check(city.visibility_layer != 0, "the field reappears as soon as the desk fades")
    desk.get_node("Shade").modulate.a = 1.0
    options.change("motion",0,false)
    check(motion.is_processing(),"restored blueprint gear resumes")
    await tap(KEY_B)
    options.change("motion",1,false)
    check(not motion.is_processing() and desk.get_node("Desk/Badges").scale==Vector2.ONE,
            "stopping an album entrance leaves the controls in place")
    await tap(KEY_ESCAPE)
    await tap(KEY_N)
    var dossier = city.growth.dossier
    var chapter: int = dossier.ch
    check(dossier.visible and dossier.spread.scale==Vector2.ONE and dossier.spread.modulate.a==1.,
            "the casebook opens on settled paper")
    await tap(KEY_LEFT)
    check(dossier.ch!=chapter and not dossier.turn.visible,"change case without a curl")
    await tap(KEY_N)
    var tower = preload("res://growth/press/Press.tscn").instantiate()
    root.add_child(tower)
    tower.open_relay(false,true)
    check(tower.book.position==tower._home and tower.book.modulate.a==1.,"quiet tower entrance")
    tower.key(KEY_E)
    var rail = tower.track
    var window := Vector3(rail.flight,rail.window,rail.wait)
    check(rail.flying and not tower.get_node("Turn").visible,"no flip over the timing challenge")
    options.change("motion",0,false)
    check(window==Vector3(rail.flight,rail.window,rail.wait),"accessibility setting preserves the timing window")
    tower.key(KEY_ESCAPE)
    tower.queue_free()
    check(city.mode==city.Mode.FIELD,"back on the street")


func receipt_motion() -> void:
    var receipt = city.growth.get_node("Overlay/Receipt")
    options.change("motion",1,false)
    city.hud.dismiss_hint()
    receipt.open(city,true,3.0,"우표 +1")
    # Keep the detective out of the way, so only the timer can close the card.
    receipt.set_process(false)
    check(receipt.visible and receipt.modulate.a==1.,"the receipt opens still")
    await frames(ceili((receipt.hold_seconds+receipt.fold_seconds)*60.)+20)
    check(not receipt.visible,"a still receipt closes by itself")
    options.change("motion",0,false)


func challenge_motion() -> void:
    var machines = preload("res://city/machines/Machines.tscn").instantiate()
    root.add_child(machines)
    machines.open_device("reverse")
    await frames(7)
    var sweep: float = machines._sweep
    options.change("motion",1,false)
    check(not machines._motion_enabled and machines.console.modulate.a==1.
            and sweep==machines._sweep,"reducing decoration keeps the reversing needle in place")
    await frames(5)
    check(machines._sweep>sweep,"timing continues with reduced motion")
    machines._command(KEY_ESCAPE)
    machines.open_device("board")
    machines._command(KEY_D)
    check(not machines.is_processing() and machines.get_node("Console/Board/Arrival/Value").scale.y==1.,
            "a new time can be selected without the clock flip")
    machines._command(KEY_ESCAPE)
    machines.queue_free()

    var challenges = preload("res://growth/challenges/Challenges.tscn").instantiate()
    root.add_child(challenges)
    var report = challenges.get_node("Report")
    challenges.start_report(city.state.CATALOG.reports[0].split("|"),false)
    check(not report.motion_enabled and report.get_node("Letter").modulate.a==1.,"quiet report opening")
    options.change("motion",0,false)
    report.handle_key(KEY_E,true)
    report.tick(report.hold_time + 0.05)
    for i in 4:
        if report._cursor==report._answer: break
        report.handle_key(KEY_D,true)
    report.handle_key(KEY_E,false)
    options.change("motion",1,false)
    var pinned: Control = report.get_node("Matched")
    check(pinned.visible and pinned.position.is_equal_approx(report._memo)
            and report.get_node("Explanation").modulate.a==1.,"a solved proof stays pinned when motion stops")
    report.handle_key(KEY_E,true)
    challenges.start_overclock(1)
    var clock = challenges.get_node("Overclock")
    clock.handle_key(KEY_KP_ENTER,true)
    await frames(4)
    check(not clock.motion_enabled and clock._running and clock._time<clock.duration,
            "the timed challenge still runs with a stationary watch")
    clock.handle_key(KEY_ESCAPE,true)
    challenges.queue_free()
    options.change("motion",0,false)
    await frames(2)


func echo() -> void:
    city.travel(1)
    await frames(42)
    await tap(KEY_R)
    # 첫 관측은 단서를 얻어 노라가 먼저 설명한다. 대사가 끝나야 재생 키를 받는다.
    for i in 4:
        if city.mode==city.Mode.FIELD: break
        city.hud.finish_line()
        await tap()
    check(city.mode==city.Mode.FIELD and city.has("echo"),"finish the first trace before scrubbing")
    await frames(59)
    check(city.echo_left>0. and glass.get_shader_parameter("print_weight")>.5,"R threads the reel")
    await photo("9_wind")
    await tap(KEY_R)
    var time:float=glass.get_shader_parameter("reel_time")
    var echo_node: Sprite2D=city.get_node("Echo")
    var focus:Vector2=echo_node.get_global_transform_with_canvas()*echo_node.get_rect().get_center()
    check(echo_node.z_index>actor.z_index and focus.distance_to(glass.get_shader_parameter("focus")*Vector2(1600,900))<1.,
            "an overlapping courier remains readable and in focus")
    await frames(19)
    check(city.film_paused and time==glass.get_shader_parameter("reel_time") and not optics.get_node("Reel").playing,
            "the emulsion and projector stop with R")
    await tap(KEY_A)
    check(glass.get_shader_parameter("reel_time")<time,"reverse the emulsion with the frame")
    await tap(KEY_D)
    check(is_equal_approx(glass.get_shader_parameter("reel_time"),time),"return to the same speckle pattern")
    await photo("a_scrub")
    await tap(KEY_Q)
    check(not optics.visible and not city.get_node("Effects/Rays").visible and city.thermal and city.echo_left==0.,
            "no glare on the thermal trace")
    await photo("b_heat")
    cinema.replay("pause",city._field)
    await frames(6)
    check(optics.visible and not city.get_node("Effects/Light").visible,"do not project the thermal filter on film")
    await tap(KEY_ESCAPE)
    check(city.thermal and city.get_node("Effects/Light").visible and not optics.visible,"restore the thermal trace")
    await tap(KEY_Q)
    check(optics.visible and glass.get_shader_parameter("print_weight")==0.,"normal sky after Q")


func archive() -> void:
    cinema.replay("wing",city._field)
    await frames(55)
    var room = cinema.room
    var rain: AudioStreamPlayer = room.memory.get_node("Rain")
    check(rain.stream.loop and rain.playing and rain.volume_linear>.04 and rain.bus==&"Effects","rain in the memory")
    check(glass.get_shader_parameter("wet")>.9 and glass.get_shader_parameter("perforation")==1.,
            "rain in the memory, not the city")
    check(glass.get_shader_parameter("softness")>.35 and cinema.still.visible,"focus rests on paper")
    await photo("c_rain")
    var age:float=glass.get_shader_parameter("reel_time")
    paused=true
    for i in 5: await process_frame
    check(glass.get_shader_parameter("reel_time")==age and is_equal_approx(
            glass.get_shader_parameter("clock"),optics._time),"paused rain and film")
    paused=false
    options.change("motion",1,false)
    await frames(5)
    check(glass.get_shader_parameter("reel_time")==0. and glass.get_shader_parameter("softness")==0.,
            "no shake or rack focus in reduced motion")
    await photo("d_still")
    options.change("motion",0,false)
    await tap(KEY_ESCAPE)
    await frames(7)
    check(not is_instance_valid(rain) and glass.get_shader_parameter("wet")==0. and
            glass.get_shader_parameter("print_weight")==0.,"discard the whole reel on cancel")
    cinema.replay("boots",city._field)
    var pair = cinema.room.exchange
    var brass: AudioStreamPlayer = pair.get_node("Brass")
    var strikes := []
    pair.contact.connect(func(): strikes.append(brass.playing))
    check(brass.stream is AudioStreamWAV and brass.bus==&"Effects" and not brass.playing,
            "ready for contact without playing early")
    await frames(58)
    await photo("e_two")
    for i in 3:
        city.hud.finish_line()
        await tap()
        if i==1:
            await frames(88)
            await photo("f_coat")
    var timer:=0
    while optics._glint<.68 and timer<100:
        timer+=1
        await physics_frame
    check(optics._glint>.6 and glass.get_shader_parameter("contact")>.45 and
            glass.get_shader_parameter("pull")>.8,"brass and background rack on the same beat")
    await photo("g_punch")
    options.change("soft_light",1,false)
    await frames(3)
    check(glass.get_shader_parameter("contact")==0.,"suppress the brass flash")
    options.change("soft_light",0,false)
    city.hud.finish_line()
    await tap()
    await frames(101)
    check(strikes==[true],"one prepared cue on the contact frame")
    await photo("h_reply")
    await tap(KEY_ESCAPE)
    await frames(8)
    check(not cinema.active and not is_instance_valid(brass) and glass.get_shader_parameter("pull")==0. and
            glass.get_shader_parameter("contact")==0.,"release the optical marks")
    await photo("i_out")


func play() -> void:
    file="user://optics_%d_%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
    options=preload("res://interface/front/preferences.gd").new()
    options.use_window=false
    options.storage=file+".preferences"
    root.add_child(options)
    await doorstep()
    await station()
    optics=city.get_node("PixelLayer/Optics")
    glass=optics.plate
    cinema=city.reconstruction
    city.record.level=6
    city.state.research.inherit_until(7)
    for district in range(1,6):
        for event in city.record.REWARDS:city.record.mark("%d:%s"%[district,event])
    city.state.migrate_city(6,city.record.flags,0,0,1400)
    for item in city.state.upgrades:
        if item.id!="SYS_OWL":city.state.unlock_old([item.id])
    city.apply_growth()
    city.growth.refresh()
    await streets()
    await coverage()
    await reading_motion()
    await receipt_motion()
    await challenge_motion()
    await echo()
    await archive()
    await unload()
    options.queue_free()
    await process_frame
    Slot.clear(file+".preferences")
    await drain_audio()
    print("Optics · 7 districts, tape, rain, handoff, ",shots," captures, ",failures," failures")
    quit(int(failures>0))
