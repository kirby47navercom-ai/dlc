extends "res://tests/campaign_resume.gd"
## Enter via the same title and pause layer as the release. All movement,
## purchases, 83 trials and story choices use the established keyboard route.
const Application := preload("res://scenes/application.tscn")
var folder := "user://title_route_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var app: Node
var menu: Node
var starts := 0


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
    game = menu.game
    book = game.book
    actor = game.hero


func reload_city() -> void:
    await tap(KEY_F10)
    check(paused and menu.page == menu.Page.PAUSE, "pause before return")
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
    check(not paused and city.growth.dossier.registry.tracking.is_empty(), "fold route before pause")
    await tap(KEY_ESCAPE)
    check(paused, "field escape after route")
    await tap(KEY_ESCAPE)


func districts() -> void:
    await super.districts()
    check(starts == 13 and menu.journal.current.city.level == 7, "new game and twelve title returns")
    print("PASS title, pause and continue through all seven cases")


func _finalize() -> void:
    if DirAccess.dir_exists_absolute(folder):
        for name in DirAccess.get_files_at(folder):
            DirAccess.remove_absolute(folder.path_join(name))
        DirAccess.remove_absolute(folder)
