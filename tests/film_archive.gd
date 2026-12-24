extends "res://tests/automation.gd"
## 지난 사건 수첩에서 본 필름, 앞선 기록과 제보지를 함께 열어도 원래 지면에 돌아온다.
const Ledger = preload("res://reconstruction/log.gd")
var dossier
var cinema
var films := 0
var links := 0


func command(letter: String) -> Control:
    for piece in dossier.spread.commands.get_children():
        if piece.visible and piece.keys==letter: return piece
    return null


func press_cap(letter: String) -> void:
    var use:=command(letter)
    check(use!=null,"Clickable "+letter)
    if not use:return
    var cap:Control=use.get_node("Caps/First")
    var pos:=cap.get_global_rect().get_center()
    for down in [true,false]:
        var event:=InputEventMouseButton.new()
        event.button_index=MOUSE_BUTTON_LEFT
        event.pressed=down
        event.position=pos
        root.push_input(event,true)
        await frames(2)


func layout() -> void:
    var keys:Control=dossier.spread.commands
    check(keys.get_combined_minimum_size().x<=keys.size.x and keys.get_global_rect().end.x<=1495,"Review captions")
    for part in ["Next","Hint"]:
        var line:Label=dossier.spread.review.get_node(part)
        if not line.visible: continue
        var lines:=line.get_line_count()
        var height:=lines*line.get_line_height()+maxi(0,lines-1)*line.get_theme_constant("line_spacing")
        check(height<=line.size.y+1 and lines==line.get_visible_line_count(),"Review "+part+" "+line.text)
    for piece in dossier.spread.commands.get_children():
        if piece.visible:
            check(piece.get_global_rect().end.x<1540.0,"Command fits "+piece.keys)


func prepared(id: String) -> void:
    var file: Resource = cinema.Kit.file(Ledger.PAGES.find(id))
    var time_limit := Time.get_ticks_msec() + 4500
    while cinema.loader.is_processing() and Time.get_ticks_msec() < time_limit:
        OS.delay_msec(2)
        await process_frame
    check(cinema.loader.prepared(file.street) and cinema.loader.prepared(file.film), id + " staged on selection")
    var expected := {file.film: true}
    for dependency in ResourceLoader.get_dependencies(file.street):
        var path := dependency.rsplit("::",true,1)[-1]
        if path.get_extension() in ["webp","png"]:
            expected[path] = true
    var cached: Dictionary = cinema.loader._textures
    check(cached.size() == expected.size(), id + " keeps only this film and room")
    for path in expected:
        var texture: Texture2D = cached.get(path)
        check(texture != null and texture.get_rid().is_valid() and texture.get_width() > 0
                and texture.get_height() > 0, id + " loaded " + path.get_file())


func change_selection() -> void:
    var former: Resource = cinema.Kit.file(0)
    dossier.open("pause")
    await frames(10)
    await tap(KEY_D)
    await tap(KEY_W)
    await frames(16)
    check(dossier.ch == 2 and dossier.choice == 4, "Rapidly switch films")
    await prepared("replace")
    check(not cinema.loader.prepared(former.street) and not cinema.loader.prepared(former.film),
            "Previous room dropped")
    await tap(KEY_N)
    await frames(7)
    check(not cinema.loader.is_processing() and cinema.loader._textures.is_empty(), "No work after closing")
    # Cancel an in-flight request as well.
    dossier.open("wing")
    await frames(8)
    await tap(KEY_N)
    var time_limit := Time.get_ticks_msec() + 4500
    while cinema.loader.is_processing() and Time.get_ticks_msec() < time_limit:
        OS.delay_msec(2)
        await process_frame
    check(not cinema.loader.is_processing() and cinema.loader._textures.is_empty(),
            "Cancelled background preparation released")


func to_line(index:int) -> void:
    for i in 12:
        if not cinema.active or city.hud._line_number>=index:break
        await tap()
    check(cinema.active and city.hud._line_number==index,"step to dialogue "+str(index))


