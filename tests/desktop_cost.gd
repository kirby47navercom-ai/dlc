extends "res://tests/field_comfort.gd"
## Optional desktop benchmark. Run without --fixed-fps. Add -- --restored
## for a late-game save with all 33 upgrades. Record both dispatch
## and the worst frame interval. GL loads also include time to the first drawn
## playable session, so spreading work over frames cannot conceal a longer wait.
## These are engine timings. They do not measure controller or display latency.
const Mapping := preload("res://interface/keys/bindings.gd")

var _times := {}
var _loops := 9
var _last := 0
var _peak := 0
var _awaiting_draw := false
var _drawn_at := 0
var _previous_draw := 0
var _draw_peak := 0


func _drawn() -> void:
    var now := Time.get_ticks_usec()
    if _last and _previous_draw:
        _draw_peak = maxi(_draw_peak, now - _previous_draw)
    _previous_draw = now
    if _awaiting_draw and not menu._changing and menu.page == menu.Page.PLAY:
        _drawn_at = now
        _awaiting_draw = false


func _frame() -> void:
    if _last:
        var now := Time.get_ticks_usec()
        _peak = maxi(_peak, now - _last)
        _last = now


func _sample(id: String, us: int) -> void:
    if not _times.has(id):
        _times[id] = []
    _times[id].append(us)


func _press(code: Key, down: bool) -> void:
    key(code, down)
    Input.flush_buffered_events()


func _measure(id: String, action: Callable, release := KEY_NONE) -> void:
    var reload := id == "reload" and DisplayServer.get_name() != "headless"
    if reload:
        _drawn_at = 0
        _awaiting_draw = true
    _draw_peak = 0
    _peak = 0
    _last = Time.get_ticks_usec()
    var start := _last
    action.call()
    var elapsed := Time.get_ticks_usec() - start
    await frames(2)
    if release != KEY_NONE:
        _press(release, false)
    # Include the card update after a background write in the measurement.
    # Neither inspecting a record nor reading journal.current may join it here.
    if menu._writing:
        await wait_for_manual()
    if menu._quick:
        await wait_for_quick()
    await frames(3 if release == KEY_NONE else 7)
    if reload or menu._changing:
        for frame in 24:
            await process_frame
            if not menu._changing and not _awaiting_draw:
                break
        check(not menu._changing, "load completes within the observation window")
    if reload:
        check(_drawn_at > start, "rendered a live session after confirming")
        _sample(id + "/first_draw", _drawn_at - start)
        _awaiting_draw = false
    _last = 0
    if not id.is_empty():
        _sample(id + "/dispatch", elapsed)
        _sample(id + "/peak", _peak)
        if _draw_peak:
            _sample(id + "/draw_gap", _draw_peak)


func _devices(layer: String) -> void:
    await frames(24)
    var pad := app.get_node("Gamepad")
    for turn in _loops + 1:
        for active in [true,false]:
            await _measure(layer if turn else "", pad._select_pad.bind(active))
            check(Mapping.using_pad == active, layer + " changed input device")


func _overwrite(turn: int) -> void:
    var slot := 1 + turn % Journal.COUNT
    await _measure("save_list" if turn else "", menu._show_page.bind(menu.Page.SAVE))
    menu.saves.cards[slot].grab_focus()
    await tap(KEY_ENTER)
    check(menu.dialog.visible and menu.get_node("Dialog/Page/Cancel").has_focus(), "overwrite confirmation")
    await tap(KEY_RIGHT)
    # Force a new generation even on a very fast machine with a one-second clock.
    menu.journal.seconds += 1.0
    var expected := int(menu.journal.seconds)
    await _measure("overwrite" if turn else "", _press.bind(KEY_ENTER, true), KEY_ENTER)
    check(not menu.dialog.visible and menu.saves.cards[slot].has_focus(), "same slot after overwrite")
    for index in [Journal.AUTO, slot]:
        check(menu.saves.entries[index].state.get("seconds", -1) == expected and
                menu.journal.inspect(index).state.get("seconds", -1) == expected, "written card %d" % index)
    await tap(KEY_ESCAPE)


