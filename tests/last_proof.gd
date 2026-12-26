extends "res://tests/automation.gd"
## 세 컷마다 화면, 입력, 읽지 않은 정답과 구매 전후 저장 호환을 검사한다.
const Model = preload("res://city/story/negative/exposure.gd")
var shot: Node
var pictures := 0
var playback := false
var before: Vector2i


func photo(id: String, delay := 31) -> void:
    if evidence_dir.is_empty() and not playback:
        return
    await frames(delay + (45 if playback else 0))
    if not evidence_dir.is_empty():
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        check(image.save_png(evidence_dir.path_join("develop_"+id+".png")) == OK,id)
        pictures += 1
    if shot and shot.visible:
        for part in ["Question","Location","Console/Target","Console/Print"]:
            var node: Label = shot.get_node(part)
            if node.visible:
                var width := node.get_theme_font("font").get_string_size(node.text,HORIZONTAL_ALIGNMENT_LEFT,
                        -1,node.get_theme_font_size("font")).x
                var width_limit := node.size.x
                if part=="Console/Print":
                    var target := shot.get_node("Console/Short" if shot._type.visible else "Console/Long") as Control
                    width_limit = target.size.x
                check(width <= width_limit+1 and node.get_line_count() == 1,id+" "+part+" "+str(width))
        check(shot.get_node("Console/Keys").size.x <= 1250.0,id+" keycap width")


func reload_film() -> void:
    await unload()
    city = City.instantiate()
    city.save_path = file+".city"
    root.add_child(city)
    actor = city.hero
    shot = city.get_node_or_null("LastProof")
    await frames(7)
    check(city.state.has("SYS_OWL") and city.record.level==7,"Reload final purchase")
    check(before==Vector2i(city.state.stamps,city.state.xp),"No money slip")


func click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
    for down in [true,false]:
        var ev := InputEventMouseButton.new()
        ev.position = at
        ev.button_index = button
        ev.pressed = down
        if "--window-click" in OS.get_cmdline_user_args():
            ev.position = root.get_final_transform() * at
            ev.global_position = ev.position
            Input.parse_input_event(ev)
        else:
            root.push_input(ev, true)
        await frames(3)


func install_spring() -> void:
    await station()
    var record = city.record
    record.level = 6
    city.state.research.inherit_until(7)
    for district in range(1,6):
        for event in record.REWARDS:
            record.mark("%d:%s" % [district,event])
    city.state.migrate_city(6,record.flags,0,0,1380)
    city.state.earn(450,0)
    for i in 3:
        check(not city.state.claim_case(i).is_empty(), "Recovered letter %d" % i)
    for event in record.REWARDS:
        record.mark("6:%s" % event)
    record.mark("square")
    for item in city.state.upgrades:
        if item.id != "SYS_OWL" and not city.state.has(item.id):
            check(city.state.purchase(item.id), "Precondition " + item.id)
    check(city.state.count_branch("") == 32 and city.state.resonance() == 2, "32 upgrades")
    await city.travel(0)
    for i in 15:
        if city.mode==city.Mode.FIELD:break
        await tap()
    actor.position = city.points.get_node("Desk").position
    actor.get_node("Follow").reset_smoothing()
    await frames(10)
    await tap()
    var wallet := Vector2i(city.state.stamps, city.state.xp)
    await tap()
    check(not city.record.has(Model.INSTALLED) and wallet==Vector2i(city.state.stamps,city.state.xp),"last slot ignores a repeated open key")
    await ResearchInput.read_offer(city.growth.shop)
    await tap()
    before = Vector2i(city.state.stamps,city.state.xp)


func prepared(index: int) -> void:
    var spool = shot.get_node("Prepare")
    var picture: String = shot.reels[index].picture
    var current: int = shot.book.sheet
    var shown: int = shot.get_node("Screen").get_child_count()
    var deadline := Time.get_ticks_msec() + 8000
    while not spool.prepared(picture) and Time.get_ticks_msec() < deadline:
        await process_frame
    check(spool.prepared(picture) and spool._textures.size() == 3, "only the next three strips " + picture)
    check(not spool.is_processing() and shot.book.sheet == current and
        shot.get_node("Screen").get_child_count() == shown, "reading does not turn the page")


func start() -> void:
    await install_spring()
    await frames(51)
    check(city.record.has(Model.INSTALLED),"New slot only")
    if city.mode == city.Mode.WORKSHOP:
        await tap(KEY_ESCAPE)
    await preload("res://tests/last_proof_input.gd").wind(self,city)
    shot = city.get_node("LastProof")
    check(city.mode==city.Mode.TALK and not shot.visible,"Introduction")
    var spool: AudioStreamPlayer=shot.get_node("Resonance")
    check(not spool.playing and spool.stream==null and spool.cache.has("spool"),"prime the projector without playing it")
    await photo("00_lens")
    await prepared(0)
    await tap()
    check(shot.visible and not city.hero.can_move,"Film owns input")


