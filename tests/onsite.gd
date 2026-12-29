extends "res://tests/upper_routes.gd"
## Play both orders, on keyboard and by pressing only the visible exhibits.
const Mouse := preload("res://tests/pointer_input.gd")
var photos := 0
var book
var table
var language := 0


func shot(id: String) -> void:
    await pause(21)
    if not live:
        return
    var folder := "user://"
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture-dir="):
            folder=arg.trim_prefix("--capture-dir=")
    await RenderingServer.frame_post_draw
    check(root.get_texture().get_image().save_png(folder.path_join("onsite_%d_%s.png"%[language,id]))==OK,"capture")
    photos += 1


func arrange(id: String) -> void:
    var data = book.data
    var proof = book.FILES.page(id)
    for prior in proof.prior:
        data.prove(prior)
    if proof.rooftop >= 0:
        data.records[id] = true
    book.ch = data.chapter(id)
    book.page = proof
    book.choice = data.TOPICS[book.ch].find(id)
    if data.negatives.pending(id):
        var pending = book.Lab.new()
        pending.configure(proof,0)
        check(not book.Exposure.supports(pending,book.registry),"don't bypass the pending field film")
        data.negatives.inherit({id:true})
    check(book.registry.can_open(proof), "available " + id)
    book._laboratory(data.work.has(id))
    await pause(24)
    check(book.on_site() and book.model.study, "direct observation for " + id)
    table = book.field_study
    check(table.is_visible_in_tree() and not game.hero.can_move,"inspection owns the controls")
    check(not book.turn or not book.turn.get_parent().visible,"no album behind the scene")


func submit() -> void:
    var id: String = book.page.id
    var cost: int = game.state.stamps
    var test = book.model
    check(test.solved() and not book.data.proved(id), "no premature proof " + id)
    var saved: Dictionary = JSON.parse_string(JSON.stringify(book.data.work[id]))
    var copy = book.Lab.new()
    copy.configure(book.page,0)
    check(copy.resume(saved) and copy.solved(),"save just before verification")
    await click_or_tap("E")
    if id == "punch":
        check(book.view==book.View.REASON and not book.on_site() and not book.data.proved(id), "go straight to argument")
        var arg=book.argument
        await tap(KEY_W if arg.correct==0 else KEY_S)
        for i in 3:
            if arg.proofs[arg.selected] != arg.reading.basis[0]:
                await tap(KEY_D)
        await tap(KEY_E)
    check(book.data.proved(id) and not book.on_site(), "prove "+id)
    for i in 64:
        if game.mode != game.Mode.TALK:
            break
        await tap(KEY_E)
    check(book.visible and book.view==book.View.REVIEW, "review "+id)
    await tap(KEY_ESCAPE)
    await pause(5)
    check(game.mode==game.Mode.FIELD and game.state.stamps >= cost,"return with reward")


func click_or_tap(key_name: String) -> void:
    if not language:
        await tap(OS.find_keycode_from_string(key_name))
        return
    for btn in table.bar.get_children() + [table.link,table.replay,table.get_node("Question/Book")]:
        if btn.is_visible_in_tree() and btn.keys == key_name:
            await Mouse.hit(btn.get_node("Caption"))
            return
    check(false, "missing " + key_name)


func cups() -> void:
    await arrange("cups")
    await shot("tea")
    await click_or_tap("R")
    check(not table.surface.thermal, "echo trace")
    var places=table.surface.places
    if language:
        await Mouse.hit(places.get_child(0))
        await Mouse.hit(places.get_child(2))
    else:
        await tap(KEY_A)
        await tap(KEY_S)
        await tap(KEY_D)
    await click_or_tap("E")
    check(book.on_site() and not book.data.proved("cups"),"different contacts rejected")
    await shot("tea_retry")
    await click_or_tap("X")
    check(book.model.study.parts.count(0)==3, "undo one contact")
    var saved: Dictionary = book.model.snapshot()
    await click_or_tap("Tab")
    check(not book.on_site() and book.visible and book.model.snapshot()==saved, "same marks on the old page")
    await pause(23)
    var shortcut
    for cmd in book.spread.commands.get_children():
        if cmd.is_visible_in_tree() and cmd.keys == "Tab":
            shortcut = cmd
    check(shortcut != null,"the way back is visible")
    if language:
        await Mouse.hit(shortcut.get_node("Caption"))
    else:
        await tap(KEY_TAB)
    await pause(22)
    check(book.on_site() and book.model.snapshot()==saved, "same marks back on the table")
    await tap(KEY_ESCAPE)
    await tap(KEY_ESCAPE)
    await arrange("cups")
    check(book.model.snapshot()==saved,"reload a single contact")
    await click_or_tap("Q")
    await Mouse.hit(table.surface.places.get_child(3))
    await shot("pair")
    await submit()


