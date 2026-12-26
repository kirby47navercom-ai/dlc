extends "res://tests/city_play.gd"
const Ledger=preload("res://reconstruction/crossings/ledger.gd")
const Reader=preload("res://tests/evidence_input.gd")
const Pilot=preload("res://tests/crossing_walk.gd")
var driver=Pilot.new()
var reader=Reader.new()
var draws:=0


func snap(tag:String) -> void:
    if evidence_dir.is_empty():return
    await RenderingServer.frame_post_draw
    var image:=root.get_texture().get_image()
    check(image.save_png(evidence_dir.path_join(tag+".png"))==OK,"write "+tag)
    draws+=1


func check_projection(view) -> void:
    var floor_y: float = view.district.get_node("Street/Ground").position.y
    if view.cast:
        var expected: Vector2 = view.origin + Vector2(view.bystanders[view.index], 0)
        check(view.district.to_local(view.cast.global_position).is_equal_approx(expected),
                "the street offset must not move a witness in the film")
    for i in 2:
        check(is_equal_approx(view.spots[i].y, floor_y), "observation must be on the sidewalk")
        if view.text.district != 4:
            continue
        var roof: StaticBody2D = view.district.get_node("Paths/Roof%d" % (i * 2))
        var stamp: Sprite2D = view.station[i].get_node("Icon")
        var plate: Sprite2D = roof.get_node("Canopy")
        check(plate.is_visible_in_tree() and plate.get_rect().has_point(plate.to_local(stamp.global_position)),
                "the film must keep each press seal on its own inspection deck")
        check(view.trails[i].get_rect().end.y + 44 < roof.position.y, "the label covers the inspection deck")
        check(not roof.can_process(), "projected platforms must not intercept the walk")


func play() -> void:
    await spawn()
    for part in game.state.upgrades:
        if part.id!="SYS_OWL":game.state.unlock_old([part.id])
    var data=game.state.research
    game.record.level=6
    for i in range(1,6):
        for tag in game.record.REWARDS:
            game.record.mark("%d:%s"%[i,tag])
    data.inherit_until(7)
    data.sealed=1|(1<<5)
    data.crossings.pages.clear()
    game.apply_growth()
    game.growth.refresh()
    var wait:bool="--readable" in OS.get_cmdline_user_args()
    reader.use(self,game)
    driver.test_direct=true
    for ch in Ledger.CHAPTERS:
        if ch in [2,4] and game.record.zone != ch:
            await reader.focus(ch,6)
            await reader.key()
            check(game.mode==game.Mode.FIELD and not game.reconstruction.active, "missing witness sends Nora back to the street")
            check(not data.crossings.pages.has(str(ch)), "no progress before reaching the site")
        await enter(ch)
        checkpoint="field evidence "+str(ch)
        var pose:Vector2=game.hero.position
        var stamps:int=game.state.stamps
        var xp:int=game.state.xp
        var first:=int(ch==4 or ch==1)
        await reader.focus(ch,6)
        await frames(30)
        await snap("cross_%d_book"%ch)
        await reader.key()
        check(game.reconstruction.active,"mandatory inference")
        check_projection(game.reconstruction.room)
        await driver.run(reader,first,not evidence_dir.is_empty(),wait)
        check(reader.pages.visible and reader.pages.view==reader.pages.View.BOARD,"return to theory")
        await tap(KEY_ESCAPE)
        check(reader.pages.visible and reader.pages.view==reader.pages.View.INDEX,"review")
        await reader.focus(ch,6)
        await tap(KEY_L)
        check(game.reconstruction.active,"re-examine with alternative")
        check_projection(game.reconstruction.room)
        await driver.run(reader,1-first,not evidence_dir.is_empty(),wait,false,true)
        check(reader.pages.visible and reader.pages.view==reader.pages.View.INDEX,"replay ends on index")
        await tap(KEY_ESCAPE)
        await frames(5)
        check(game.street.visible and game.mode==game.Mode.FIELD and game.hero.can_move and game.hero.position.distance_to(pose)<3.,"restore main scene")
        check(stamps==game.state.stamps and xp==game.state.xp,"no stamp farming")
        check(data.close(ch),"chapter ready")
        print("PASS projection ",ch)
    check(game.record.save_game(),"archive")
    await reload_case()
    for ch in Ledger.CHAPTERS:
        for i in 2:check(game.state.research.crossings.won(ch,i),"remember path")
    game.music.stop_all()
    game.queue_free()
    await frames(5)
    var until:=Time.get_ticks_msec()+380
    while Time.get_ticks_msec()<until:
        OS.delay_msec(2)
        await process_frame
    preload("res://case/save_slot.gd").clear(file)
    print("Street readings · 10 observations, %d captures, both solutions retained · 0 failures"%draws)
    quit()
