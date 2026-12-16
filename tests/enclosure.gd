extends "res://tests/automation.gd"
## 제보와 주홍 친전은 실제로 확인한 기록에만 첨부한다.
var sheet
var insert
var preferences
var seen:=0
var messages:=0


func pool() -> void:
    var profile:=Growth.new()
    var total:=profile.CATALOG.report_pages.size()
    check(total==18 and total==profile.CATALOG.reports.size(),"18 associated reports")
    var recent:=PackedStringArray()
    for stage in 7:
        var available:=0
        for page in profile.CATALOG.report_pages:
            available+=int(profile.research.chapter(page)==stage)
        check(available>=2,"at least two local sources")
        for i in available:
            var ids:=profile.report_pool(mini(stage,5),stage)
            check(not ids.is_empty(),"no stall")
            for id in ids:
                check(profile.research.chapter(profile.CATALOG.report_pages[id])==stage and not profile.has_report(id),"no spoilers or repeats")
            var one:=ids[0]
            check(str(one) not in recent,"exclude recent")
            check(profile.keep_report(one) and not profile.keep_report(one),"file once")
            recent.insert(0,str(one))
            if recent.size()>3:
                recent.resize(3)
            profile.runs.recent=",".join(recent)
        check(not profile.report_pool(stage,stage).is_empty(),"repeat after local exhaustion")
    var copy:=Growth.new()
    var snapshot: Dictionary=JSON.parse_string(JSON.stringify(profile.snapshot()))
    check(copy.restore(snapshot) and copy.has_report(0) and copy.has_report(17),"received reports saved")
    snapshot.runs.witnesses=1<<total
    check(not copy.restore(snapshot),"reject unknown report")
    snapshot.runs.erase("witnesses")
    check(copy.restore(snapshot) and not copy.has_report(0),"old saves stay open")


func slip(key_id: String, letter: bool) -> void:
    sheet.page=sheet.FILES.page(key_id)
    sheet._show_review(false)
    if letter and city.state.has_report(city.state.CATALOG.report_pages.find(key_id)):
        await tap(KEY_F)
        check(insert.visible and insert.dialogue().is_empty(),"ordinary testimony first")
    if seen==0:
        preferences.change("motion",1,false)
    await tap(KEY_F)
    if seen==0:
        check(insert.position.is_equal_approx(insert._arrival) and insert.modulate.a==1.
                and insert.get_node("Strike").scale.x==1.,"open a clipping without motion")
        preferences.change("motion",0,false)
    await frames(21)
    check(insert.visible and not sheet.spread.review.get_node("Effect").visible,"enclosure opens")
    # The exported instance must stay on the right page, even with its paper tilt.
    var review: Control=sheet.spread.review
    var right:=Rect2(review.size.x/2.0,0.0,review.size.x/2.0,review.size.y)
    var paper: Control=insert.get_node("Page")
    var local: Transform2D=insert.get_transform()*paper.get_transform()
    for corner in [Vector2.ZERO,Vector2(paper.size.x,0.0),paper.size,Vector2(0.0,paper.size.y)]:
        check(right.has_point(local*corner),key_id+" on right page "+str(local*corner))
    for name in ["Title","Quote","Source","Detail","Tag","File"]:
        var label: Label=insert.get_node(name)
        var rows:=label.get_line_count()
        var height:=label.get_line_height()*rows+(rows-1)*label.get_theme_constant("line_spacing")
        check(height<=label.size.y+1 and label.get_visible_line_count()==rows,"fits "+key_id+" "+name)
    if letter:
        messages+=1
        check(not insert.dialogue().is_empty(),"related conversation")
        if messages<3:
            check(not "밀로" in insert.dialogue(),"name withheld")
        await snap("margin_red_"+str(messages))
        await tap(KEY_V)
        check(city.mode==city.Mode.TALK,"optional response")
        for i in 9:
            if city.mode!=city.Mode.TALK:
                break
            await tap()
        check(sheet.visible and not insert.visible and sheet.view==sheet.View.REVIEW,"back to original record")
    else:
        seen+=1
        check(insert.dialogue().is_empty(),"ordinary clipping is silent")
        if key_id in ["hat","iron","replace","consent"]:
            await snap("margin_"+key_id)
        await tap(KEY_ESCAPE)
    check(not insert.visible and sheet.spread.review.get_node("Effect").visible,"original controls restored")
    await tap()


func play() -> void:
    file="user://enclosures_%d_%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
    pool()
    preferences=preload("res://interface/front/preferences.gd").new()
    preferences.use_window=false
    preferences.storage=file+".preferences"
    root.add_child(preferences)
    await station()
    var state=city.state
    sheet=city.growth.dossier
    insert=sheet.spread.insert
    var site=city.roofs.get_node("Records/time")
    state.research.prove("watch")
    state.research.prove("iron")
    city._visuals()
    check(site.available and not site.get_node("Echo").visible,"before letter")
    state.unlock_old(["ACH_COUNTER1"])
    city._visuals()
    check(site.get_node("Echo").visible,"vermilion reflection")
    # Standing on the far side of the paper still reaches it; the reach is not centred left of it.
    city.hero.global_position=Vector2(site.get_node("Paper").global_position.x+60.0,site.global_position.y-2.0)
    for i in 12:
        await physics_frame
    check(city.roofs.nearby(city.hero)==site,"far side of the paper reaches the record")
    await tap(KEY_N)
    sheet.page=sheet.FILES.page("hat")
    sheet._show_review(false)
    await tap(KEY_F)
    check(not insert.visible,"unread report absent")
    await tap()
    state.research.inherit_until(7)
    for i in state.CATALOG.report_pages.size():
        state.keep_report(i)
        await slip(state.CATALOG.report_pages[i],false)
    for i in insert.Archive.files.size():
        state.unlock_old(["ACH_COUNTER%d"%(i+1)])
        await slip(insert.Archive.files[i].related_page,true)
    await tap(KEY_ESCAPE)
    city._visuals()
    check(not site.get_node("Echo").visible,"no signal after proof")
    check(seen==18 and messages==3,"coverage")
    await unload()
    preferences.queue_free()
    await process_frame
    Slot.clear(file+".preferences")
    Slot.clear(file+".city")
    await drain_audio()
    print("Enclosures · 18 reports and 3 recovered letters · %d failures"%failures)
    quit(int(failures>0))
