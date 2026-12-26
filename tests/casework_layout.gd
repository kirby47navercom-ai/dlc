extends "res://tests/automation.gd"
## 이 테스트는 진척을 건너뛰어 9종의 실험과 기록, 결론의 배치를 살핀다.
const Paragraph = preload("res://interface/press/paragraph.gd")
const Mouse := preload("res://tests/pointer_input.gd")
var screen


func drag_gauge(start: Vector2, offset: Vector2) -> void:
    var xf: Transform2D = screen.spread.gauge.get_global_transform_with_canvas()
    var down := InputEventMouseButton.new()
    down.position = xf * start
    down.pressed = true
    down.button_index = MOUSE_BUTTON_LEFT
    root.push_input(down, true)
    await frames(2)
    for i in range(1,9):
        var move := InputEventMouseMotion.new()
        move.position = xf * (start + offset * (i/8.0))
        move.relative = offset/8.0
        move.button_mask = MOUSE_BUTTON_MASK_LEFT
        root.push_input(move, true)
        await frames(1)
    var up := InputEventMouseButton.new()
    up.position = xf * (start + offset)
    up.button_index = MOUSE_BUTTON_LEFT
    root.push_input(up, true)
    await frames(3)


func check_pointer() -> void:
    var lab = screen.model
    var gauge: Control = screen.spread.gauge
    var xf := gauge.get_global_transform_with_canvas()
    var row_height := gauge.size.y / 4.0
    var base: PackedInt32Array = lab.values.duplicate()
    if lab.study:
        return
    if lab.network:
        var board = lab.network
        var before: PackedInt32Array = board.rotations.duplicate()
        for i in board.rotations.size():
            if i == lab.focus or board.period(i) <= 1:
                continue
            var cell := Vector2(board.cell(i)) + Vector2(0.5,0.5)
            await Mouse.send(self, xf * (gauge._start() + cell * gauge._unit()), MOUSE_BUTTON_WHEEL_DOWN)
            check(lab.focus == i and board.rotations[i] != before[i], "wheel rotates the pointed " + lab.kind)
            await tap(KEY_X)
            check(board.rotations == before, "undo the wheel action")
            return
        check(false, "rotating network fixture")
    elif lab.kind == "overlay":
        var delta := Vector2(3 if base[0]<5 else -3, 2 if base[1]<5 else -2)
        await drag_gauge(gauge.size/2.0, delta * gauge.sheet_spacing)
        check(lab.values != base and lab.history.size() == 1, "a diagonal drag is one edit")
        await tap(KEY_X)
        check(lab.values == base and lab.history.is_empty(), "restore both axes at once")
        await Mouse.send(self, Vector2(202,400), MOUSE_BUTTON_WHEEL_DOWN)
        check(lab.values == base, "the left-hand notes do not turn the plate")
        await Mouse.send(self, Vector2(202,400), MOUSE_BUTTON_RIGHT)
        check(lab.values == base and screen.view == screen.View.INDEX, "back leaves the plate intact")
    elif lab.kind == "order":
        var grip := Vector2(518, row_height*0.5)
        await drag_gauge(grip, Vector2(0, row_height*3))
        check(lab.focus == 3 and lab.values == PackedInt32Array([base[1],base[2],base[3],base[0]]),
                "drag first strip to the end without scrambling the others")
        await tap(KEY_X)
        check(lab.values == base and lab.focus == 0, "undo the whole move")
        await drag_gauge(grip, Vector2(0, gauge.size.y))
        check(lab.values == base and not screen._drag.is_finite(), "release outside cancels reordering")
    else:
        await Mouse.send(self, xf * Vector2(87, row_height*2.5))
        check(lab.values == base and lab.focus == 2, "row label selects without changing " + lab.kind)
        await Mouse.send(self, xf * Vector2(gauge.row_arrows.y, row_height*2.5))
        check(lab.values[2] == posmod(base[2]+1,lab.period), "printed right arrow edits one step")
        await tap(KEY_X)
        check(lab.values == base, "undo row edit")


