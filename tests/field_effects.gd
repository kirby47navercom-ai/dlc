extends "res://tests/automation.gd"
## 60 Hz. 같은 경로를 헤드리스와 실제 GL 창에서 검사한다. 개인 저장은 사용하지 않는다.
## -- --capture-dir=<폴더> 옵션은 원본 크기와 축소본을 함께 남긴다.
var fx
var patch
var live := DisplayServer.get_name() != "headless"
var checked := 0


func picture(label: String) -> void:
    if not live:
        return
    await RenderingServer.frame_post_draw
    var frame := root.get_texture().get_image()
    check(frame.get_size() == Vector2i(1600,900),label+" viewport")
    var smallest := 1.0
    var largest := 0.0
    for y in range(17,900,31):
        for x in range(12,1600,37):
            var shade := frame.get_pixel(x,y).get_luminance()
            smallest = minf(smallest,shade)
            largest = maxf(largest,shade)
    check(largest - smallest > 0.23,label+" scene contrast")
    if label == "lost":
        check_open_street(frame)
    checked += 1
    if not evidence_dir.is_empty():
        check(frame.save_png(evidence_dir.path_join("fx_"+label+".png")) == OK,"capture")
        frame.resize(960,540,Image.INTERPOLATE_LANCZOS)
        check(frame.save_jpg(evidence_dir.path_join("fx_"+label+".jpg"),0.96) == OK,"thumbnail")


func check_open_street(frame: Image) -> void:
    # Compare the body to the empty street beside it, above the dialogue box.
    # A bright silhouette alone passes on a bright background too.
    var feet: Vector2 = game.hero.art.get_global_transform_with_canvas().origin
    var scale := Vector2(frame.get_size()) / root.get_visible_rect().size
    var visible_samples := 0
    var total := 0
    for y in range(-128, -36, 4):
        var street := frame.get_pixelv(Vector2i((feet + Vector2(126, y)) * scale))
        for x in range(-48, 48, 4):
            var ink := frame.get_pixelv(Vector2i((feet + Vector2(x, y)) * scale))
            if absf(ink.get_luminance() - street.get_luminance()) > 0.32:
                visible_samples += 1
            total += 1
    print("Street silhouette · ", visible_samples, "/", total, " samples")
    check(visible_samples > total / 3.0, "Nora stands out after the seizure")


func strike() -> void:
    spawn()
    await frames(22)
    var glass: ShaderMaterial = game.get_node("PixelLayer/Resolution").material
    var optics = game.get_node("PixelLayer/Optics")
    check(optics.is_visible_in_tree() and optics.plate.get_shader_parameter("light")>0.,"sun before seizure")
    check(is_equal_approx(glass.get_shader_parameter("glint"),0.6),"restraint in opening")
    await picture("smile")
    await frames(28)
    await picture("skeptic")
    await finish_lines()
    await go(930,false)
    await tap(KEY_SPACE)
    await go(alley_x("Capsule") - 30)
    await frames(30)
    check(is_equal_approx(glass.get_shader_parameter("glint"),1.0),"field light")
    await picture("before")
    await tap()
    var seal = game.hud.stamp
    check(seal.visible and seal.scale.x > 1.0,"approach")
    await frames(11)
    check(seal.get_node("Bleed").visible and seal.scale.is_equal_approx(Vector2.ONE),"impact and hold")
    check(book.stage == Stage.CENSORED and seal.get_node("Mark").text == "검 열","impact and loss in sync")
    check(not optics.visible and not optics.is_processing(),"no optics after the seal")
    await picture("impact")
    await frames(10)
    await picture("ink")
    await frames(40)
    check(not seal.visible and not seal.get_node("Left").visible and game.mode == Mode.TALK,"impact clears")
    await picture("lost")
    check(not game.get_node("Growth/Visuals/Discovery").is_visible_in_tree(),"no initial rewards")
    await finish_lines()
    await go(alley_x("Hat") - 3)
    await tap()
    check(not game.get_node("Growth/Visuals/Discovery").is_visible_in_tree(),"first clue is silent")
    await finish_lines()
    await go(1222)
    await tap()
    var token = game.get_node("Growth/Visuals/Discovery")
    check(token.visible and not token.get_node("Ink").visible,"stamp before color")
    await frames(26)
    check(not token.visible,"first stamp finishes")
    game.queue_free()
    await frames(5)


