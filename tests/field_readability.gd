extends "res://tests/city_play.gd"
## 고정된 발 위치로 도트, 켜진 장치, 재연 도구의 겹침을 비교한다. 실제 등반은 upper_routes가 맡는다.
var drawn:=0


func detail(frame:Image,center:Vector2i,half:Vector2i) -> int:
    # 큰 도트 한 칸 안에 남은 강한 경계만 센다. 칸 사이의 경계와 잔광은 제외한다.
    var count:=0
    for x in range(center.x-half.x,center.x+half.x):
        if x%game.memory_block==0:continue
        for y in range(center.y-half.y,center.y+half.y,2):
            var diff:=frame.get_pixel(x,y)-frame.get_pixel(x-1,y)
            if absf(diff.r)+absf(diff.g)+absf(diff.b)>.38:count+=1
    return count


func photo(tag:String) -> void:
    if evidence_dir.is_empty():return
    await RenderingServer.frame_post_draw
    var picture:=root.get_texture().get_image()
    if tag in ["dot","tint"]:
        var feet:=Vector2i(game.hero.get_global_transform_with_canvas().origin)
        var perch:=Vector2i(game.owl.get_global_transform_with_canvas().origin)
        var band:=Vector2i(80,76)
        var actor:=detail(picture,feet-Vector2i(0,85),band)
        var bird:=detail(picture,perch,Vector2i(62,48))
        var world:=detail(picture,feet+Vector2i(430,-160),band)
        check(actor>400 and bird>170 and world<120,"two restored actors against coarse street "+tag)
        print("Within-grid edges · ",tag," Nora ",actor," Otto ",bird," street ",world)
    check(picture.save_png(evidence_dir.path_join("sight_"+tag+".png"))==OK,tag)
    drawn+=1


func stand(at:Vector2) -> void:
    game.hero.position=at+Vector2.UP*2
    game.hero.velocity=Vector2.ZERO
    game.hero.arrive()
    game.owl.position=at+Vector2(130,-182)
    game.owl.reset_flight()
    var cam:Camera2D=game.hero.get_node("Follow")
    cam.reset_smoothing()
    cam.force_update_scroll()
    await frames(36)
    check(game.hero.is_on_floor(),"land at "+str(at))


func room_sample(page:String,first:int) -> void:
    var film=game.reconstruction
    film.begin(page,game._field)
    await finish_lines()
    await frames(25)
    if first==1:await tap(KEY_D)
    await tap()
    check(film.part==film.Part.WALK,"start walk "+page)
    await frames(42)
    var way:Control=film.way
    var distance:Label=way.get_node("Distance")
    var expected:=ceili(film._approach(film.goal())/preload("res://growth/catalog.gd").METRE)
    check(way.visible and distance.text=="%d m"%expected,"distance in metres")
    check(way.get_node("Tip").scale.x==(-1 if first==0 else 1),"edge arrow")
    check(not distance.get_rect().intersects(way.get_node("Label").get_rect()),"caption fits")
    await photo(page+"_far")
    var at:Vector2=film.goal().global_position
    await stand(game.hero.position.move_toward(at,180))
    check(way.visible and distance.text.trim_suffix(" m").to_int()<expected,"distance updates "+page)
    await stand(at)
    check(not way.visible and game.hud.prompt.visible,"one nearby prompt")
    check(is_equal_approx(film.goal().modulate.a,1.0),"clear beside prop")
    check(absf(game.owl.position.x-film.goal().get_node("Icon").global_position.x)>120.0,"Otto beside tool")
    await photo(page+"_near")
    await stand(Vector2(film.goal().get_node("Icon").global_position.x,at.y))
    check(film.goal().modulate.a<.65 and game.hud.prompt.visible,"walk through "+page)
    await photo(page+"_cross")
    await tap(KEY_ESCAPE)
    await frames(4)
    check(not film.active and game.mode==game.Mode.FIELD,"leave "+page)


