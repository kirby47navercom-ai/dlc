extends "res://tests/campaign_resume.gd"
## Enter via the same title and pause layer as the release. All movement,
## purchases, 83 trials and story choices use the established keyboard route.
const Application := preload("res://scenes/application.tscn")
var folder := "user://title_route_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var app: Node
var menu: Node
var starts := 0
var checked_ring := false


func spawn() -> void:
    if not app:
        if DirAccess.make_dir_absolute(folder) != OK:
            push_error("Cannot create isolated route directory")
            quit(1)
            return
        app = Application.instantiate()
        menu = app.get_node("Menu")
        menu.directory = folder
        app.get_node("Preferences").storage = folder.path_join("prefs.json")
        app.get_node("Preferences").use_window = false
        root.add_child(app)
    key(KEY_ENTER, true)
    key(KEY_ENTER, false)
    starts += 1
    # The first run starts in the alley. On Continue, reload_city binds
    # the new session only after the chosen street has entered the tree.
    if starts == 1:
        game = menu.game
        book = game.book
        actor = game.hero


func submit(index: int) -> void:
    if not checked_ring:
        checked_ring = true
        var before: int = book.solved
        key(KEY_E, true)
        await frames(27)
        check(game.mode == Mode.RING, "ring before interruption")
        await tap(KEY_F10)
        await tap(KEY_F10)
        check(game.mode == Mode.RING, "an uninterrupted hold survives a pause")
        await tap(KEY_F10)
        key(KEY_E, false)
        await frames(4)
        await tap(KEY_E)
        check(not paused and game.mode == Mode.FIELD and book.solved == before,
                "continue cannot submit a clue for a released hold")
    await super.submit(index)


func reload_city() -> void:
    await tap(KEY_F10)
    check(paused and menu.page == menu.Page.PAUSE, "pause before return")
    var goal: Label = menu.get_node("Rail/Stopped/Goal")
    check(not goal.text.is_empty(), "the pause sheet names the current goal")
    var aim := goal.text
    goal.text = "Jump from awning edge · Shift Dash · R Trace extra on roof"
    check(goal.get_line_count() == 2 and goal.get_visible_line_count() == 2, "a long goal keeps both lines")
    goal.text = aim
    await tap(KEY_UP)
    await tap(KEY_UP)
    await tap()
    check(menu.dialog.visible and menu.get_node("Dialog/Page/Cancel").has_focus(), "protected return")
    await tap(KEY_RIGHT)
    await tap()
    city = null
    await frames(5)
    if menu.page != menu.Page.TITLE or not menu.get_node("Rail/Items/Continue").has_focus():
        push_error("No continue button after return")
        quit(1)
        return
    spawn()
    await frames(8)
    bind_city_session()


func bind_city_session() -> void:
    game = menu.game
    book = game.book
    city = game.city
    actor = city.hero
    pilot.bind(self,city)
    investigate.use(self,city)


func buy_list(parts: Array) -> void:
    await super.buy_list(parts)
    if not "UI_MAP" in parts:
        return
    await investigate.focus(1, city.state.research.TOPICS[1].find("time"))
    await tap()
    check(city.growth.dossier.registry.tracking=="time", "follow a notebook lead")
    await tap(KEY_F10)
    check(paused and game.save_reason().is_empty(), "tracking permits pause and manual saves")
    await tap(KEY_ESCAPE)
    check(not paused and city.growth.dossier.registry.tracking=="time", "resume preserves route")
    await tap(KEY_ESCAPE)
    check(paused and city.growth.dossier.registry.tracking == "time", "Escape pauses during guidance")
    await tap(KEY_ESCAPE)
    await tap(KEY_BACKSPACE)
    check(not paused and city.growth.dossier.registry.tracking.is_empty(), "Backspace folds route")
    await tap(KEY_ESCAPE)
    check(paused, "field escape after route")
    await tap(KEY_ESCAPE)


func districts() -> void:
    await super.districts()
    # New game, each in-story resume, and two returns around the ending.
    check(checked_ring and starts == resumes + 3 and menu.journal.current.city.level == 7,
        "new game and %d title returns (started %d times)" % [resumes + 2, starts])
    print("PASS title, pause and continue through all seven cases")


func _finalize() -> void:
    if DirAccess.dir_exists_absolute(folder):
        for name in DirAccess.get_files_at(folder):
            DirAccess.remove_absolute(folder.path_join(name))
        DirAccess.remove_absolute(folder)
