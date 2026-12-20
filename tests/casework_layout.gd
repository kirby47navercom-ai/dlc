extends "res://tests/automation.gd"
## 이 테스트는 진척을 건너뛰어 9종의 실험과 기록, 결론의 배치를 살핀다.
const Paragraph = preload("res://interface/press/paragraph.gd")
var screen


func drag_layers() -> void:
    screen.page=screen.FILES.page("punch")
    screen._laboratory(false)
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
                screen._unfold(screen.View.LAB)
                screen.spread.experiment(screen.model,0)
                await frames(32)
                await snap("lab_"+kind)
                await tap(KEY_H)
                await frames(4)
                if kind in ["overlay","film","order","mirror"]:
                    await snap("lab_tip_"+kind)
                check(screen.visible and screen.spread.lab.visible,kind)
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
                check(screen.argument.next_question(),"open follow-up "+record.id)
                screen.spread.interpret(screen.argument)
                await frames(2)
                reasons+=1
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
                    check(question.text==Paragraph.balance(question,entry.question),"no early answer "+entry.id)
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
    screen.page=screen.FILES.page("weight")
    screen._show_review(true)
    await frames(35)
    await snap("lab_review")
    await tap(KEY_ESCAPE)
    check(not screen.visible and city.hero.can_move,"Esc restores field")
    await unload()
    await drain_audio()
    print("Notebook · %d instruments, page flip, findings, hypothesis and restored ability · %d failures" % [seen.size(),failures])
    quit(1 if failures else 0)
