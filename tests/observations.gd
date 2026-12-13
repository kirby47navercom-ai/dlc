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


func pointer(lab) -> void:
    var view=lab.study
    match lab.kind:
        "stamp":
            await click_at(Vector2(127,38))
            await click_at(tray._sample_center(2))
            check(view.parts[0]==1 and view.parts[1]==4,"oblique light and pin")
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
            check(view.running and view.parts[2]==1,"playback moves the film")
            await click_at(tray._film_at(1,4))
            check(view.parts[1]==4 and view.parts[2]==4 and not view.running,"pinning stops the two tracks")
    sheet.key(KEY_X)
    check(view.history.is_empty() or lab.kind=="stamp","undo pointer edit")


# 같은 해법을 마우스로 조작한다. 핀, 조각, 접시를 건드릴 때마다 실제 입력 경로를 거친다.
func point_solution(lab, moves:Array[Key]) -> void:
    var row:=0
    var frame:=0
    for code in moves:
        var dx:=int(code==KEY_D)-int(code==KEY_A)
        var dy:=int(code==KEY_S)-int(code==KEY_W)
        match lab.kind:
            "stamp":
                if dy:
                    await click_at(Vector2(295+dy*167,38))
                row=posmod(row+dx,6)
                if code==KEY_F: await click_at(tray._sample_center(row))
            "clock":
                row=posmod(row+dy,4)
                if not dy:
                    await click_at(tray._joint_row(row)+Vector2(97*dx,0))
                    row=posmod(row+dx,4)
            "spectrum":
                row=posmod(row+dy,2)
                if not dy:
                    var y:float=tray.gate_origin.y+(-103 if row==0 else 103)
                    var center:float=tray._gate(lab.study.parts[row]).x+(8-lab.study.travel(row))*.5*tray.gate_spacing
                    await click_at(Vector2(center+dx*55,y))
            "film":
                row=posmod(row+dy,2)
                frame=posmod(frame+dx,6)
                if dx: await click_at(tray.frame_origin+Vector2(frame*tray.frame_spacing,0))
                if code==KEY_F: await click_at(tray._film_at(row,frame))
            "balance":
                row=posmod(row+dy,lab.study.rows())
                if not dy:
                    await click_at(tray._rack(row))
                    await click_at(tray.fulcrum+Vector2(dx*tray.beam,109))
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
    if lab.kind!="spectrum":
        for tick in 110:
            if not tray.is_processing(): break
            await frames(1)
        check(not tray.is_processing(),"settled instrument "+tag)
    await snap("observe_"+tag)
    exercised+=1


func play() -> void:
    file="user://observation_%d_%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
    await station()
    city.state.research.inherit_until(3)
    sheet=city.growth.dossier
    tray=sheet.spread.gauge.get_node("Tray")
    await tap(KEY_N)
    sheet._unfold(sheet.View.LAB)
    await frames(28)
    for index in range(3,7):
        for page in sheet.FILES.files[index].pages:
            for step in page.instruments.size():
                await exercise(page,step)
    check(exercised==30,"30 advanced experiments")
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
