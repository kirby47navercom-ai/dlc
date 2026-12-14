extends "res://tests/city_play.gd"
const Walker=preload("res://tests/reconstruction_walk.gd")
const Reader=preload("res://tests/evidence_input.gd")
const Book=preload("res://reconstruction/log.gd")
var drawn:=0
var readable:=false
var reader=Reader.new()


func snap(label:String) -> void:
    if evidence_dir.is_empty():return
    await RenderingServer.frame_post_draw
    var image:=root.get_texture().get_image()
    check(image.save_png(evidence_dir.path_join(label+".png"))==OK,label)
    drawn+=1


func play() -> void:
    await spawn()
    readable="--readable" in OS.get_cmdline_user_args()
    reader.use(self,game)
    for part in game.state.upgrades:
        if part.id!="SYS_OWL":game.state.unlock_old([part.id])
    game.apply_growth()
    game.growth.refresh()
    var duration:=Time.get_ticks_msec()
    var walk=Walker.new()
    var chosen:=-1
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--study="):chosen=int(arg.trim_prefix("--study="))
    for i in 9:
        if chosen>=0 and chosen!=i:continue
        checkpoint=Book.PAGES[i]
        var position:Vector2=game.hero.position
        var camera:Camera2D=game.hero.get_node("Follow")
        var limit:=camera.limit_right
        var funds:int=game.state.stamps
        # 수로의 도트 겹은 필드에만 걸린다. 재구성 방에서는 복원한 해상도로 보여야 한다.
        var filter:ShaderMaterial=game.get_node("PixelLayer/Resolution").material
        game.pixel=i==0
        game._resolution(null)
        var memory:ColorRect=game.get_node("Detective/MemoryGrid")
        check(memory.visible==game.pixel,"field grid enabled only in dot mode")
        var field_block:float=filter.get_shader_parameter("block_size")
        game.reconstruction.begin(checkpoint,game._field)
        await frames(4)
        check(is_equal_approx(filter.get_shader_parameter("block_size"),game.state.pixels()),"room resolution")
        check(not memory.visible,"street grid cannot enter the room")
        await walk.run(reader,not evidence_dir.is_empty(),readable)
        await frames(5)
        check(game.mode==game.Mode.FIELD and game.hero.can_move,"return")
        check(is_equal_approx(filter.get_shader_parameter("block_size"),field_block),"field resolution")
        check(memory.visible==game.pixel,"restore street grid on exit")
        game.pixel=false
        game._resolution(null)
        check(game.state.stamps==funds,"no extra postage")
        check(camera.limit_right==limit and game.street.visible and game.hero.position.distance_to(position)<3.5,"position")
        check(not game.reconstruction.bag.visible and game.reconstruction.get_node("Set").get_child_count()==0,"clean scene")
        print("PASS field ",checkpoint,"    inputs=",reader.operations)
    check(game.record.save_game(),"save")
    if chosen<0:
        await reload_case()
        for i in 9:check(game.state.research.negatives.closed(i),"archive "+str(i))
    game.music.stop_all()
    game.queue_free()
    await frames(5)
    var wait:=Time.get_ticks_msec()+320
    while Time.get_ticks_msec()<wait:
        OS.delay_msec(3)
        await process_frame
    preload("res://case/save_slot.gd").clear(file)
    print("Investigations · %d stops, %d images, %d ms, 0 failures"%[walk.progress,drawn,Time.get_ticks_msec()-duration])
    quit()