func street() -> void:
    await station()
    city.record.save_failed.connect(func(): check(false,"non-reloadable stage fixture"))
    city.state.earn(160,1310)
    city.state.prior_film = false
    for item in city.state.upgrades:
        if item.id != "SYS_OWL" and item.id != "GFX_07" and not item.id.begins_with("ANI_"):
            if not city.state.has(item.id) and not city.state.reason(item.id):
                city.state.purchase(item.id)
    check(city.state.purchase("ANI_01"),"first wing film")
    await city.travel(1)
    city._field()
    fx = city.get_node("Growth/Visuals")
    patch = fx.get_node("Patch")
    var site = city.points.get_node("a")
    actor.position = site.position - Vector2(124,0)
    actor.get_node("Follow").reset_smoothing()
    await frames(65)
    await tap()
    var mark = fx.get_node("Discovery")
    check(mark.is_visible_in_tree() and mark.get_node("Ink").visible,"ink at first discovery")
    check(mark.global_position == site.get_node("Icon").global_position,"clue anchor")
    await frames(5)
    await picture("clue")
    await frames(18)
    check(not mark.visible and city.mode == city.Mode.TALK,"short burst below dialogue")
    var glass: ShaderMaterial = city.get_node("PixelLayer/Resolution").material
    for shader in [glass,fx.vista,fx._grade]:
        check(is_equal_approx(shader.get_shader_parameter("glint"),fx.reflection_ratio),"light follows speaker")
    var distance: float = fx._distance
    await frames(30)
    check(absf(fx._distance-distance-fx.walking_ratio*fx.pass_speed*0.5)<1.0,"quieter passing crowd")
    await picture("talk")
    city._field()
    await tap()
    check(not mark.visible,"no second discovery")
    city._field()
    await frames(25)
    check(is_equal_approx(glass.get_shader_parameter("glint"),1.0),"light returns")
    city.growth.open()
    city.growth.shop.open(city.state,"GFX_07")
    await frames(25)
    await tap()
    await frames(26)
    check(patch.get_node("Scan").visible and patch.get_node("Copy").visible,"field ink under restored desk")
    await picture("wash")
    await tap(KEY_ESCAPE)
    check(not patch.get_node("Scan").visible and not patch.get_node("Copy").visible,"close cancels reveal")
    fx.patch("MOV_BASE")
    await frames(12)
    await picture("ring")
    fx.discovery(site.get_node("Icon"))
    for index in range(1,7):
        for event in city.record.REWARDS:
            city.record.mark("%d:%s" % [index,event])
    city.record.mark("square")
    city.record.level = 7
    # A released legacy save could repair Otto before restoring the faces and flapping.
    # The new purchase order is tested in press and campaign_continuity.
    city.state.research.inherit_until(7)
    city.state.unlock_old(["SYS_OWL"])
    check(city.record.save_game(),"completed pre-film fixture")
    await city.travel(0)
    city._field()
    check(not mark.visible and not patch.get_node("Scan").visible,"travel cancels ink")


func companions() -> void:
    var seat = city.points.get_node("Seat")
    actor.position = seat.position - Vector2(85,0)
    actor.get_node("Follow").reset_smoothing()
    await frames(48)
    await tap()
    check(not city.duet._marks,"no full flight before film recovery")
    city._field()
    for key in ["ANI_02","ANI_03","ANI_05"]:
        check(city.state.purchase(key),"restored "+key)
    city.state.settings.dusk = true
    city.apply_growth()
    city.growth.refresh()
    var base: Vector2 = city.owl_distance
    var size: Vector2 = city.owl.scale
    for name in ["Repair","Bench"]:
        var track = city.duet.get_node(name)
        var lines: String = city.story.get(name.to_lower())
        var n := lines.split("\n").size()
        var target := base
        city._say(lines,Callable(),track)
        check(city.duet._marks == track,name+" active")
        for line in n:
            for cue in track.get_children():
                if cue.line == line+1:
                    target = Vector2(-cue.position.x,cue.position.y)
            await frames(80)
            var actual := Vector2(absf(city.owl._center.x-actor.position.x),city.owl._center.y-actor.position.y)
            check(actual.distance_to(target)<0.65 and city.owl.scale == size,name+" mark "+str(line+1))
            check(actual.x >= 103.8 and actual.y <= -145.0,name+" clear of the face")
            if line in ([0,1,4,5,7] if name == "Repair" else [1,2,3]):
                await picture(name.to_lower()+str(line))
            await tap()
        check(city.mode == city.Mode.FIELD and not city.duet._marks,name+" end")
        await frames(54)
    city._say(city.story.repair,Callable(),city.duet.get_node("Repair"))
    for i in city.story.repair.split("\n").size(): await tap()
    await frames(50)
    var home: Vector2 = actor.position + Vector2(-actor.facing*base.x,base.y)
    check(city.owl._center.distance_to(home)<1.0 and not city.duet._marks,"no queued flapping after skip")
    check(city.hud.get_node("ExpressionCue").is_stopped(),"no old expression timer")


func play() -> void:
    await strike()
    await street()
    await companions()
    await unload()
    await drain_audio()
    print("Field effects: seal, ink, wash, glint, crowd, duet, skips, %d rendered frames, %d failures" % [checked,failures])
    quit(1 if failures else 0)
