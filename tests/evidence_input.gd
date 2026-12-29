extends RefCounted
## 키로만 수첩과 작업대를 조작한다. 모델의 결과를 읽되 저장·설정·선택값은 건드리지 않는다.
var host: SceneTree
var game
var pages
var state
var data
var operations := 0
var trials := 0
var opened := 0
var turns := 0
var screenshots := false
var rest := 0


func use(runner,scene) -> void:
    host=runner
    game=scene
    pages=game.growth.dossier
    state=game.growth.state
    data=state.research


func expect(ok: bool, message: String) -> void:
    if not ok:
        print("Journal: visible=",pages.visible," view=",pages.view," ch=",pages.ch," row=",pages.choice," mode=",game.mode," done=",data.facts.size())
        host.check(false,message)


func key(code: Key=KEY_E) -> void:
    operations+=1
    await host.tap(code)
    if rest>0:
        await host.frames(rest)


func read_lines() -> void:
    for i in 90:
        if game.mode==game.Mode.TALK:
            await key()
        else:
            return
    expect(false,"dialogue stalled")


static func read_offer(shop: CanvasLayer) -> void:
    var guard: Timer = shop.get_node("EntryGuard")
    if not guard.is_stopped():
        for frame in ceili(guard.wait_time * Engine.physics_ticks_per_second) + 2:
            await shop.get_tree().physics_frame


func purchase(id: String) -> void:
    var shop = game.growth.shop
    expect(shop.visible,"open shop to buy "+id)
    var tab := id.get_slice("_",0)
    for i in 8:
        if str(shop._tabs[shop._branch].name)==tab:
            break
        await key(KEY_D)
    for i in 8:
        var part: Resource = shop._groups[shop._branch][shop._row]
        if part.id==id:
            break
        await key(KEY_S)
    var prior: int=state.stamps
    expect(shop._groups[shop._branch][shop._row].id==id and state.reason(id).is_empty(),id+" "+state.reason(id))
    await read_offer(shop)
    await key()
    await host.frames(44)
    expect(state.has(id) and prior-state.stamps==state.entry(id).cost,"cost "+id)


func focus(ch: int,index: int) -> void:
    if not pages.visible:
        await key(KEY_N)
    expect(pages.visible,"N open dossier")
    if pages.view==pages.View.REVIEW:
        await key()
    expect(pages.view==pages.View.INDEX,"index")
    for k in 7:
        if pages.ch==ch:
            break
        await key(KEY_D if pages.ch<ch else KEY_A)
    for k in 7:
        if pages.choice==index:
            break
        await key(KEY_S if posmod(index-pages.choice,7)<4 else KEY_W)
    expect(pages.ch==ch and pages.choice==index,"highlight %d/%d" % [ch,index])


func open_proof(id: String) -> void:
    var ch: int=data.chapter(id)
    if pages.registry.zone>=0 and game.reconstruction.active:
        expect(pages.page.id==id,"continue the film entered on foot")
    else:
        await focus(ch,data.TOPICS[ch].find(id))
        var page: Resource=pages.FILES.page(id)
        expect(pages.registry.can_open(page),id+" "+pages.registry.advice(page))
        await key()
    if pages.registry.zone>=0 and game.reconstruction.active:
        await preload("res://tests/reconstruction_walk.gd").new().run(self)
    await read_lines()
    expect(pages.visible and pages.view==(pages.View.REASON if pages.page.arranged else pages.View.LAB) and pages.page.id==id,"enter "+id)
    opened+=1


func solve_device(lab) -> void:
    trials+=1
    if lab.study:
        for command in preload("res://tests/observation_steps.gd").keys(lab):
            await key(command)
    elif lab.network:
        var board=lab.network
        for i in board.path.size():
            var cell: int=board.path[i]
            var into: int=board._side(board.path[i-1],cell) if i>0 else 0
            var out: int=board._side(cell,board.path[i+1]) if i+1<board.path.size() else 0
            for step in board.rows+board.columns:
                var at: Vector2i=board.cell(lab.focus)
                var end: Vector2i=board.cell(cell)
                if end.x!=at.x:
                    await key(KEY_A if end.x<at.x else KEY_D)
                elif end.y!=at.y:
                    await key(KEY_W if end.y<at.y else KEY_S)
                else:
                    break
            for turn in 4:
                if board.turn(cell,into)==out:
                    break
                await key(KEY_F)
    elif lab.kind=="overlay":
        for layer in range(lab.plate,lab.values.size()/3):
            for axis in 2:
                var delta: int=4-lab.values[3*layer+axis]
                for step in absi(delta):
                    var up: Key=KEY_W if axis else KEY_A
                    var down: Key=KEY_S if axis else KEY_D
                    await key(up if delta<0 else down)
            for turn in 4:
                if lab.layer_ready():
                    break
                await key(KEY_F)
            expect(lab.layer_ready(),"overlay")
            if layer+1<lab.values.size()/3:
                await key()
    elif lab.kind=="order":
        for i in 4:
            for j in 4:
                if lab.focus==lab.values.find(i):
                    break
                await key(KEY_S)
            for swap in lab.focus-i:
                await key(KEY_A)
    else:
        if lab.kind=="film" and not lab.paused:
            await key(KEY_R)
        for step in 4:
            if lab.focus==0:
                break
            await key(KEY_W)
        for i in 4:
            var change := posmod(lab.reference[i]-lab.values[i],lab.period)
            if 2*change>lab.period:
                change-=lab.period
            for step in absi(change):
                await key(KEY_A if change<0 else KEY_D)
            expect(lab.values[i]==lab.reference[i],lab.kind+" dial")
            if i<3:
                await key(KEY_S)
    expect(lab.solved(),"solve "+lab.page.id+" "+lab.kind)
    await key()