func drag_layers() -> void:
    screen.page=screen.FILES.page("punch")
    # Older saves may still have the two-layer overlay on the workbench.
    var archived=screen.Lab.new()
    archived.configure(screen.page,0,true,screen.page.route_for(0))
    screen.data.work[screen.page.id]=archived.snapshot()
    screen._laboratory(true)
    await frames(24)
    var lab=screen.model
    var target: Control=screen.spread.gauge
    var press := InputEventMouseButton.new()
    press.button_index=MOUSE_BUTTON_LEFT
    press.pressed=true
    press.position=target.get_global_transform_with_canvas()*(target.size*.5)
    var drag := InputEventMouseMotion.new()
    drag.position=press.position+Vector2(21,0)
    drag.button_mask=MOUSE_BUTTON_MASK_LEFT
    var first: int=lab.values[0]
    screen.handle(press)
    screen.handle(drag)
    check(lab.values[0]==first+1,"drag the active sheet")
    drag.button_mask=0
    drag.position+=Vector2(0,42)
    var held: PackedInt32Array=lab.values.duplicate()
    screen.handle(drag)
    check(lab.values==held and not screen._drag.is_finite(),"outside release cannot drag the sheet")
    for i in 3:
        lab.values[i]=lab.reference[i]
    screen.handle(press)
    screen.key(KEY_E)
    held=lab.values.duplicate()
    drag.button_mask=MOUSE_BUTTON_MASK_LEFT
    drag.position=press.position+Vector2(-168,168)
    screen.handle(drag)
    check(lab.plate==1 and lab.values==held and not screen._drag.is_finite(),
            "the next layer needs its own drag")
    screen.release_drag()


