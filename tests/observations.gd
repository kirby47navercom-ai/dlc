extends "res://tests/automation.gd"
## 같은 수첩에서 수치 계측 → 현물 → 계측으로 오갈 때도 상태가 서로 섞이지 않아야 한다.
const Steps=preload("res://tests/observation_steps.gd")
var sheet
var tray
var exercised:=0


func readable(label:Label,topic:String) -> void:
    check(label.get_line_count()==label.get_visible_line_count(),topic+" hidden line "+label.text)
    var face:=label.get_theme_font("font")
    var px:=label.get_theme_font_size("font_size")
    for row in label.text.split("\n"):
        check(face.get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=label.size.x+1,topic+" oversized "+row)


func click_at(p:Vector2) -> void:
    var event:=InputEventMouseButton.new()
    event.position=tray.get_global_transform_with_canvas()*p
    event.button_index=MOUSE_BUTTON_LEFT
    event.pressed=true
    sheet.handle(event)
    await frames(1)


## Place the real bridge and gate positions on the printed route. Each
## feature must still land in its own hit target if the street is edited.
func canal_layout() -> void:
    var street: Node = load("res://city/streets/canal.tscn").instantiate()
    var paper=tray.insert
    var start: float=street.get_node("Points/switch0").position.x
    var end: float=street.get_node("Points/Archive").position.x
    var left: float=paper.center("Terminal1").x
    var right: float=paper.center("Vault").x
    var sites:=["Lost1","Lost2","Gate1","Lost3","Gate2"]
    var spots: Array[Rect2]=[]
    for i in sites.size():
        var object: Node2D=street.get_node("Paths/"+sites[i])
        var x:=remap(object.position.x,start,end,left,right)
        var slot: Rect2=paper.rect(paper.get_node("Site%d"%i))
        check(slot.has_point(Vector2(x,slot.get_center().y)), "canal map "+sites[i])
        check((object.get_meta("mode")=="bridge")==bool(paper.study.PLANKS&(1<<i)),"field layer "+sites[i])
        for other in spots: check(not other.intersects(slot),"separate canal marks")
        spots.append(slot)
    for i in 4:
        var station: Node2D=street.get_node("Points/switch%d"%i)
        var x:=remap(station.position.x,start,end,left,right)
        var box: Rect2=paper.rect(paper.get_node("Terminal%d"%(i+1)))
        check(box.has_point(Vector2(x,box.get_center().y)), "canal relay %d"%(i+1))
    street.free()