func inspect_print() -> void:
    var still=cinema.still
    var art:Sprite2D=still.get_node("Art")
    check(not still.press and not still.has_node("Print"), "closed films do not allocate the print surface")
    var sheet:Texture2D=load(cinema.Kit.file(0).film)
    still.roll(sheet,0,"pause")
    var marks=still.marks
    still.clear()
    var ticket:Node2D=marks.get_node("pause/Ticket")
    var dial:Node2D=marks.get_node("pause/Dial")
    check(absf(dial.get_node("Hour").rotation_degrees+50.0)<0.1 and
            absf(dial.get_node("Minute").rotation_degrees-120.0)<0.1 and
            ticket.get_node("Time").text=="10:30","watch stops ten minutes before departure")
    check(marks.get_node("consent/Seal").text.replace("\n"," ")=="모두 동의","petition stamp")
    check(marks.get_node("wing/Slip/LastLine").text=="탐정 사무실 앞 전달 완료","last delivery")
    var cuts=marks.get_node("punch")
    check(cuts.get_child_count()==3 and
            is_equal_approx(cuts.get_node("Letter").position.x,cuts.get_node("Strap").position.x) and
            is_equal_approx(cuts.get_node("Letter").position.x,cuts.get_node("Draft").position.x),
            "three aligned holes from one die")
    for stage in range(-1,5):
        still.roll(sheet,stage,"pause")
        check(still.marks == marks, "reuse the same press on a different animation tier")
        var cells:Dictionary={0:true}
        var origin:Vector2=ticket.position
        var raised:=false
        for i in 210:
            if not still.is_processing():break
            still._process(1.0/60.0)
            cells[art.frame]=true
            if ticket.position.y<origin.y-10:raised=true
        check(not still.is_processing() and cells.size()==[1,1,7,10,19,36][stage+1],
                "restored exposures "+str(stage))
        check(raised==(stage>0) and ticket.position.is_equal_approx(origin),"ticket travels with its ink")
        still.clear()
    check(not art.texture and not art.material.get_shader_parameter("has_marks"),"no print left")


func replay_exchange() -> void:
    var pair=cinema.room.exchange
    var pose:Vector2=city.hero.global_position
    var camera:Camera2D=city.hero.get_node("Follow")
    var mark:Marker2D=pair.get_node("../Framing/Punch")
    check(pair.visible and not cinema.still.visible and not cinema.still.get_node("Art").texture,"no centered handout")
    check(not city.hero.art.visible and not cinema.room.resident.visible,"no doubled characters")
    check(pose.distance_to(pair.get_node("Nora").global_position)<1,"Nora's feet anchored")
    check(pair.global_position==cinema.room.resident.global_position,"Toby's feet anchored")
    check(pair.frame<20 and not city.hud.talk.get_node("Veil").visible,"concealed before Otto speaks")
    check(city.hud.talk.get_global_rect().end.y<pair.get_global_transform_with_canvas().origin.y-245,"clear of hands")
    await to_line(3)
    check(pair.frame>=20 and pair.frame<40,"draw from coat")
    await to_line(4)
    await frames(106)
    check(pair.frame==59,"hold the contact pose for the reply")
    check(is_equal_approx(camera.zoom.x,mark.zoom) and mark.get_global_transform_with_canvas().origin.distance_to(
            Vector2(800,mark.screen_y))<1,"punch fills its recorded frame")
    var view:=camera.get_screen_center_position()
    await frames(8)
    check(camera.get_screen_center_position().distance_to(view)<1 and city.hero.global_position.distance_to(pose)<1,
            "steady lens after the handoff, feet never leave the mark")