func play() -> void:
    file = "user://layout_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
    await station()
    screen = city.growth.dossier
    await tap(KEY_N)
    await frames(28)
    check(screen.visible and screen.view==0 and not actor.can_move,"N opens notebook")
    for sheet in ["Experiment","Review","Board","Reason","Revision"]:
        check(not screen.spread.has_node(sheet), "the index does not create " + sheet)
    await snap("lab_index")
    for district in [2,3,6]:
        var item: Resource = screen.FILES.files[district]
        screen.spread.contents(district,0)
        check(not screen.data.proved(item.title_proof) and screen.spread.get_node("Index/Title").text==item.title_before and
                city.story.get_child(district).case_title(screen.data)==item.title_before,
                "arrival and index preserve the mystery "+str(district))
    screen.spread.contents(screen.ch,screen.choice)
    await tap(KEY_D)
    await frames(11)
    await snap("lab_turn")
    await frames(22)
    await tap(KEY_A)
    await frames(24)
    check(not screen.spread.has_node("Experiment") and not screen.spread.has_node("Review"),
            "browsing districts leaves the device and review pages closed")
    var seen := {}
    for chapter in screen.FILES.files:
        for page in chapter.pages:
            for i in page.instruments.size():
                var kind: String = page.instruments[i]
                if kind in seen:
                    continue
                seen[kind] = true
                screen.page=page
                screen.model=screen.Lab.new()
                screen.model.configure(page,i)
                screen.tips=0
                screen._unfold(screen.View.LAB)
                screen.spread.experiment(screen.model,0)
                await frames(32)
                await snap("lab_"+kind)
                await tap(KEY_H)
                await frames(4)
                if kind in ["overlay","film","order","mirror"]:
                    await snap("lab_tip_"+kind)
                check(screen.tips==1,kind+" first hint")
                for h in (2 if screen.model.study else 3):
                    await tap(KEY_H)
                check(screen.tips==0,kind+" hint cycle")
                check(screen.visible and screen.spread.lab.visible,kind)
                await check_pointer()
    check(seen.size()==9,"all experiments")
    await drag_layers()
    screen.model=null
    screen.board=screen.Board.new()
    screen.board.configure(screen.FILES.files[1])
    for i in 4:
        screen.board.anchor(i)
        screen.board.connect_to(screen.board.findings.find(screen.board.claims[i]))
    screen.board.anchor(4)
    screen._unfold(screen.View.BOARD)
    screen.spread.theory(screen.board)
    await frames(36)
    await snap("lab_board")
    screen.board=null
    var reasons := 0
    for folder in screen.FILES.files:
        for record in folder.pages:
            if record.observation.is_empty():
                continue
            screen.page=record
            screen.argument=screen.Argument.new()
            screen.argument.prepare(record,{})
            if reasons==0:
                screen._unfold(screen.View.INDEX)
                screen.spread.contents(0,0,true)
                screen._unfold(screen.View.REASON)
                screen.spread.interpret(screen.argument,true)
                await frames(1)
                screen._unfold(screen.View.INDEX)
                screen.spread.contents(0,0,true)
                screen._unfold(screen.View.REASON)
                for card in ["Index/Exhibit/Evidence","Reason/Source"]:
                    var photo: Control=screen.spread.get_node(card)
                    check(is_zero_approx(photo.rotation) and is_equal_approx(photo.modulate.a,1.),
                            "rapid turns never strand a half-faded card: "+card)
            screen._unfold(screen.View.REASON)
            screen.spread.interpret(screen.argument)
            await frames(2)
            reasons+=1
            if record.id == "ink":
                await frames(24)
                for slot in [0,1]:
                    screen.argument.prepare(record,{})
                    screen.spread.interpret(screen.argument)
                    await Mouse.hit(screen.spread.reason.get_node("Claim%d" % slot))
                    check(screen.view == screen.View.REASON and screen.argument.row == slot and screen.argument.warning.is_empty(),
                        "first click chooses only the indicated interpretation")
                await Mouse.hit(screen.spread.reason.get_node("Claim0"))
                check(screen.argument.row == 0, "change interpretation with a single click")
            if record.id == "boots":
                var source := screen.spread.get_node("Reason/Source") as Control
                var slip := source.get_node("Transfer") as Control
                for i in screen.argument.proofs.size():
                    screen.argument.selected = i
                    screen.spread.interpret(screen.argument)
                    await frames(2)
                    var waybill: bool = screen.argument.proofs[i] == "rails"
                    check(slip.visible == waybill, "waybill only for Track 2")
                    for part in ["Exhibit","Fact","Title"]:
                        check(source.get_node(part).visible != waybill,"no double printing on "+part)
                    if waybill:
                        check(slip.get_node("FirstTime").text == "10:21" and slip.get_node("SecondTime").text == "10:27", "loads six minutes apart")
                        check(slip.get_node("FirstLoad").get_theme_font("font") != slip.get_node("SecondLoad").get_theme_font("font"),"two distinct writers")
                        check(slip.get_node("FirstSeal").texture == slip.get_node("SecondSeal").texture,"single issuing authority")
                        await frames(24)
                        await snap("lab_handoff")
            if record.id in ["weight","punch","toby","reverse"]:
                await frames(27)
                await snap("lab_argument_"+record.id)
                if record.id=="punch":
                    screen.argument.warning=record.contradiction
                    screen.spread.interpret(screen.argument)
                    await frames(8)
                    await snap("lab_reject")
            for lane in ["Observed","Source/Fact","Claim0/Words","Claim1/Words","Remark","Question"]:
                var line: Label=screen.spread.reason.get_node(lane)
                check(line.get_visible_line_count()==line.get_line_count(),"clipped "+record.id+" "+lane)
            if record.follow_up:
                if record.id=="order":
                    check(not screen.spread.reason.get_node("Authority").visible,"a correction needs the press record")
                check(screen.argument.next_question(),"open follow-up "+record.id)
                screen.spread.interpret(screen.argument)
                await frames(2)
                reasons+=1
                if record.id=="order":
                    var stamp: TextureRect=screen.spread.reason.get_node("Authority")
                    var paper: Control=screen.spread.reason.get_node("Source/Transfer")
                    screen.argument.row=screen.argument.correct
                    for i in screen.argument.proofs.size():
                        screen.argument.selected=i
                        screen.spread.interpret(screen.argument)
                        await frames(2)
                        var station_slip: bool=screen.argument.proofs[i]=="rails"
                        check(stamp.visible and paper.visible==station_slip,"only the original slip bears both matching seals")
                        check(screen.argument.valid()==station_slip,"picking the matching seals proves common authority")
                        if station_slip:
                            check(stamp.texture==paper.get_node("FirstSeal").texture and
                                    stamp.texture==paper.get_node("SecondSeal").texture,"one seal on all three impressions")
                    screen.argument.selected=screen.argument.proofs.find("rails")
                    screen.argument.warning=''
                    screen.spread.interpret(screen.argument)
                    await frames(20)
                for lane in ["Title","Observed","Source/Fact","Claim0/Words","Claim1/Words","Remark","Question"]:
                    var line: Label=screen.spread.reason.get_node(lane)
                    check(line.get_visible_line_count()==line.get_line_count(),"clipped second question "+record.id+" "+lane)
    check(reasons==25,"all key decisions")
    # Hangul may wrap between syllables, so index notes keep their own word breaks.
    screen._unfold(screen.View.INDEX)
    for ch in screen.FILES.files.size():
        for i in 7:
            screen.spread.contents(ch,i)
            await frames(1)
            for lane in ["Note","Question"]:
                var line: Label=screen.spread.get_node("Index/"+lane)
                check(line.get_line_count()==line.text.count("\n")+1,"word split %d/%d %s: %s" % [ch,i,lane,line.text])
            if i<6:
                var entry: Resource=screen.FILES.files[ch].pages[i]
                if not screen.data.proved(entry.id):
                    var question: Label=screen.spread.get_node("Index/Question")
                    var prompt: String = entry.question
                    if screen.registry.room_locked(entry):
                        if entry.id == "cups":
                            prompt = "다락의 계산서가 가리키는 찻상은 어디에 있을까?"
                        else:
                            check(entry.id in ["replace","punch","paper","consent"] and screen.registry.zone != ch,
                                    "only on-site inspections require returning to the district " + entry.id)
                            check(screen.registry.room_tip(entry) == screen.registry.site_tip(ch),
                                    "point back to the right field instead of revealing a result " + entry.id)
                    check(question.text==Paragraph.balance(question,prompt),"no early answer "+entry.id)
    screen.data.inherit_until(7)
    for ch in screen.FILES.files.size():
        for i in 6:
            var entry: Resource=screen.FILES.files[ch].pages[i]
            screen.spread.contents(ch,i)
            await frames(1)
            var question: Label=screen.spread.get_node("Index/Question")
            var note: Label=screen.spread.get_node("Index/Note")
            check(question.text==Paragraph.balance(question,entry.brief if entry.brief else entry.finding),"short finding "+entry.id)
            check(note.text==Paragraph.balance(note,entry.ability),"restored use "+entry.id)
            for line in [question,note]:
                check(line.get_line_count()==line.text.count("\n")+1 and line.get_visible_line_count()==line.get_line_count(),"clipped recap "+entry.id)
            if entry.id in ["watch","wing"]:
                await frames(15)
                await snap("lab_recap_"+entry.id)
    screen._unfold(screen.View.LAB)
    for chapter in screen.FILES.files:
        for page in chapter.pages:
            for i in page.instruments.size():
                var model = screen.Lab.new()
                model.configure(page,i)
                screen.spread.experiment(model,0)
                for lane in ["Memo","Rule","Question"]:
                    var line: Label=screen.spread.get_node("Experiment/"+lane)
                    check(line.get_line_count()==line.text.count("\n")+1,"word split %s %s: %s" % [page.id,lane,line.text])
    screen.page=screen.FILES.page("order")
    screen._show_review(false)
    await frames(30)
    var card := screen.spread.get_node("Review/Card") as Control
    check(card.get_node("Signed").visible and card.get_node("Signed/Seal").texture == card.get_node("Transfer/FirstSeal").texture, "the same seal on Werner's order")
    await snap("lab_approval")
    screen.page=screen.FILES.page("weight")
    screen._show_review(true)
    check(not card.get_node("Signed").visible and not card.get_node("Transfer").visible,"no stale order in a different case")
    await frames(35)
    await snap("lab_review")
    await tap(KEY_ESCAPE)
    check(not screen.visible and city.hero.can_move,"Esc restores field")
    await unload()
    await drain_audio()
    print("Notebook · %d instruments, page flip, findings, hypothesis and restored ability · %d failures" % [seen.size(),failures])
    quit(1 if failures else 0)
