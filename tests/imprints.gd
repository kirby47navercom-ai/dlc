extends "res://tests/field_tuning.gd"
## Collect from either end with the real keys. No OC_WORLD or pre-solved page.
const Bench = preload("res://casework/models/bench.gd")
const Board = preload("res://casework/models/board.gd")
const Progress = preload("res://casework/progress.gd")


func half_save(id: String, side: int) -> void:
    var proof=game.state.research
    check(proof.imprints(id)==1<<side,"only the side we actually examined "+id)
    var memory: Dictionary=JSON.parse_string(JSON.stringify(proof.snapshot()))
    var copy=Progress.new()
    check(copy.restore(memory) and copy.imprints(id)==1<<side,"one photograph survives")
    check(not copy.take_imprint(id,side),"no double exposure")
    memory.exposures=65.7
    check(copy.restore(memory) and copy.imprints(id)==0,"damaged and optional")
    memory.erase("exposures")
    check(copy.restore(memory) and copy.imprints(id)==0,"old save")
    var fresh=Bench.new()
    fresh.configure(game.growth.dossier.FILES.page(id),0)
    var start: Dictionary=fresh.snapshot()
    proof.prepare_study(id,fresh,true)
    check(start==fresh.snapshot(),"no shortcut from half a picture")


func study(id: String) -> void:
    var item: Resource=game.growth.dossier.FILES.page(id)
    var proof=game.state.research
    var bench=Bench.new()
    bench.configure(item,0)
    var device=bench.study
    var start: Dictionary=bench.snapshot()
    check(proof.imprints(id)==3 and not proof.proved(id),"two marks aren't a verdict")
    proof.prepare_study(id,bench,true)
    match id:
        "rails":
            check(bench.snapshot()==start,"still need to find the track")
            device.select(device.sample.marks[0])
            device.mark()
            check(device.parts[2]==1,"only the two times")
        "cool": check(device.parts.slice(0,4)==PackedInt32Array([2,1,0,3]),"single recorded rise")
        "draft": check(device.parts[0]==2 and device.parts[1]==6 and not device.running,"dispatch only")
    check(not bench.solved(),"player supplies the inference")
    var saved: Dictionary=bench.snapshot()
    var resumed=Bench.new()
    resumed.configure(item,0)
    check(resumed.resume(saved),"inherited experiment is valid")
    proof.prepare_study(id,resumed,false)
    check(resumed.snapshot()==saved,"never undo a pin when reloading")
    device.undo()
    check(bench.snapshot()==start or id=="rails" and device.parts[1]==0,"can undo the mark "+id)
    var changed=Bench.new()
    changed.configure(item,0)
    if id=="cool": changed.study.pick(1)
    if id=="draft": changed.study.pin_sound(0,5)
    var edited: Dictionary=changed.snapshot()
    proof.prepare_study(id,changed,false)
    check(changed.snapshot()==edited,"don't move an existing pin "+id)


func collect_thermal(district: int, id: String, side: int) -> void:
    await enter(district)
    var x: float=game.impressions.global_position.x
    await pilot.walk_to(x)
    await pause(12)
    await tap(KEY_Q)
    await pause(15)
    check(game.state.research.imprints(id)==0 and game.impressions.visible,"center isn't a shortcut")
    var dx:=176 if side else -176
    await pilot.walk_to(x+dx)
    await pause(19)
    half_save(id,side)
    await photo("print_"+id+"_first")
    await pilot.walk_to(x-dx)
    await pause(17)
    study(id)
    await photo("print_"+id+"_pair")
    await tap(KEY_Q)
    await pause(12)
    check(not game.impressions.visible,"end the examination")


func read_film() -> void:
    await enter(4)
    await pilot.walk_to(game.impressions.global_position.x-202)
    await pause(10)
    await tap(KEY_R)
    await pause(54)
    check(game.impressions.visible and not game.state.research.imprints("draft"),"playing without stopping leaves no mark")
    await tap(KEY_R)
    await pause(8)
    half_save("draft",0)
    await photo("print_film_hold")
    for i in 18:
        if game.echo_left<=game.replay_seconds*.5: break
        await tap(KEY_D)
    await pause(6)
    study("draft")
    await pause(95)
    check(game.impressions.visible,"read the two frames until playback resumes")
    await photo("print_film_pair")
    await tap(KEY_Q)
    await tap(KEY_Q)
    await pause(9)
    check(not game.impressions.visible and not game.film_paused,"return to the street")


func callbacks(lang: int) -> void:
    var book=game.growth.dossier
    book._unfold(book.View.REASON)
    await pause(33)
    for id in ["cool","replace","boots","paper","wing"]:
        var argument=book.Argument.new()
        argument.prepare(book.FILES.page(id),{})
        book.spread.interpret(argument)
        var visible: bool=book.spread.reason.get_node("Rubbings").visible
        check(visible==(id!="wing"),"recall the correct site "+id)
        if id=="boots" or id=="replace" and lang==1:
            await pause(14)
            await photo("print_%s_%d"%[id,lang])
    book._unfold(book.View.BOARD)
    await pause(33)
    for district in [1,2,4,5,6]:
        var board=Board.new()
        var folder: Resource=book.FILES.files[district]
        board.configure(folder)
        book.ch=district
        book.board=board
        book.spread.theory(board)
        await pause(3)
        var rows=book.spread.panel.get_node("Findings")
        for i in 6:
            var row=rows.get_child(i)
            var fact=folder.pages[board.findings[i]]
            var matched: bool=fact.id in ["rails","cool","replace","draft","paper","boots"]
            check(row.get_node("Rubbing").visible==matched,"proof side only "+fact.id)
            var words: Label=row.get_node("Words")
            check(words.get_line_count()<=3 and words.size.y<=87.0,"card text fits "+fact.id+" "+str(words.size))
        if district==(4 if lang else 2):
            await photo("print_board_"+str(lang))
    await tap(KEY_ESCAPE)
    await pause(23)


func run() -> void:
    var prefs=preload("res://interface/front/preferences.gd").new()
    prefs.storage=file+".prefs"
    prefs.use_window=false
    root.add_child(prefs)
    begin_route(6)
    var state=game.state
    for upgrade in state.upgrades:
        state.unlock_old([upgrade.id])
    for id in ["iron","time","type","mold"]:
        state.research.prove(id)
    await collect_thermal(1,"rails",0)
    await collect_thermal(2,"cool",1)
    prefs.change("motion",true,false)
    prefs.change("locale",1,false)
    await read_film()
    check(state.research.exposures==63,"independent photographs")
    for lang in 2:
        prefs.change("type_size",2,false)
        prefs.change("locale",lang,false)
        await callbacks(lang)
    print("PASS Imprints · 3 sites, %d captures" % rendered)
    await finish_route()
