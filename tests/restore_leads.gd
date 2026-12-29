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