func draft(first: bool) -> void:
    await arrange("draft")
    var surface = table.surface
    check(surface._linked_print != first and surface.linked,"ability changes with the first discovery")
    await shot("strips")
    await click_or_tap("Q")
    if first:
        check(not book.model.solved(), "linking the wrong adjacent pair isn't enough")
        await click_or_tap("X")
        await tap(KEY_D)
        await tap(KEY_D)
        await click_or_tap("Q")
    else:
        check(book.model.study.parts[1]==3 and not book.model.solved(),"printer carries one record over")
        await Mouse.hit(surface.get_node("Film/Track0/Slots/F2"))
    await shot("pins")
    await submit()


func roller(first: bool) -> void:
    await arrange("roller")
    var surface = table.surface
    check(surface.linked != first, "use the draft only after investigating it")
    await click_or_tap("R")
    check(book.model.study.running,"run the cylinder")
    await pause(14)
    await click_or_tap("R")
    check(not book.model.study.running,"stop the cylinder")
    await Mouse.hit(surface.get_node("Bed/Ticks/T5"))
    await click_or_tap("F")
    check(not book.model.solved(),"late false print is not the original")
    await shot("overprint")
    if first:
        await Mouse.hit(surface.get_node("Bed/Ticks/T2"))
    else:
        await click_or_tap("Q")
        check(book.model.study.parts[2]==3 and not book.model.solved(),"the other proof gives a reference, not the answer")
        await tap(KEY_A)
    await Mouse.hit(surface.get_node("Wheel"))
    await shot("original")
    await submit()


func punch() -> void:
    if not language:
        game.state.runs.errand3 = 193
    await arrange("punch")
    var surface=table.surface
    await shot("punch")
    await click_or_tap("Q")
    check(not surface.can_trace(),"no tracing until light shines through")
    check(book.model.study.pins()==2 and not book.model.solved(),"the alley pair is not the third clue")
    await click_or_tap("R")
    check(surface.can_trace() == (language==0),"garden lesson traces both edges")
    await Mouse.hit(surface.cards.get_child(1))
    await click_or_tap("E")
    check(book.on_site() and not book.model.solved(), "ink blocks the light")
    await shot("blocked")
    await click_or_tap("X")
    await Mouse.hit(surface.cards.get_child(5))
    await shot("match")
    await submit()


func run() -> void:
    var prefs=preload("res://interface/front/preferences.gd").new()
    prefs.storage=file+".settings"
    prefs.use_window=false
    root.add_child(prefs)
    for i in 2:
        language=i
        prefs.change("type_size", 2*i, false)
        prefs.change("locale", i, false)
        prefs.change("motion",bool(i),false)
        prefs.language.trace = bool(i)
        prefs.language.missing.clear()
        file += str(i)
        begin_route(3)
        var state = game.state
        for item in state.upgrades:
            if item.id != "SYS_OWL":
                state.unlock_old([item.id])
        state.research.inherit_until(3)
        state.research.prove("loop")
        state.research.prove("key")
        game.record.mark("3:room")
        await enter(3)
        book = game.growth.dossier
        await pilot.walk_to(2820)
        await cups()
        state.research.inherit_until(4)
        game.record.mark("3:won")
        game.record.level = 4
        await enter(4)
        await pilot.walk_to(2180)
        if language:
            await roller(true)
            await draft(false)
        else:
            await draft(true)
            await roller(false)
        await punch()
        check(prefs.language.missing.is_empty(), "unfinished labels " + str(prefs.language.missing))
        game.music.stop_all()
        game.queue_free()
        await process_frame
        await process_frame
    prefs.queue_free()
    await drain_route_audio()
    print("PASS Live evidence · %d captures" % photos)
    quit()
