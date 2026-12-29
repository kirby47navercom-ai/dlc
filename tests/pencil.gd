extends "res://tests/upper_routes.gd"
## Test deductions with the actual two shuffled columns. An exercise can
## annotate an existing link, but must never fill in a pin or spend a hint.
const Mouse := preload("res://tests/pointer_input.gd")
const Pencil := preload("res://casework/pencil.tres")
const Board := preload("res://casework/models/board.gd")


func shot(label: String) -> void:
    await pause(18)
    if not live:
        return
    await RenderingServer.frame_post_draw
    var path := "user://"
    for option in OS.get_cmdline_user_args():
        if option.begins_with("--capture-dir="):
            path = option.trim_prefix("--capture-dir=")
    check(root.get_texture().get_image().save_png(path.path_join("pencil_" + label + ".png")) == OK,label)
    rendered += 1


func teach(source: String) -> void:
    if source == "backlog":
        game.state.runs.backlog = 65536
    else:
        game.state.runs["errand%d" % Pencil.DISTRICTS.find(source)] = 193


func exercise(lang: int) -> void:
    var book = game.growth.dossier
    var spread = book.spread
    var shown := {}
    book._unfold(book.View.BOARD)
    var panel = spread.panel
    var threads = panel.get_node("Thread")
    var note: Label = panel.get_node("Help")
    await pause(36)
    for pair in Pencil.pairs:
        var entry: PackedStringArray = Pencil.pairs[pair]
        var ids: PackedStringArray = pair.split("/")
        var district: int = book.FILES.district(ids[0])
        check(district > Pencil.DISTRICTS.find(entry[0]) and district == book.FILES.district(ids[1]) and ids[0] != ids[1], "available exercise " + pair)
        book.ch = district
        var folder: Resource = book.FILES.files[district]
        var board = Board.new()
        board.configure(folder)
        book.board = board
        var left: int = board.claims.find(folder.pages.find(book.FILES.page(ids[0])))
        var right: int = board.findings.find(folder.pages.find(book.FILES.page(ids[1])))
        check(left >= 0 and right >= 0, "existing exhibits")
        board.row = left
        game.state.runs.clear()
        spread.theory(board)
        if lang:
            await Mouse.hit(panel.get_node("Claims").get_child(left))
        else:
            await tap(KEY_E)
        check(board.inking and threads.notes.is_empty(), "no spoilers while aiming " + pair + " / " + str(lang))
        if lang:
            await Mouse.hit(panel.get_node("Findings").get_child(right))
        else:
            for i in right:
                await tap(KEY_S)
            await tap(KEY_E)
        check(not board.inking and board.wire(left) == right and threads.notes.is_empty(), "no early notes " + pair)
        teach(entry[0])
        var save := JSON.parse_string(JSON.stringify(board.snapshot())) as Dictionary
        var copy = Board.new()
        copy.configure(folder,save)
        check(Pencil.marked(game.state.runs,copy).get(left,"") == entry[1],"retained pin " + pair)
        spread.theory(board)
        await process_frame
        check(threads.notes.size() == 1 and threads.notes.get(left,"") == entry[1] and board.clue_step == 0, "only annotate the new link")
        check(note.text.replace("\n","").replace(" ","") == note.tr(entry[1]).replace(" ",""),"explain the selected pair " + pair)
        check(note.get_line_count() <= 2, "memo fits " + pair)
        if not shown.has(district):
            await shot("board_%d_%d" % [lang, district])
            shown[district] = true
        await tap(KEY_X)
        check(board.linked() == 0 and threads.notes.is_empty(), "undo clears a pencil stroke " + pair)
        board.anchor(left)
        board.connect_to(board.findings.find(board.claims[left]))
        spread.theory(board)
        check(threads.notes.is_empty() and board.correct(left), "correct pin unmarked")
    check(shown.size() == 6, "six boards")
    await tap(KEY_ESCAPE)
    await pause(16)