func pointer(lab) -> void:
    var view=lab.study
    if lab.page.id=="bridge":
        if lab.kind=="pipe":
            canal_layout()
            check(not view.solved() and view.parts[2]==0, "inspect both layers")
            await click_at(tray.insert.center("InkLayer"))
            await click_at(tray.insert.center("Site2"))
            check(view.parts[0]==1 and view.marked(2) and not view.solved(), "doors are not steps")
            sheet.key(KEY_X)
            check(not view.marked(2) and view.parts[0]==1, "undo preserves layer")
        else:
            check(view.rests()==2 and not view.solved(), "first blocked gate")
            check(sheet.spread.lab.get_node("Comment").text.begins_with("첫 번째 문"), "read where it stopped")
            await click_at(tray.insert.center("Terminal1"))
            check(sheet.spread.lab.get_node("Comment").text.begins_with("토비"), "Toby speaks up at the second stop")
            await click_at(tray.insert.center("Terminal3"))
            check(view.rests()==-1, "changing a relay calls the letter back")
            sheet.key(KEY_E)
            check(view.rests()==2, "no bridge skips the gate")
            await click_at(tray.insert.center("Terminal2"))
            check(view.stop()==5 and not view.solved(), "a correct route still has to carry the letter")
            sheet.key(KEY_E)
            check(view.rests()==5 and view.solved() and sheet.model==lab, "parcel arrives through both relays")
            sheet.key(KEY_X)
            check(view.rests()==-1 and not view.solved(), "undo calls the parcel back")
        return
    if lab.page.id=="strap":
        var stencil=tray.insert
        var old: Dictionary=lab.snapshot()
        var grab: Vector2=stencil.center("Leather")
        var source: Transform2D=tray.get_global_transform_with_canvas()
        await click_at(grab)
        for offset in [Vector2(20,10),Vector2(39,43)]:
            var motion:=InputEventMouseMotion.new()
            motion.button_mask=MOUSE_BUTTON_MASK_LEFT
            motion.position=source*(grab+offset)
            sheet.handle(motion)
            await frames(1)
        var up:=InputEventMouseButton.new()
        up.position=source*(grab+Vector2(39,43))
        up.button_index=MOUSE_BUTTON_LEFT
        sheet.handle(up)
        check(view.parts==PackedInt32Array([2,1,0]) and not lab.solved(),"pitch alone does not prove the nick")
        sheet.key(KEY_X)
        check(lab.snapshot()==old,"one pointer gesture is one edit")
        return
    if lab.page.id=="weight":
        if lab.kind=="balance":
            await click_at(tray.insert.center("Station2"))
            check(not view.parts[0] and view.focus==2,"nothing hangs before a guess")
            await click_at(tray.insert.slip(2,0).get_center())
            await click_at(tray.insert.center("Station2"))
            check(sheet.spread.lab.get_node("Comment").text.begins_with("8kg도"),"the weight answers a wrong guess")
            await click_at(tray.insert.center("Station2"))
            check(not lab.solved() and view.parts[0]==4,"repeat the same load without credit for a new test")
            sheet.key(KEY_S)
            check(view.predicted(2)==1,"a tested guess stays written")
            sheet.key(KEY_X)
            check(not view.parts[0] and view.predicted(2)==1,"undo the last test, keep the guess")
        else:
            await click_at(tray.insert.center("Line1"))
            await click_at(tray.insert.center("Push"))
            check(not lab.solved() and view.parts[0]==1,"pressure alone cannot rule out a jam")
            await click_at(tray.insert.center("Swap"))
            await click_at(tray.insert.center("Line0"))
            check(lab.solved(),"same load sticks in both tubes")
        return
    if lab.page.id=="trail":
        for i in [1,0,2,3]:
            await click_at(tray.insert.center("Piece%d"%i))
        check(not lab.solved() and not view.parts.has(4),"footprints do not point out of the drain")
        await click_at(tray.insert.center("Piece0"))
        check(view.parts==PackedInt32Array([1,2,3,4]),"remove a trace and close the gap")
        return
    if lab.page.id=="mold":
        var die=tray.insert
        await click_at(die.center("Print"))
        check(not die.get_node("Cast").visible and view.parts[4]==1,"a cool edge cannot yield the tracing")
        await click_at(die.center("Probe1"))
        await click_at(die.center("Print"))
        await click_at(die.center("Stop1"))
        check(die.get_node("Cast").visible and not lab.solved(),"offset alone ignores the direction of the impression")
        await click_at(die.center("Print"))
        check(lab.solved(),"mirror the die")
        sheet.key(KEY_X)
        check(not lab.solved(),"undo only the mirror")
        return
    if lab.page.id=="cool":
        var logbook=tray.insert
        await click_at(logbook.center("Strip2"))
        var in_hand: Dictionary=lab.snapshot()
        check(view.parts[4]==2 and not lab.solved(),"keep one strip in hand")
        await click_at(logbook.center("Strip0"))
        check(view.parts==PackedInt32Array([2,1,0,3,4]),"trade the two clock strips")
        sheet.key(KEY_X)
        check(lab.snapshot()==in_hand,"undo the exchange with one strip in hand")
        await click_at(logbook.center("Strip2"))
        check(view.parts[4]==4,"release a strip without a swap")
        return
    if lab.page.id=="replace":
        var scale=tray.insert
        await click_at(scale.center("Choice2"))
        await click_at(scale.center("Word1"))
        check(view.load_on(1)>view.load_on(2) and not lab.solved(),"overweight cannot pass the audit")
        await click_at(scale.center("Choice1"))
        await click_at(scale.center("Word0"))
        check(view.load_on(1)==view.load_on(2) and not lab.solved(),"size cannot substitute for mass")
        sheet.key(KEY_X)
        check(lab.solved(),"ledger field and both weights match")
        return
    if view.sample.face in ["patrol","treads"]:
        var film=tray.insert
        await click_at(film.center("Play"))
        check(view.running,"synchronize strips in motion")
        await click_at(film.column(0,1).get_center())
        check(not view.running and view.parts[0]==1,"pause on the picked frame")
        await click_at(film.column(1,4).get_center())
        check(not lab.solved() and view.feedback()!="","a near miss points back to the scene")
        sheet.key(KEY_X)
        check(view.parts[1]==6,"remove just the lower pin")
        return
    if lab.page.id=="rails":
        await click_at(tray.insert.center("Exit1"))
        await click_at(tray.insert.center("Lever"))
        check(view.parts[1]==0 and view.parts[3]==1 and not tray.insert.get_node("Slip").visible,"no paperwork without the cart track")
        await click_at(tray.insert.center("Exit2"))
        await click_at(tray.insert.center("Lever"))
        check(tray.insert.get_node("Slip").visible and not lab.solved(),"open a slip without solving")
        await click_at(tray.insert.column(2).get_center())
        check(view.parts[2]==4 and not lab.solved(),"the seal is the same")
        sheet.key(KEY_X)
        sheet.key(KEY_X)
        check(not tray.insert.get_node("Slip").visible and view.parts[0]==2,"undo the unfolding")
        return
    if lab.page.id=="tape" and lab.kind=="order":
        for i in [0,1,2,3]:
            await click_at(tray.insert.center("Piece%d"%i))
        check(not lab.solved() and not view.parts.has(4),"a full reel can be out of order")
        await click_at(tray.insert.center("Track1"))
        check(view.parts==PackedInt32Array([0,2,3,4]),"lift an earlier piece without losing the others")
        sheet.key(KEY_X)
        check(view.parts==PackedInt32Array([0,1,2,3]),"undo the gap")
        return
    if view.sample.face=="signal":
        var sound=tray.insert
        await click_at(sound.center("Play"))
        check(view.running,"play the recording")
        await click_at(sound.column(0,2).get_center())
        check(not view.running and not lab.solved() and view.parts[0]==2,"catch an early announcement")
        await click_at(sound.column(1,3).get_center())
        check(not lab.solved() and "이어진다" in view.feedback(),"reject a continuing voice")
        await click_at(sound.column(0,3).get_center())
        check(not lab.solved() and "출발 종" in view.feedback(),"a late ring is not its onset")
        await click_at(sound.column(1,2).get_center())
        check(lab.solved(),"cut and bell")
        sheet.key(KEY_X)
        check(not lab.solved() and view.parts[1]==3,"one click on a different frame is one edit")
        return
    if view.sample.face=="circuit":
        var circuit=tray.insert
        var meter: Sprite2D=circuit.get_node("Rail1/Gauge")
        var last_angle: int=circuit.zero_frame
        for slot in [0,1,2]:
            await click_at(circuit.socket(1,slot))
            await frames(20)
            check(meter.frame<last_angle,"the needle rises without wrapping to an empty dial")
            last_angle=meter.frame
        check(last_angle==circuit.full_frame and not lab.solved(),"overloaded eye is not a backup")
        for n in 3: await tap(KEY_X)
        await click_at(circuit.socket(2,2))
        await click_at(circuit.socket(1,0))
        check(view.load_on(1)==view.load_on(2) and not lab.solved(),"power needs all three plugs even if the needles match")
        await click_at(circuit.center("Plug0"))
        check(view.parts[0]==2 and not lab.solved(),"cycle a connected load")
        await click_at(circuit.center("Plug0"))
        check(view.parts[0]==0,"unplug a routed load")
        await tap(KEY_X)
        check(view.parts[0]==2,"undo the disconnect")
        await click_at(circuit.socket(1,1))
        await frames(20)
        check(lab.solved() and circuit.get_node("Rail1/Gauge").frame==circuit.get_node("Rail2/Gauge").frame,"equal draw at the two full backups")
        var prior := {"sample":"balance","step":1,"values":[2,1,0],"paused":true,"plate":0,"focus":2}
        check(lab.resume(prior) and not lab.solved(),"resume an old balance in the switchboard")
        lab.adjust(0,1)
        check(lab.solved(),"the third plug completes an old arrangement")
        return
    if view.sample.kind=="sextant":
        var scope=tray.insert
        await click_at(scope.notch(0,1))
        await click_at(scope.pivot(0))
        await click_at(scope.notch(1,2))
        await click_at(scope.pivot(1))
        check(not lab.solved() and view.parts[2]==3,"locked arms still need to follow both beams")
        await click_at(scope.notch(1,4))
        check(not lab.solved() and view.parts[2]==1,"pivoting the dome arm keeps the vent locked")
        await click_at(scope.pivot(1))
        check(lab.solved(),"compare both rays after fixing the second lock")
        await tap(KEY_X)
        check(not lab.solved() and view.parts[2]==1,"undo only the dome lock")
        return
    if view.sample.face=="handoff":
        var panel=tray.insert
        var slip=panel.get_node("Waybill")
        check(slip.scene_file_path=="res://casework/views/Transfer.tscn","one slip from station to canal")
        check(panel.get_node("Readout").text!="10:21","no time before the film is pinned")
        await click_at(panel.center("Shot2"))
        await click_at(panel.line(0).get_center())
        check(not lab.solved() and panel.get_node("Readout").text!="10:21","the bag grab is too early")
        await click_at(panel.line(1).get_center())
        await click_at(panel.center("Shot4"))
        check(not lab.solved() and panel.get_node("Readout").text=="10:21","the second hand adds freight later")
        await click_at(panel.line(0).get_center())
        var frame: int=view.parts[2]
        await tap(KEY_D)
        check(view.focus==view.FILM and view.parts[2]==(frame+1)%6,"A and D always turn the film")
        await tap(KEY_X)
        check(lab.solved() and view.parts[0]==2 and view.parts[1]==4,"match the same minute in two places")
        check(panel.get_node("Readout").text==slip.get_node("FirstTime").text and
                slip.get_node("SecondTime").text=="10:27","two departure records")
        await click_at(panel.center("Play"))
        await frames(70)
        check(view.running and view.focus==view.FILM and lab.solved(),"replaying preserves both pins")
        await tap(KEY_X)
        check(not view.running and not lab.solved() and view.slip()==1,"undo changes only the last pin")
        return
    if view.sample.face=="drum":
        var press=tray.insert
        await click_at(press.center("Prev"))
        check(view.parts[2]==5,"step back through the paper feed")
        await click_at(press.center("Next"))
        await click_at(press.center("Speed"))
        check(view.parts[2]==0 and view.focus==1,"slow press")
        await click_at(press.center("Play"))
        for tick in 240:
            if view.parts[2]!=0: break
            await frames(1)
        check(view.running and view.parts[2]==1,"slow drum advances")
        await click_at(press.center("Clamp"))
        check(not view.running and not lab.solved() and view.parts[0]==1,"an early proof misses words")
        await click_at(press.center("Next"))
        check(view.parts[0]==1 and not lab.solved(),"moving the roller alone never replaces the proof")
        await click_at(press.center("Clamp"))
        check(lab.solved() and press.get_node("Proof/Sort2").text=="수로로 탈출","full proof on paper")
        sheet.key(KEY_F)
        sheet.key(KEY_X)
        check(view.parts[0]==1 and not lab.solved(),"undo restores the earlier incomplete press proof")
        return
    if view.sample.kind=="stencil":
        var stencil=tray.insert
        await click_at(stencil.center("Down"))
        await click_at(stencil.center("Handle"))
        check(view.mask_print()==38 and view.parts[2]==1 and not lab.solved(),"weather-only stamp fails")
        await click_at(stencil.center("Second"))
        check(view.parts[2]==0 and not lab.solved(),"switching the plate requires a fresh impression")
        await click_at(stencil.center("Handle"))
        check(view.mask_print()==25 and view.parts[2]==1 and lab.solved(),"recreate the double impressions")
        sheet.key(KEY_F)
        sheet.key(KEY_X)
        check(not lab.solved(),"undo restores the blank proof")
        return
    match view.sample.kind:
        "magnet":
            var cap=tray.insert
            check(not sheet.spread.lab.get_node("Frame/Compare").visible and sheet.spread.lab.get_node("Frame/Second").texture!=lab.page.other,"no plate before discovery")
            await click_at(cap.center("Tab1"))
            check(view.parts[0]==1 and not lab.solved() and "장식" in view.feedback(),"badge reflects light only")
            await click_at(cap.center("Spot2"))
            check(lab.solved(),"locate the lift")
            sheet.key(KEY_X)
            check(not lab.solved() and view.focus==1,"unprobe the brim")
        "lamps":
            await click_at(tray.insert.stop(1,0))
            check(view.parts[1]==0 and not lab.solved() and "가운데" in view.feedback(),"beams overlap off the stain")
        "address":
            await click_at(tray.insert.center("Record2"))
            check(not lab.solved() and "화물 분류" in view.feedback(),"classification is not a destination")
            await click_at(tray.insert.center("Loupe")+Vector2(0,5))
            check(view.focus==2,"clicking the lens does not select the covered row")
        "joints":
            await click_at(tray.insert.center("Joint1"))
            check(view.pressure()==0 and not lab.solved(),"main line closed")
        "pulse":
            await click_at(tray.insert.center("Terminal1"))
            check(view.parts[1]==0 and not lab.solved(),"cannot answer before the switch")
            await click_at(tray.insert.center("Capsule"))
            check(not lab.solved(),"must explicitly choose a terminal")
            await click_at(tray.insert.center("Terminal0"))
            check(not lab.solved() and view.parts[1]==1,"interrupted stamp lead")
            sheet.key(KEY_X)
        "watch":
            var face = tray.get_node("Pocket/Case/Dial")
            var left = sheet.spread.lab.get_node("Frame/First/Watch")
            check(left.visible and left.scene_file_path==face.scene_file_path and face.has_node("Crack"),"one watch face on both pages")
            check(is_equal_approx(face.get_node("Long").rotation_degrees,120.0) and is_equal_approx(face.get_node("Short").rotation_degrees,-50.0),"10:20 on the face")
            await snap("watch_dial")
            await click_at(tray.get_node("Pocket/Case").position)
            await frames(24)
            check(view.parts[2]==1 and tray.get_node("Pocket/Case/Spring").visible,"reveal the wound spring")
            await snap("watch_back")
        "stamp":
            sheet.key(KEY_F)
            check(view.parts[1]==1 and view.parts[2]==1,"first press selects a sample "+lab.page.id)
            sheet.key(KEY_F)
            check(view.parts[1]==0,"second press clears it "+lab.page.id)
            sheet.key(KEY_X)
            sheet.key(KEY_X)
            check(view.parts[2]==0,"undo also restores lighting "+lab.page.id)
            await click_at(Vector2(127,38))
            if view.sample.face=="side_light":
                for i in 6:
                    check((view.sample.marks[i]==4)==((view.sample.rule[0]&(1<<i))!=0),"double strokes under every covered record "+view.sample.labels[i])
            if tray.insert:
                await click_at(tray.insert.rect(tray.insert.item(2)).get_center())
            else:
                await click_at(tray._sample_center(2))
            check(view.parts[0]==1 and view.parts[1]==4,"oblique light and pin")
            if view.sample.face=="punch":
                var sample: Resource = view.sample
                var photo: TextureRect = sheet.spread.lab.get_node("Frame/Second")
                check(sample.specimens.size()==6 and photo.texture==sample.specimens[2],"inspect the timetable, no fixed answer")
                for i in 6:
                    sheet.key(KEY_D)
                    check(photo.texture==sample.specimens[view.focus],"the specimen follows the cursor")
                check(photo.texture==sample.specimens[2],"cycled through every specimen")
        "spectrum":
            await click_at(Vector2(551,93))
            check(view.parts[0]==1,"slide the top mask")
        "clock":
            await click_at(tray._joint_row(2))
            check(view.parts[2]==6,"turn the third piece")
        "balance":
            await click_at(tray._rack(1))
            await click_at(tray.fulcrum+Vector2(130,30))
            check(view.parts[1]==2,"pick up and put down a specimen")
        "film":
            await click_at(tray.frame_origin+Vector2(-54,0))
            check(view.parts[2]==5,"previous from the first frame")
            await click_at(tray.frame_origin+Vector2(5*tray.frame_spacing+53,0))
            check(view.parts[2]==0,"next from the last frame")
            sheet.key(KEY_X)
            sheet.key(KEY_X)
            await tap(KEY_R)
            for tick in 110:
                if view.parts[2]!=0: break
                await frames(1)
            var reverse_cut: bool = view.sample.face=="cut"
            check(view.running and view.parts[2]==(5 if reverse_cut else 1),"playback follows the film direction")
            await click_at(tray._film_at(1,4))
            check(view.parts[1]==4 and view.parts[2]==(3 if reverse_cut else 4) and not view.running,"pinning stops the two tracks")
    sheet.key(KEY_X)
    check(view.history.is_empty() or lab.kind=="stamp","undo pointer edit")


