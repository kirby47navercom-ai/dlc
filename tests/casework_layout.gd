extends "res://tests/automation.gd"
## 이 테스트는 진척을 건너뛰어 9종의 실험과 기록, 결론의 배치를 살핀다.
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