func verify_routes() -> void:
    const Paths=preload("res://reconstruction/crossings/ledger.gd")
    const Routine=preload("res://tests/last_proof_input.gd")
    for mask in 1<<Model.Aid.size():
        var ledger=Paths.new()
        for i in 5:
            for path in 2:
                if mask & (1<<(i*2+path)):
                    ledger.file(Paths.CHAPTERS[i],path)
        var model=Model.new()
        model.collect(ledger)
        check(model.aids==mask,"Only the restored senses")
        model.key(KEY_D)
        check(model.key(KEY_L)==Model.Result.EXPLAIN and model.isolated<0,"Silence before the door")
        model.key(KEY_L)
        model.key(KEY_W)
        check(model.pinned==bool(mask & 1),"Hold the time mark")
        model.key(KEY_L)
        model.key(KEY_A)
        check(model.previous_sound==(1 if mask&2 else -1),"Compare only heard events")
        model.key(KEY_L)
        model.key(KEY_S)
        for i in Routine.STEPS.size():
            for keycode in Routine.STEPS[i]:
                model.key(keycode)
            check(model.found and model.sheet==i,"Projection uses player input "+str(i))
            if i==1: check(model.aimed==bool(mask&4),"Focus remembers the reticle")
            model.key(KEY_E)
        check(model.sheet==3,"Path does not bar the ending "+str(mask))


func verify_roll() -> void:
    var tags := [Model.INSTALLED,"lens:begin","lens:seen0","lens:read0",
            "lens:seen1","lens:read1","lens:seen2","lens:read2"]
    for mask in 1<<tags.size():
        var set_flags := {"0:visited":true}
        for i in tags.size():
            if mask & (1<<i):
                set_flags[tags[i]] = true
        var aligned := (mask & (mask+1))==0
        check(Model.valid_roll(set_flags,7,true)==aligned, "No skipped plates "+str(mask))
        check(Model.valid_roll(set_flags,7,false)==(mask in [0,255]),"Pending restoration "+str(mask))
        check(Model.valid_roll(set_flags,6,true)==(mask==0),"Final campaign only "+str(mask))
    var snapshot: Dictionary = JSON.parse_string(JSON.stringify({"version":Slot.VERSION,
            "level":city.record.level,"zone":city.record.zone,"growth":city.state.snapshot(),"flags":city.record.flags}))
    check(not city.record._decode(snapshot).is_empty(),"Final roll decodes")
    snapshot.flags.erase("lens:read1")
    check(city.record._decode(snapshot).is_empty(),"An interrupted roll cannot skip the second memory")