func screen(id:String) -> void:
    var flag_snapshot:Dictionary=city.record.flags.duplicate(true)
    var log_snapshot:Dictionary=city.state.research.snapshot()
    var funds:=Vector2i(city.state.stamps,city.state.xp)
    var before:Vector2=city.hero.position
    var camera:Camera2D=city.hero.get_node("Follow")
    var edge:=camera.limit_right
    dossier.open(id)
    await frames(30)
    await prepared(id)
    check(command("L")!=null and dossier.view==dossier.View.INDEX,id+" listed")
    if id=="pause":
        await press_cap("L")
        check(cinema.active and cinema.replaying and city.mode==city.Mode.TALK,"Index film")
        await tap(KEY_ESCAPE)
        check(dossier.visible and dossier.view==dossier.View.INDEX and not cinema.active,"Interrupt screening")
        await press_cap("L")
        var back:=InputEventMouseButton.new()
        back.button_index=MOUSE_BUTTON_RIGHT
        back.pressed=true
        back.position=Vector2(800,450)
        root.push_input(back,true)
        await frames(4)
        check(dossier.visible and dossier.view==dossier.View.INDEX and not cinema.active,"Right click leaves a screening")
    await tap()
    await frames(34)
    check(dossier.view==dossier.View.REVIEW and dossier.page.id==id and command("L")!=null,id+" reviewed")
    layout()
    await snap("rewatch_"+id+"_record")
    var link:String=dossier.registry.related(id)
    if link:
        links+=1
        if id=="punch":await press_cap("R")
        else:await tap(KEY_R)
        await frames(32)
        check(dossier.page.id==link and dossier.registry.review_origin==id,id+" reference")
        layout()
        await snap("rewatch_"+id+"_past")
        await tap(KEY_R)
        await frames(32)
        check(dossier.registry.review_origin=="" and dossier.page.id==id,id+" reverse bind")
    else:
        await tap(KEY_R)
        check(dossier.page.id==id and not command("R"),"No invented connection "+id)
    if command("F"):
        await tap(KEY_F)
        await tap(KEY_L)
        check(not cinema.active and dossier.spread.insert.visible,"Paper owns keyboard")
        await tap(KEY_ESCAPE)
    if films%2==0:await press_cap("L")
    else:await tap(KEY_L)
    check(city.mode==city.Mode.TALK and cinema.replaying and not dossier.visible,id+" read only")
    if not cinema.active:return
    await frames(32)
    var bin: String="field" if id=="boots" else "evidence"
    check(cinema.account.film=="res://art/inquiry/"+bin+"/"+id+".webp",id+" film")
    if id=="boots":
        await replay_exchange()
    else:
        check(cinema.still.visible and not cinema.room.exchange,id+" paper")
        var sheet:Sprite2D=cinema.still.get_node("Art")
        check(sheet.texture.resource_path==cinema.account.film,id+" only the current evidence")
        var imprinted:bool=id in ["pause","punch","flower","wing","consent"]
        check(sheet.material.get_shader_parameter("has_marks")==imprinted,id+" marks enabled")
        for plate in cinema.still.marks.get_children():
            if plate is CanvasItem:check(plate.visible==(plate.name==id),id+" isolated marks "+str(plate.name))
    await snap("rewatch_"+id+"_frame")
    if id=="boots":
        await tap(KEY_ESCAPE)
        await frames(8)
        check(dossier.visible and not cinema.active and city.hero.art.visible,"interrupt at hand contact")
        await tap(KEY_L)
        check(cinema.active and cinema.room.exchange.frame<20,"replay starts with empty glove")
        await to_line(5)
        await frames(106)
        check(cinema.room.exchange.frame==79 and not cinema.still.visible,"transfer complete after fast advance")
    for i in 10:
        if not cinema.active: break
        await tap()
    await frames(12)
    check(dossier.visible and dossier.view==dossier.View.REVIEW and dossier.page.id==id,"Return to "+id)
    check(not cinema.replaying and not cinema.active and not cinema.still.visible and city.hero.art.visible,"Released film")
    check(not cinema.still.get_node("Art").texture and not cinema.still.marks._moving
            and cinema.still.press.render_target_update_mode==SubViewport.UPDATE_DISABLED,id+" release print")
    check(city.hero.position.distance_to(before)<2 and edge==camera.limit_right,"Restored camera")
    check(city.state.research.snapshot()==log_snapshot and city.record.flags==flag_snapshot,id+" proof unchanged")
    check(Vector2i(city.state.stamps,city.state.xp)==funds,id+" no replay payment")
    await tap()
    check(dossier.view==dossier.View.INDEX and dossier.FILES.files[dossier.ch].pages[dossier.choice].id==id,"Index position")
    await tap(KEY_N)
    check(city.mode==city.Mode.FIELD and not dossier.visible,"Controls returned")
    films+=1


func play() -> void:
    file="user://archive_%d_%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
    await station()
    dossier=city.growth.dossier
    cinema=city.reconstruction
    check(not dossier.registry.film("pause") and not dossier.registry.related("pause"),"No future answer")
    cinema.replay("pause",Callable())
    check(not cinema.active,"Cannot project unopened films")
    # 오토가 일지를 언급하는 필름은 일지를 해독한 뒤에만 볼 수 있다.
    city.record.level=5
    city.record.mark("5:asked")
    dossier.open("wing")
    await frames(30)
    check(dossier.ch==5 and dossier.choice==5 and not command("L"),"No access to the wing film yet")
    await tap()
    await frames(32)
    check(dossier.visible and dossier.choice==4 and dossier.ch==5 and not cinema.active,"Wing leads to the diary first")
    await tap(KEY_N)
    check(city.mode==city.Mode.FIELD and not dossier.visible,"Leave without recording the film")
    city.record.level=6
    city.state.research.inherit_until(7)
    for district in range(1,6):
        for event in city.record.REWARDS:
            city.record.mark("%d:%s"%[district,event])
    city.state.migrate_city(6,city.record.flags,0,0,1400)
    for item in city.state.upgrades:
        if item.id!="SYS_OWL":city.state.unlock_old([item.id])
    for i in city.state.CATALOG.report_pages.size():city.state.keep_report(i)
    city.apply_growth()
    city.growth.refresh()
    await change_selection()
    inspect_print()
    for id in Ledger.PAGES:
        await screen(id)
    check(links==7 and films==9,"Complete archive")
    await unload()
    Slot.clear(file+".city")
    await drain_audio()
    print("Film archive · ",films," films, ",links," comparisons, ",failures," failures")
    quit(int(failures>0))