func _reload(turn: int) -> void:
    var measured := turn > 0
    actor.position.x = 4220.0
    await frames(10)
    await _measure("F9" if measured else "", _press.bind(KEY_F9, true), KEY_F9)
    check(menu.dialog.visible,"load confirmation")
    await tap(KEY_RIGHT)
    await _measure("reload" if measured else "", _press.bind(KEY_E, true), KEY_E)
    await current_town()
    check(absf(actor.position.x - 2714.0) < 1.0, "restored street position")
    await _measure("F5" if measured else "", _press.bind(KEY_F5, true), KEY_F5)
    await _measure("pause" if measured else "", _press.bind(KEY_F10, true), KEY_F10)
    check(paused and menu.page == menu.Page.PAUSE, "pause menu")
    await frames(18)
    await _measure("slots" if measured else "", menu._show_page.bind(menu.Page.LOAD))
    check(menu.saves.visible and menu.saves.entries.size() == 8, "all slots")
    await tap(KEY_ESCAPE)
    await _overwrite(turn)
    await _measure("resume" if measured else "", _press.bind(KEY_ESCAPE, true), KEY_ESCAPE)
    check(not paused and menu.page == menu.Page.PLAY, "back to the game")


func _configure() -> bool:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--loops="):
            _loops = clampi(int(arg.trim_prefix("--loops=")), 1, 100)
    if DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return false
    var path := folder.path_join(Journal.LEGACY)
    put(path, '{"version":1,"stage":6,"evidence":31,"solved":7,"x":4400}')
    put(path + ".city", '{"version":1,"level":1,"zone":1,"flags":{}}')
    return true


func play() -> void:
    if not _configure():
        return
    await boot()
    process_frame.connect(_frame)
    if DisplayServer.get_name() != "headless":
        RenderingServer.frame_post_draw.connect(_drawn)
    node_added.connect(_watch_entry)
    await choose("Continue")
    await current_town()
    await _devices("field/ko")
    prefs.change("locale",1)
    await _devices("field/en")
    await tap(KEY_TAB)
    check(city.mode == city.Mode.BOOK, "notebook")
    await _devices("book/en")
    await tap(KEY_ESCAPE)
    city.growth.open()
    await _devices("workshop/en")
    check(city.growth.shop.visible, "workshop")
    prefs.change("locale",0)
    await _devices("workshop/ko")
    await tap(KEY_ESCAPE)
    if "--restored" in OS.get_cmdline_user_args():
        preload("res://tests/scene_soak.gd").restore_progress(city, check)
    actor.position.x = 2714.0
    await frames(24)
    # Prime two distinct generations, including the autosave copied to each slot.
    for generation in 2:
        menu.journal.seconds += 30
        check(city.record.save_game(city.street_position()), "seed autosave")
        await tap(KEY_F5)
        await wait_for_quick()
        for slot in range(1, Journal.COUNT + 1):
            check(menu.journal.store(slot), "seed manual save")
    for turn in _loops + 1:
        await _reload(turn)
        if failures:
            break
    check(alley_entries == 0,"town loads bypass the opening alley")
    node_added.disconnect(_watch_entry)
    process_frame.disconnect(_frame)
    if RenderingServer.frame_post_draw.is_connected(_drawn):
        RenderingServer.frame_post_draw.disconnect(_drawn)
    _report()
    print("Desktop benchmark · %d checks, %d failures" % [checks, failures])
    await close_desktop()


func _report() -> void:
    print("Renderer ", DisplayServer.get_name(), " loops ", _loops, " plus warm-up")
    for id in _times:
        var times: Array = _times[id]
        times.sort()
        var mid: int = times.size() / 2
        var median: float = (times[mid] + times[(times.size() - 1) / 2]) * 0.0005
        print("%s ms median %.3f max %.3f p95 %.3f" % [id, median, times[-1] * .001,
                times[int(times.size() * .95)] * .001])
