extends "res://tests/automation.gd"
## 이 테스트는 진척을 건너뛰어 9종의 실험과 기록, 결론의 배치를 살핀다.
const Paragraph = preload("res://interface/press/paragraph.gd")
var screen


func play() -> void:
    file = "user://layout_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
    await station()
    screen = city.growth.dossier
    await tap(KEY_N)
    await frames(28)
    check(screen.visible and screen.view==0 and not actor.can_move,"N opens notebook")
    await snap("lab_index")
    await tap(KEY_D)
    await frames(11)
    await snap("lab_turn")
    await frames(22)
    await tap(KEY_A)
    await frames(24)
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
    check(reasons==15,"all key decisions")
    # Hangul may wrap between syllables, so index notes keep their own word breaks.
    screen._unfold(screen.View.INDEX)
    for ch in screen.FILES.files.size():
        for i in 7:
            screen.spread.contents(ch,i)
            await frames(1)
            for lane in ["Note","Question"]:
                var line: Label=screen.spread.get_node("Index/"+lane)
                check(line.get_line_count()==line.text.count("\n")+1,"word split %d/%d %s: %s" % [ch,i,lane,line.text])
    # Restored abilities often take two lines; the rule count and shortcut keys sit below them.
    var steps: Label=screen.spread.get_node("Index/Steps")
    var below: Label=screen.spread.get_node("Index/Alternative")
    below.text="수사 규칙   0 / 42"
    for chapter in screen.FILES.files:
        for page in chapter.pages:
            steps.text=Paragraph.balance(steps,page.ability)
            await frames(1)
            var bottom: float=steps.position.y+steps.get_line_count()*steps.get_line_height()
            var top: float=below.position.y+(below.size.y-below.get_line_height())/2
            for lane in [below,screen.spread.get_node("Index/Hint")]:
                check(bottom+8<=(top if lane==below else lane.position.y),"ability %s crowds %s" % [page.id,lane.name])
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