func play() -> void:
    file = "user://negative_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
    playback = "--readable" in OS.get_cmdline_user_args()
    verify_routes()
    await start()
    if not shot.visible:
        await unload()
        quit(1)
        return
    await photo("01_door")
    var rain: AudioStreamPlayer = shot.plate.get_node("Rain")
    check(rain.stream.loop and rain.playing and rain.bus==&"Effects","looping street behind the doorway")
    var spot:Vector2 = actor.position
    for code in [KEY_Q,KEY_SPACE,KEY_X,KEY_F,KEY_N,KEY_C,KEY_H]:
        await tap(code)
    check(actor.position.distance_to(spot)<1 and shot.book.hint==1 and city.mode==city.Mode.NEGATIVE,"No field action")
    await photo("02_help")
    await tap(KEY_H)
    check(shot.book.hint==2,"Two steps")
    await tap(KEY_E)
    check(shot.book.attempts==1 and not shot.book.found,"Not the parcel")
    await photo("03_other")
    await tap(KEY_W)
    await tap(KEY_L)
    await frames(10)
    await photo("04_stop")
    check(not rain.playing,"no rain over the listening test")
    check(shot.book.pinned and shot._filtering,"Time pin and room sound isolated")
    await tap(KEY_E)
    check(shot.book.attempts==2,"Not the threshold")
    await tap(KEY_D)
    var reading:Label=shot.get_node("Console/Print")
    check(reading.text==shot._note.obscured and reading.text!=shot._note.latent,"sound cue at the unopened moment")
    check(reading.get_line_count()==1 and reading.get_visible_line_count()==1,"sound cue fits")
    await tap(KEY_E)
    check(not shot.book.found and reading.text==shot._note.obscured,"Must hear the stop before the footsteps")
    await tap(KEY_L)
    check(reading.text==shot._note.latent,"time cue on the other side")
    await tap(KEY_W)
    await tap(KEY_L)
    check(shot.book.previous_sound==1 and shot.book.last_sound==2,"Compare claw taps against the quiet step")
    await photo("05_claws",24)
    await tap()
    check(shot.book.found and not shot._filtering,"First trace, ambience returns")
    check(rain.playing,"street returns after the evidence")
    await photo("06_first",49)
    await prepared(1)
    if not playback:
        await reload_film()
        check(shot.visible and shot.book.sheet==0 and shot.book.found,"Unread answer")
    await tap()
    await photo("07_dock")
    await tap()
    check(not shot.book.found and shot.book.attempts==1,"Capsule alone is a trap")
    await tap(KEY_W)
    await tap(KEY_W)
    check(shot.plate.film.material.get_shader_parameter("selvage") and shot.plate.film.material.get_shader_parameter("overlay"),"Both traces visible at half-lift")
    await photo("08_half")
    await tap(KEY_W)
    await tap(KEY_W)
    await tap(KEY_L)
    await tap(KEY_D)
    await tap()
    check(not shot.book.found and shot.book.attempts==2,"The brim was used to suspend the cap")
    await tap(KEY_D)
    await tap()
    check(not shot.book.found,"Off-axis")
    await photo("09_tilt")
    await tap(KEY_W)
    await tap(KEY_W)
    await photo("10_aligned")
    await tap()
    await photo("11_signal",42)
    check(shot.book.found,"Matched holes")
    await prepared(2)
    await tap()
    if not playback:
        await reload_film()
    check(shot.book.sheet==2 and not shot.book.found,"Third scene only")
    await photo("12_canal")
    var held := Vector2(1025,456)
    await click(held)
    check(shot.book.point==2,"Click at address")
    await click(held)
    await click(held)
    check(not shot.book.found and shot.book.voices==4,"Address is not ownership")
    await photo("13_address")
    for y in [296,380]:
        await click(Vector2(767,y))
        await click(Vector2(767,y))
        await click(Vector2(767,y))
        check(not shot.book.found,"Reject earlier name")
    check(shot.book.voices==7,"Three records")
    var docket:Control=shot.plate.get_node("Docket")
    check(docket.get_node("Gloss").visible,"Archived testimony")
    for line:Label in docket.get_node("Gloss").get_children():
        var width:=line.get_theme_font("font").get_string_size(line.text,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
        check(line.visible and width<=line.size.x,"Original testimony fits")
    await photo("14_notes")
    await click(Vector2(841,548))
    await click(Vector2(841,548))
    check(not shot.book.found,"Shadow still on paper")
    var switch:Control = shot.get_node("Console/Keys/Toggle/Caps/First")
    await click(switch.get_global_rect().get_center())
    check(shot.book.side==1,"Clickable lens key")
    # 글자를 눌러도 한 번만 움직인다.
    for side in [0,1]:
        await click(shot.get_node("Console/Keys/Toggle/Caption").get_global_rect().get_center())
        check(shot.book.side==side,"A printed command acts once")
    for i in 4:
        await click(held,MOUSE_BUTTON_WHEEL_UP)
    var still:int=shot.plate._frame
    var film_time:float=shot.plate.film.material.get_shader_parameter("reel_time")
    await frames(9)
    check(shot.plate.film.material.get_shader_parameter("reel_time")==film_time,"hold the film surface with the plate")
    check(shot.plate.holding and shot.plate._frame==still and docket.get_node("Shadow").modulate.a<1.0,"Layer stop and window")
    await photo("15_blank")
    await click(Vector2(841,548))
    check(shot.book.found,"Take the blank")
    await photo("16_owner",48)
    await click(Vector2(1152,512))
    check(city.mode==city.Mode.TALK and city.hud._scene==&"repair","Same conversation")
    var spool = shot.get_node("Prepare")
    check(not spool.is_processing() and spool._textures.is_empty() and not shot.plate,
        "release every strip before the reunion")
    check(before==Vector2i(city.state.stamps,city.state.xp),"No extra charge")
    verify_roll()
    if not playback:
        await reload_film()
        check(shot == null and city.hud._scene==&"repair","Skip reviewed reels")
        for id in city.record.flags.keys():
            if str(id).begins_with("lens:"):city.record.flags.erase(id)
        check(city.record.save_game(),"Save legacy")
        await reload_film()
        check(shot == null and city.hud._scene==&"repair","Existing reunion stays intact")
    await unload()
    await drain_audio()
    print("Last proof · 3 scenes, 5 senses, ",pictures," prints, ",failures," failures")
    quit(int(failures>0))