func contrasts(lang: int) -> void:
    var book = game.growth.dossier
    var tally := 0
    var shown := {}
    game.state.runs.clear()
    book._unfold(book.View.REASON)
    await pause(35)
    var reason = book.spread.reason
    for district in [5,6]:
        for page in book.FILES.files[district].pages:
            for follow in 2 if page.follow_up else 1:
                var argument = book.Argument.new()
                argument.prepare(page,{"follow_up":bool(follow)})
                if not argument.reading.consistent:
                    continue
                game.state.runs.erase("errand4")
                book.spread.interpret(argument)
                check(reason.get_node("Claim1/Words").strokes().is_empty(),"plain statements before the press")
                teach("press")
                book.spread.interpret(argument)
                await process_frame
                for i in 2:
                    var label: Label = reason.get_node("Claim%d/Words" % i)
                    var lines: Array = label.strokes()
                    check(not lines.is_empty(), "localize both sides " + page.id + str(follow))
                    for line in lines:
                        check(line.end.x < label.size.x+2 and line.end.y < label.size.y+3,"fit the paper " + page.id)
                check(argument.row < 0 and not argument.warning,"compare without selecting")
                if not shown.has(district):
                    await shot("contrast_%d_%d" % [lang, district])
                    shown[district] = true
                tally += 1
    check(tally==11,"all final interpretations")
    book._return_field()
    await pause(12)


func postal_lens(lang: int) -> void:
    var marks = game.get_node("Postmarks")
    game.state.unlock_old(["SYS_THERM","SYS_ECHO","SYS_REVERT","UI_MAP"])
    if lang:
        game.state.unlock_old(["GFX_03","GFX_04","GFX_05","GFX_06","GFX_07"])
        game.apply_growth()
    await tap(KEY_Q)
    check(game.thermal and not marks.visible,"no early marks")
    teach("post")
    game._visuals()
    check(marks.locations.size() == 3 and not marks.locations.has("echo"),"mark physical records only")
    await pilot.walk_to(game.points.get_node("heat").position.x - 70)
    if not game.thermal:
        await tap(KEY_Q)
    await shot("postmark_%d" % lang)
    game.record.flags["1:heat"] = true
    game._visuals()
    check(not marks.locations.has("heat") and marks.locations.size()==2,"collect once and remove the impression")
    await tap(KEY_Q)
    check(not marks.visible,"no marks during regular travel")
    game._mode(game.Mode.BOOK)
    game.notebook.open(true,game.story,game.record,game.goal())
    var route: Label = game.notebook.get_node("Route/Remaining")
    check(route.text.contains("echo" if lang else "잔상"),"include the echo on the map")
    await shot("map_%d" % lang)
    await tap(KEY_ESCAPE)
    await pause(16)


func assay(lang: int) -> void:
    var state = game.state
    var motion = game.growth.get_node("Footfall")
    game.record.level = 2
    game.record.mark("1:won")
    state.research.inherit_until(2)
    await enter(2)
    check(not state.can_hear_metal(), "no unearned comparisons")
    var machines = game.machines
    var ruler = machines.get_node("Console/Scale/Tare")
    game._mode(game.Mode.MACHINE)
    machines.open_device("scale",-1)
    check(not ruler.visible, "bare scale")
    await tap(KEY_ESCAPE)
    await pause(28)
    teach("backlog")
    check(state.can_hear_metal(), "early listening")
    game._mode(game.Mode.MACHINE)
    machines.open_device("scale",-1)
    await pause(36)
    check(ruler.visible, "weighing a parcel teaches tare")
    await tap(KEY_E)
    await pause(32)
    check(is_equal_approx(ruler._reading,.65), "trace the live scale")
    await shot("tare_%d" % lang)
    await tap(KEY_ESCAPE)
    await pause(32)
    await pilot.walk_to(game.points.get_node("a").global_position.x)
    await pause(6)
    await tap(KEY_E)
    check(motion.visible and motion._listening and not state.research.proved("lead"),"hear an actual case before examining lead")
    await shot("hollow_%d" % lang)
    await pause(110)
    check(not motion.visible and motion._pending == -1, "fade during the conversation")


func run() -> void:
    var prefs = preload("res://interface/front/preferences.gd").new()
    prefs.storage = file + ".settings"
    prefs.use_window = false
    root.add_child(prefs)
    for language in 2:
        prefs.change("type_size",language * 2,false)
        prefs.change("locale",language,false)
        file += str(language)
        begin_route(1)
        game.state.unlock_old(["MOV_BASE","UI_GUIDE","UI_LENS","UI_RING","SYS_PRESS","GFX_01","GFX_02"])
        game.state.research.inherit_until(1)
        await enter(1)
        await exercise(language)
        await contrasts(language)
        await postal_lens(language)
        await assay(language)
        game.music.stop_all()
        game.queue_free()
        await process_frame
        await process_frame
    print("PASS Pencil · %d comparisons, %d captures" % [Pencil.pairs.size(),rendered])
    prefs.queue_free()
    var until := Time.get_ticks_msec() + 300
    while Time.get_ticks_msec() < until:
        OS.delay_msec(2)
        await process_frame
    quit()
