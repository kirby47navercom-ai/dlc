extends "res://tests/upper_routes.gd"
## A player-selected restoration must survive a trip, a save and changing tools.
const Mouse := preload("res://tests/pointer_input.gd")
const Research := preload("res://casework/progress.gd")


func picture(label: String) -> void:
    await pause(26)
    if not live:
        return
    await RenderingServer.frame_post_draw
    var dir := "user://"
    for option in OS.get_cmdline_user_args():
        if option.begins_with("--capture-dir="):
            dir = option.trim_prefix("--capture-dir=")
    check(root.get_texture().get_image().save_png(dir.path_join("link_" + label + ".png")) == OK, label)
    rendered += 1


func follow(language: int) -> void:
    begin_route(2)
    var state = game.state
    state.unlock_old(["MOV_BASE","UI_LENS","UI_RING","SYS_PRESS","GFX_01","GFX_02"])
    var data = state.research
    data.inherit_until(2)
    await enter(2)
    var book = game.growth.dossier
    var page: Resource = book.FILES.page("mold")
    state.unlock_old(["UI_GUIDE"])
    game.apply_growth()
    await pilot.walk_to(game.points.get_node("a").global_position.x)
    await pause(10)
    check(game.nearby_proof()=="lead", "physical exhibit links its own record")
    await picture("onsite%d" % language)
    await tap(KEY_N)
    check(book.visible and book.choice == 0 and book.ch == 2, "N opens the local case")
    await tap(KEY_ESCAPE)
    await pause(12)
    var save_before: int = state.stamps
    book.open("mold")
    await picture("start%d" % language)
    check(not book.registry.requested(), "opening the book does not pin an experiment")
    await tap(KEY_E)
    check(data.project == "mold" and not book.visible and game.mode == game.Mode.FIELD, "ask for the desk on foot")
    var loaded := Research.new()
    var note: Dictionary = data.snapshot()
    check(loaded.restore(JSON.parse_string(JSON.stringify(note))) and loaded.project == "mold","save the selected trail")
    for broken in [true, "missing", "iron", []]:
        note.project = broken
        check(loaded.restore(note) and loaded.project == "", "ignore broken or completed pins")
    check(data.restore(JSON.parse_string(JSON.stringify(data.snapshot()))), "round trip")
    check(book.registry.requested() == page, "same record after reload")
    check(not game.nearby_proof(),"the object underneath cannot steal a selected project")
    game.growth.open()
    var shop = game.growth.shop
    await picture("pick%d" % language)
    var target: Control = shop._choice.get_node("Restore")
    check(shop.visible and shop._groups[shop._branch][shop._row].id == "SYS_THERM", "pin beats default offer")
    check(shop._choice.get_node("Lead").visible and state.stamps == save_before, "show the actual object before purchase")
    check(shop._choice.get_node("Promise").is_visible_in_tree(), "preview a new action, not just a price")
    if language:
        await Mouse.hit(target)
    else:
        await tap(KEY_E)
    check(state.has("SYS_THERM"), "restored sight")
    await pause(175)
    await picture("next%d" % language)
    check(shop._next_part == "GFX_03" and not state.has("GFX_03"), "no auto-purchase")
    if language:
        await Mouse.hit(target)
    else:
        await tap(KEY_E)
    await tap(KEY_E)
    check(shop._groups[shop._branch][shop._row].id == "GFX_03" and not state.has("GFX_03"), "guard on jump")
    await pause(32)
    await tap(KEY_E)
    await pause(184)
    await picture("ready%d" % language)
    check(state.has("GFX_03") and shop._page_id == "mold","proof is available, not auto-solved")
    check(save_before - state.stamps == state.entry("SYS_THERM").cost + state.entry("GFX_03").cost, "exact charges")
    if language:
        await Mouse.hit(target)
    else:
        await tap(KEY_E)
    check(book.visible and not shop.visible and book.ch == 2 and book.choice == 1, "back on selected page")
    check(not data.proved("mold") and not book.registry.exists("mold"), "no skipping a field search")
    await tap(KEY_E)
    check(data.tracking == "mold" and game.mode == game.Mode.FIELD, "track the original object")
    check(data.prove("mold") and not data.project and not data.tracking, "retire both bookmarks")
    await inspect_evidence(book, language)
    for folder in book.FILES.files:
        for entry in folder.pages:
            check(not entry.promise.is_empty() and not entry.promise.contains(entry.finding), "no solution in " + entry.id)
            var promise: Label = shop._choice.get_node("Promise")
            promise.write(entry.promise)
            check(promise.get_line_count() == 1, "keep clear of lever " + entry.id)
    game.music.stop_all()
    game.queue_free()
    await process_frame
    await process_frame


func inspect_evidence(book, language: int) -> void:
    book.page = book.FILES.page("paper")
    book.model = book.Lab.new()
    book.model.configure(book.page,0)
    book._interpret({})
    await pause(34)
    var argument = book.argument
    var cards := book.spread.get_node("Reason/References") as Control
    check(cards.is_visible_in_tree(), "the strap restored document comparison")
    var right: int = argument.proofs.find("flower")
    var wrong := (right+1)%3
    await Mouse.hit(cards.get_child(right))
    check(argument.row < 0 and argument.selected == right, "inspect a source without committing to it")
    await tap(KEY_W if argument.correct else KEY_S)
    await tap(KEY_E)
    check(argument.rejected_claim and argument.set_aside.is_empty(), "only reject the claim")
    await tap(KEY_S if argument.correct else KEY_W)
    await Mouse.hit(cards.get_child(wrong))
    await tap(KEY_E)
    check(argument.warning and argument.set_aside.size() == 1, "now only reject that piece of evidence")
    await picture("wrong%d" % language)
    var copy := Research.new()
    check(copy.restore(JSON.parse_string(JSON.stringify(book.data.snapshot()))), "marked evidence round trip")
    book._interpret(copy.work.paper)
    check(book.argument.warning == argument.warning and book.argument.rejected_claim, "restore both annotations")
    await Mouse.hit(cards.get_child(right))
    check(not book.argument.warning and cards.get_child(wrong).get_node("Mark").visible, "keep the old pencil mark")
    await picture("compare%d" % language)
    await tap(KEY_ESCAPE)


func run() -> void:
    var prefs = preload("res://interface/front/preferences.gd").new()
    prefs.storage = file + ".settings"
    prefs.use_window = false
    root.add_child(prefs)
    for language in 2:
        prefs.change("type_size", 2 * language, false)
        prefs.change("locale", language, false)
        file = file + str(language)
        await follow(language)
    print("PASS Restoration leads · %d captures" % rendered)
    prefs.queue_free()
    await process_frame
    quit()