func point_solution(lab, moves:Array[Key]) -> void:
    await Steps.point(lab, tray, moves, click_at)
    check(lab.solved(),"mouse solution "+lab.page.id+" "+lab.kind)
    check(lab.snapshot()==sheet.data.work[lab.page.id],"mouse journal "+lab.page.id)


func exercise(page:Resource,i:int) -> void:
    var lab=sheet.Lab.new()
    lab.configure(page,i)
    if not lab.study: return
    var tag:String=page.id+"_"+lab.kind
    sheet.page=page
    sheet.model=lab
    sheet.tips=0
    sheet.spread.experiment(lab,0)
    check(tray.visible and tray.instrument==lab.study,"tray "+tag)
    await frames(2)
    await tap()
    check(sheet.model==lab and not sheet.data.proved(page.id),"reject blank "+tag)
    check(sheet.spread.lab.get_node("Comment").text!="","wrong answer without losing work")
    for n in 3:
        sheet.key(KEY_H)
        await frames(1)
        for field in ["Question","Count","Frame/Caption","Heading","Memo","Rule","Comment"]:
            readable(sheet.spread.lab.get_node(field),tag)
    await pointer(lab)
    lab.configure(page,i)
    sheet.spread.experiment(lab,0)
    var moves:=Steps.keys(lab)
    await point_solution(lab,moves)
    lab.configure(page,i)
    sheet.spread.experiment(lab,0)
    for j in moves.size():
        await tap(moves[j])
        if j==floori(moves.size()*.5):
            var memory:Dictionary=lab.snapshot()
            check(memory==sheet.data.work[page.id],"journal autosave "+tag)
            sheet._laboratory(true)
            lab=sheet.model
            check(memory==lab.snapshot(),"reopen "+tag)
    check(lab.solved(),"solve "+tag)
    await frames(14)
    if lab.study.sample.kind!="spectrum":
        for tick in 110:
            if not tray.is_processing(): break
            await frames(1)
        check(not tray.is_processing(),"settled instrument "+tag)
    await snap("observe_"+tag)
    exercised+=1