func play() -> void:
    await spawn()
    game.record.level=6
    for i in 7:
        for mark in ["visited","npc","a","b","asked"]:
            game.record.mark("%d:%s"%[i,mark])
        if i>0 and i<6:game.record.mark("%d:won"%i)
    for item in game.state.upgrades:
        game.state.unlock_old([item.id])
    game.state.badge("ACH_FORGE")
    game.state.badge("ACH_DEEP")
    for proof in ["weight","rails","cool","glass","roller","bridge"]:
        game.state.research.prove(proof)
    game.apply_growth()
    await enter(0)
    await stand(game.street.get_node("Paths/Awning").global_position)
    var note=game.get_node("HUD/ClimbNote")
    check(note.visible and note.jet.visible,"upward dash on the awning")
    for command in [note.charge.get_node("Jump"),note.step_key,note.jet.get_node("Dash")]:
        var glyph:Label=command.get_node("Caps/First/Top/Glyph")
        check(glyph.get_theme_font_size("font_size")*.6>=12 and command.modulate.a==1.0,"readable first instruction at 960 x 540")
    check(not note.get_rect().intersects(game.hud.notice.get_rect()),"keep the top notice clear")
    await photo("loft")
    await frames(ceili(note.read_time*Engine.physics_ticks_per_second)+2)
    check(not note.visible,"close the note while idle")
    await tap(KEY_S)
    check(note.visible,"kneel to read again")
    await enter(5)
    await stand(Vector2(5300,game.street.get_node("Street/Ground").position.y))
    await photo("canal")
    await stand(game.street.get_node("Paths/Control2").global_position)
    await photo("console")
    await tap(KEY_T)
    await frames(40)
    await stand(game.roofs.get_node("Decks/Slip").global_position)
    await photo("dot")
    await tap(KEY_T)
    await frames(13)
    check(not game.pixel and note.visible and note.swap.visible and not note.charge.visible and "공중" in note.swap.caption,"canal achievement still teaches aerial switches")
    await photo("retry")
    await enter(6)
    await stand(Vector2(3580,game.street.get_node("Street/Ground").position.y))
    await photo("tower")
    await tap(KEY_T)
    await frames(40)
    await stand(game.roofs.get_node("Decks/Tint").global_position)
    await photo("tint")
    await tap(KEY_T)
    await frames(40)
    await approach("lens0",true)
    await tap(KEY_Q)
    await frames(500)
    check(game.thermal and game.get_node("Effects/Light").color==game.thermal_tint,"permanent Q after eight seconds")
    var lens: Sprite2D = game.points.get_node("lens0/Icon")
    check(lens.self_modulate.a<.8 and lens.modulate.r>1.0,"separate the hot lens without erasing its signal")
    await photo("heat")
    await tap(KEY_Q)
    check(not game.thermal and game.get_node("Effects/Light").color.a==0,"manual Q still toggles")
    await photo("clear")
    await stand(Vector2(lens.global_position.x+300,game.street.get_node("Street/Ground").position.y))
    check(is_equal_approx(lens.self_modulate.a,1.0) and lens.modulate.a<.2,"hidden lens stays hidden after walking past")
    await enter(4)
    var press: Sprite2D = game.street.get_node("Decor/press11")
    var ground: float = game.street.get_node("Street/Ground").position.y
    await stand(Vector2(press.global_position.x,ground))
    await photo("press")
    var crossing := press.self_modulate
    await stand(Vector2(press.global_position.x+300,ground))
    await photo("press_clear")
    check(is_equal_approx(crossing.a, 1.0) and is_equal_approx(press.self_modulate.a, 1.0),
            "the wall must not show through the press")
    check(crossing.get_luminance() < press.self_modulate.get_luminance() * 0.9,
            "ease contrast on the wheel only while passing through")
    await room_sample("punch",1)
    await room_sample("paper",0)
    await enter(5)
    await room_sample("boots",1)
    await room_sample("wing",0)
    game.music.stop_all()
    game.queue_free()
    await frames(6)
    # A fixed-step run can simulate the entire delay in less than one mix.
    var until := Time.get_ticks_msec() + 250
    while Time.get_ticks_msec() < until:
        OS.delay_msec(2)
        await process_frame
    preload("res://case/save_slot.gd").clear(file)
    print("Field visibility · %d captures, 0 failures"%drawn)
    quit()
