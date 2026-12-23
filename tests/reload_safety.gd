extends "res://tests/field_comfort.gd"
## Exercise the frame boundaries during a real F9 replacement. A close request
## must not write an outgoing hero, or an actor still waiting for the street.
var close_step := 2
var previous_hash := ""
var expected: Dictionary


func _stroke(code: Key) -> void:
    for pressed in [true, false]:
        key(code, pressed)
        Input.flush_buffered_events()


func reload_street(interrupt: bool) -> void:
    actor.position.x = 1470.0
    await frames(20)
    var old_id: int = game.get_instance_id()
    var retired: Array = [city.notebook,city.machines,city.growth.shop,city.growth.redaction,
            city.growth.press,city.growth.dossier.spread,city.growth.games]
    await frames(3)
    await tap(KEY_F9)
    check(paused and menu.dialog.visible, "F9 requires confirmation")
    await tap(KEY_RIGHT)
    _stroke(KEY_ENTER)
    check(menu._changing, "handoff starts only after confirming")
    var step := 0
    while menu._changing and step < 12:
        check(paused and menu.session.get_child_count() <= 1, "one paused input owner")
        var cover: ColorRect = menu.get_node("Fade")
        check(cover.visible and cover.modulate.a >= menu.dialog.get_node("Shade").color.a - 0.01,
                "the bright paper behind the confirmation stays dim through the handoff")
        if interrupt and step == close_step:
            root.close_requested.emit()
            check(menu._quit_after_load, "window close queued for the incoming save")
        if not interrupt and step == 1:
            root.focus_exited.emit()
        for code in [KEY_E, KEY_TAB, KEY_F5, KEY_F9, KEY_ESCAPE]:
            _stroke(code)
        check(not menu.dialog.visible, "repeated input cannot open another confirmation")
        step += 1
        await process_frame
    # At low rates the handoff can finish one stage earlier. Deliver
    # the same close event on the first playable frame in that case.
    if interrupt and step == close_step and not menu._changing:
        root.close_requested.emit()
    check(not menu._changing and step < 12, "finite handoff")
    check(not menu._incoming and not menu._retiring and not is_instance_id_valid(old_id),
            "no detached session is retained")
    for panel in retired:
        check(not is_instance_valid(panel), "closed panel released with its old session")
    var journal = menu.journal
    check(journal.inspect(Journal.AUTO).state == expected, "only selected record in autosave")
    check(journal.inspect(Journal.QUICK).state == expected, "no F5 during handoff")
    check(FileAccess.get_sha256(journal.path(Journal.AUTO) + ".bak") == previous_hash,
            "last progress remains in the backup")
    if interrupt:
        check(menu._closing and not menu.game, "normal close after committing the load")
        return
    var arriving = menu.game.city
    check(arriving.get_node("Effects/Light").color.is_equal_approx(arriving._light),
            "a load does not layer the tram flash over the desktop reveal")
    check(paused and menu.page == menu.Page.PAUSE, "lost focus pauses the incoming session")
    # There is a playable image before the first floor contact. An immediate
    # save or window close must not silently exchange this spot for the gate.
    check(not arriving.hero.is_on_floor() and arriving.hero.on_restored_pavement(),
            "verified sidewalk before the first physics update")
    check(menu.game.save_reason().is_empty() and arriving.street_position(true) == Journal.City.street_point(expected.city),
            "a paused resume can keep the selected pavement")
    check(menu.game.checkpoint() and journal.inspect(Journal.AUTO).state == expected,
            "closing as soon as the street appears preserves the loaded mark")
    check(FileAccess.get_sha256(journal.path(Journal.AUTO) + ".bak") == previous_hash,
            "an unchanged arrival does not rotate the pre-load backup twice")
    root.focus_entered.emit()
    await frames(4)
    await tap(KEY_ESCAPE)
    await current_town()
    check(not actor.on_restored_pavement(), "normal floor detection takes over after motion resumes")
    check(not paused and game.get_instance_id() != old_id and absf(actor.position.x - 4650.0) < 1.0,
            "fresh investigation at the selected location")
    check(not menu.get_node("Fade").visible, "transition stops intercepting clicks")
    check_closed_panels()


func continue_street() -> void:
    check(menu.items.get_node("Continue").has_focus(), "legacy town offers Continue")
    _stroke(KEY_ENTER)
    check(menu._changing and paused and menu.rail.visible and menu._incoming,
            "the selected title stays visible during construction")
    var start: float = menu.journal.seconds
    for i in 8:
        if not menu._changing:
            break
        for keycode in [KEY_TAB, KEY_F9, KEY_ENTER, KEY_ESCAPE]:
            _stroke(keycode)
        check(not menu.dialog.visible and paused and menu.journal.seconds == start, "title owns the transition")
        await process_frame
    check(not menu._changing and menu.page == menu.Page.PLAY and menu.session.get_child_count() == 1,
            "Continue delivers a single live game")
    await current_town()
    check_closed_panels()


func play() -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--close-step="):
            close_step = clampi(arg.trim_prefix("--close-step=").to_int(), 0, 3)
    if DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return
    var path := folder.path_join(Journal.LEGACY)
    put(path, '{"version":1,"stage":6,"evidence":31,"solved":7,"x":4400}')
    put(path + ".city", '{"version":1,"level":1,"zone":1,"flags":{}}')
    await boot()
    await continue_street()
    actor.position.x = 4650.0
    await frames(20)
    await tap(KEY_F5)
    var journal = menu.journal
    expected = journal.inspect(Journal.QUICK).state
    previous_hash = FileAccess.get_sha256(journal.path(Journal.AUTO))
    await reload_street(false)
    prefs.change("motion", 1)
    await reload_street(true)
    print("Reload safety · step %d, %d checks, %d failures" % [close_step, checks, failures])
    if failures:
        quit(1)
        return
    var deadline := Time.get_ticks_msec() + 2500
    while Time.get_ticks_msec() < deadline:
        OS.delay_msec(1)
        await process_frame
    push_error("Close timed out after a live reload")
    quit(1)