func play() -> void:
    file="user://observation_%d_%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
    await station()
    city.state.research.inherit_until(1)
    sheet=city.growth.dossier
    tray=sheet.spread.gauge.get_node("Tray")
    await tap(KEY_N)
    sheet.spread.contents(1,0)
    var exhibit = sheet.spread.index.get_node("Exhibit/Evidence/Watch")
    var miniature = sheet.spread.index.get_node("List/Slot0/Draw/Watch")
    check(not exhibit.visible and not miniature.visible,"recover watch before seeing its hands")
    city.record.mark("1:a")
    sheet.spread.contents(1,0)
    check(exhibit.visible and miniature.visible,"the found watch appears at both scales")
    sheet.spread.contents(1,6)
    check(not exhibit.visible,"no watch over the hypothesis stamp")
    sheet.spread.contents(2,0)
    check(not miniature.visible,"other cases do not keep the watch")
    sheet._unfold(sheet.View.LAB)
    await frames(28)
    # A station save inherits the alley. Exercise those plates under a new
    # journal first, then restore the original station journal.
    var journal=sheet.data
    sheet.data=preload("res://casework/progress.gd").new()
    for index in 7:
        if index==1: sheet.data=journal
        for page in sheet.FILES.files[index].pages:
            for step in page.instruments.size():
                await exercise(page,step)
    check(exercised==46,"46 physical experiments")
    for slug in ["hat","ink","tube","tape","watch","time"]:
        sheet.page=sheet.FILES.page(slug)
        for slot in sheet.page.instruments.size():
            var prior=sheet.Lab.new()
            prior.configure(sheet.page,slot,true)
            prior.adjust(1,0)
            sheet.data.work[slug]=prior.snapshot()
            sheet._laboratory(true)
            check(not tray.visible and not sheet.model.study and sheet.model.snapshot()==prior.snapshot(),"keep old work %s %d"%[slug,slot])
    sheet.page=sheet.FILES.page("ledger")
    var old_study := {"sample":"spectrum","step":1,"values":[1,3,1],"paused":true,"plate":0,"focus":1}
    sheet.data.work.ledger=old_study
    sheet._laboratory(true)
    check(tray.visible and tray.insert==null and sheet.model.snapshot()==old_study and
            sheet.model.solved(),"resume and finish the saved ledger plates")
    sheet.page=sheet.FILES.page("sun")
    var old_lens := {"sample":"spectrum","step":1,"values":[2,3,3],"paused":true,"plate":0,"focus":1}
    sheet.data.work.sun=old_lens
    sheet._laboratory(true)
    check(tray.visible and tray.insert==null and sheet.model.snapshot()==old_lens and
            sheet.model.solved(),"resume and finish the saved sky plates")
    sheet.page=sheet.FILES.page("loop")
    var legacy=sheet.Lab.new()
    legacy.configure(sheet.page,0,true)
    legacy.adjust(1,0)
    sheet.data.work.loop=legacy.snapshot()
    sheet._laboratory(true)
    check(not tray.visible and not sheet.model.study and sheet.model.values==legacy.values,"old film intact")
    await tap(KEY_R)
    check(sheet.model.paused,"old film controls")
    await tap(KEY_ESCAPE)
    await tap(KEY_ESCAPE)
    check(not tray.visible and not tray.is_processing(),"no running instrument after close")
    await unload()
    Slot.clear(file+".city")
    await drain_audio()
    print("Observations · %d experiments, pointer, pause and resume · %d failures"%[exercised,failures])
    quit(int(failures>0))