func prove(id: String) -> void:
    if not pages.visible or pages.view!=pages.View.LAB:
        await open_proof(id)
    for i in 5:
        if not pages.visible or pages.view!=pages.View.LAB:
            break
        await solve_device(pages.model)
    for stage in 2:
        if not pages.visible or pages.view!=pages.View.REASON:
            break
        expect((pages.argument.reading!=pages.page)==(stage==1),"reasoning stage "+id)
        if stage==1:
            expect(not data.proved(id) and data.work[id].get("follow_up",false),"no early reward "+id)
            await key(KEY_D)
            var kept: Dictionary=pages.argument.snapshot()
            var wallet:=Vector2i(state.stamps,state.xp)
            await key(KEY_ESCAPE)
            if id=="toby" and host.has_method("resume_question"):
                if pages.visible:
                    await key(KEY_ESCAPE)
                await host.resume_question(id)
            await focus(data.chapter(id),data.TOPICS[data.chapter(id)].find(id))
            await key()
            expect(pages.view==pages.View.REASON and pages.argument.snapshot()==kept,"second question restored "+id)
            expect(wallet==Vector2i(state.stamps,state.xp),"no repeat payout "+id)
        await decide(id)
    await read_lines()
    expect(data.proved(id) and pages.visible and pages.view==pages.View.REVIEW,"prove "+id)
    if screenshots:
        await host.frames(27)
        await host.snap("law_"+id)
    await key(KEY_ESCAPE)
    expect(game.mode==game.Mode.FIELD and game.hero.can_move,"return "+id)


func decide(id: String) -> void:
    turns+=1
    var test=pages.argument
    var item: Resource=pages.page
    expect(item.id==id,"matching experiment")
    var reading: Resource=test.reading
    for prior in test.proofs:
        expect(data.proved(prior),"unavailable earlier evidence "+prior)
    if test.row < 0:
        await key()
        expect(pages.visible and not data.proved(id) and test.row < 0 and not test.warning.is_empty(),
            "a held confirmation cannot pass a question")
        await key(KEY_S if test.correct == 0 else KEY_W)
    elif test.row==test.correct:
        await key(KEY_S)
    await key()
    expect(pages.visible and not data.proved(id) and test.warning==reading.contradiction,"incorrect inference rejected")
    await key(KEY_H)
    await read_lines()
    expect(pages.visible and pages.view==pages.View.REASON,"Otto gives context")
    await key(KEY_W)
    if not test.proofs.is_empty():
        if test.proofs[test.selected]==reading.basis[0]:
            await key(KEY_A)
        await key()
        expect(pages.visible and not data.proved(id) and not test.warning.is_empty(),"unrelated evidence rejected")
        for i in 3:
            if test.proofs[test.selected]==reading.basis[0]:
                break
            await key(KEY_D)
    await key()


func seal(ch: int,try_wrong := false) -> void:
    await focus(ch,6)
    await key()
    if ch>0 and game.reconstruction.active:
        await preload("res://tests/crossing_walk.gd").new().run(self,ch%2)
    expect(pages.view==pages.View.BOARD,"board")
    var b=pages.board
    expect(b.linked()==0,"no pins inherited from the prior district")
    if try_wrong:
        await key(KEY_F)
        expect(not data.closed(ch) and pages.visible,"blank board rejected")
    for i in 6:
        await key()
        var target: int=b.findings.find(b.claims[b.row])
        for step in 6:
            if b.target==target:
                break
            await key(KEY_S if posmod(target-b.target,6)<=3 else KEY_W)
        await key()
    expect(b.matches()==6,"correct pins")
    for k in 3:
        if b.versions[b.theory]==b.book.supported:
            break
        await key(KEY_D)
    if try_wrong:
        await key(KEY_A)
        await key(KEY_F)
        expect(not data.closed(ch) and pages.visible,"competing theory rejected")
        await key(KEY_D)
    if screenshots:
        await host.frames(20)
        await host.snap("theory_"+str(ch))
    await key(KEY_F)
    expect(pages.view==pages.View.CORRECTION and not data.closed(ch),"a solved board reopens the original memo")
    await key(KEY_X)
    var edit=b.revision
    if try_wrong:
        if edit.left[edit.first]==b.book.origin:
            await key(KEY_S)
        await key()
        await key()
        expect(not edit.note.is_empty() and edit.side==0 and not data.closed(ch),"wrong origin")
    for i in 3:
        if edit.left[edit.first]==b.book.origin:
            break
        await key(KEY_S)
    await key()
    if try_wrong:
        if edit.right[edit.second]==b.book.evidence:
            await key(KEY_S)
        await key()
        expect(not edit.note.is_empty() and edit.side==1 and not data.closed(ch),"wrong comparison")
        await key(KEY_H)
        expect(edit.note==b.book.nudge,"specific memo hint")
    for i in 3:
        if edit.right[edit.second]==b.book.evidence:
            break
        await key(KEY_S)
    await key()
    expect(edit.stage==edit.Stage.PAIRED and not data.closed(ch),"read corrected memo")
    if screenshots:
        await host.frames(26)
        await host.snap("corrected_"+str(ch))
    await key()
    await read_lines()
    expect(data.closed(ch) and game.mode==game.Mode.FIELD,"seal chapter "+str(ch))
