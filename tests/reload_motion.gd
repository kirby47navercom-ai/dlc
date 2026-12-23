extends "res://tests/desktop_cost.gd"
## Compare quick and manual reloads with the same 33 restored features.
## Run with a renderer and without --fixed-fps for timings. Headless runs
## check input, positions and progress. Optional -- --loops=5 --reduced.
## Add --sample-memory to log live engine counters after each pair of saves.
const RestoredTown := preload("res://tests/scene_soak.gd")
const QUICK_X := 2714.0
const MANUAL_X := 4650.0
var _rendering := DisplayServer.get_name() != "headless"
var _previous_frame := 0
var _longest := 0
var _play_at := 0
var _visible_at := 0
var _walk_at := 0
var _initial_x := 0.0
var _held := false


func _observe() -> void:
    var now := Time.get_ticks_usec()
    _longest = maxi(_longest, now - _previous_frame)
    _previous_frame = now
    if paused or menu._changing or menu.page != Menu.Page.PLAY or not is_instance_valid(menu.game):
        return
    var x: float = menu.game.city.hero.position.x
    if not _play_at:
        _play_at = now
        _initial_x = x
    if not _visible_at:
        var fade: Control = menu.get_node("Fade")
        if not fade.visible or fade.modulate.a <= 0.001:
            _visible_at = now
    if _held and not _walk_at and x > _initial_x + 0.1:
        _walk_at = now


func _confirm(label: String, target: float) -> void:
    var old: int = game.get_instance_id()
    _longest = 0
    _play_at = 0
    _visible_at = 0
    _walk_at = 0
    _held = false
    if _rendering:
        RenderingServer.frame_post_draw.connect(_observe)
    var start := Time.get_ticks_usec()
    _previous_frame = start
    _press(KEY_ENTER, true)
    _press(KEY_ENTER, false)
    for tick in 150:
        await process_frame
        if not _rendering:
            _observe()
        if _play_at and not _held:
            _held = true
            _press(KEY_D, true)
        if _walk_at and _visible_at:
            break
    if _rendering:
        RenderingServer.frame_post_draw.disconnect(_observe)
    if _held:
        _press(KEY_D, false)
    check(_play_at > start and _walk_at > _play_at and _visible_at >= _play_at,
            "a new direction works on the first playable frame and the overlay clears")
    if failures:
        return
    check(absf(_initial_x - target) < 1, "loaded the chosen pavement, before walking")
    if prefs.values.motion:
        check(_visible_at == _play_at, "reduced motion skips the reveal from the first playable frame")
    if _rendering and not label.is_empty():
        _sample(label + "/first_draw", _play_at - start)
        _sample(label + "/motion", _walk_at - start)
        _sample(label + "/visible", _visible_at - start)
        _sample(label + "/longest", _longest)
    await current_town()
    check(game.get_instance_id() != old and actor.position.x > target + 0.1, "walked in new session")
    check(menu.saves.entries.is_empty(), "no hidden save cards retained after loading")
    check(menu.session.get_child_count() == 1 and game.get_parent() == menu.session and
            not menu._retiring and not menu._incoming, "only the selected session remains alive")
    check(not menu.get_node("Fade").visible, "reveal no longer covers the field")
    check(city.record.level == 7 and city.state.resonance() == 3, "all repairs restored")
    check_closed_panels()


func _trial(manual: bool, measured: bool) -> void:
    # Include disposal of the two most frequently used panels.
    await tap(KEY_TAB)
    await frames(24)
    check(city.mode == city.Mode.BOOK, "notebook opened")
    await tap(KEY_ESCAPE)
    await frames(24)
    city.growth.open()
    await frames(32)
    check(city.growth.workshop_open(), "workshop opened")
    await tap(KEY_ESCAPE)
    await frames(24)
    check(game.save_reason().is_empty(), "free to save after visiting both panels")
    if manual:
        await tap(KEY_F10)
        await choose("Load")
        await frames(22)
        check(menu.saves.visible and menu.saves.entries.size() == 8, "manual list is ready")
        menu.saves.cards[5].grab_focus()
        await tap(KEY_ENTER)
    else:
        await tap(KEY_F9)
    check(menu.dialog.visible and menu.get_node("Dialog/Page/Cancel").has_focus(), "safe default")
    await tap(KEY_RIGHT)
    await frames(10)
    check(menu.get_node("Dialog/Page/Accept").has_focus(), "ready to confirm")
    if failures:
        return
    var label := "manual" if manual else "quick"
    await _confirm(label if measured else "", MANUAL_X if manual else QUICK_X)


# Always sample at the same quick-save position, outside the timing window.
# These counters include the running street. Process memory is measured separately.
func _live_memory(pair: int) -> void:
    print("Live pair ", pair, " static_bytes=", int(Performance.get_monitor(Performance.MEMORY_STATIC)),
            " texture_bytes=", int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)),
            " nodes=", get_node_count(), " orphans=", int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
            " resources=", int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)))


func play() -> void:
    if not _configure():
        return
    await boot()
    if "--reduced" in OS.get_cmdline_user_args():
        prefs.change("motion", 1)
    await choose("Continue")
    await current_town()
    RestoredTown.restore_progress(city, check)
    for generation in 2:
        menu.journal.seconds += 30
        actor.position.x = MANUAL_X
        await frames(20)
        check(city.record.save_game(city.street_position()), "record late-game street")
        for slot in range(1, Journal.COUNT + 1):
            check(menu.journal.store(slot), "populate manual slots")
        actor.position.x = QUICK_X
        await frames(20)
        await tap(KEY_F5)
        # The backup belongs to the completed write, not the key release.
        await wait_for_quick()
    for slot in range(Journal.QUICK + 1):
        check(FileAccess.file_exists(menu.journal.path(slot) + ".bak"), "two generations of slot %d" % slot)
    var sample_memory := "--sample-memory" in OS.get_cmdline_user_args()
    for turn in _loops + 1:
        for manual in [true, false]:
            if failures:
                break
            await _trial(manual, turn > 0)
        if failures:
            break
        if sample_memory:
            _live_memory(turn)
    if _rendering:
        check(_times.size() == 8, "all timing groups for both save methods")
        for samples: Array in _times.values():
            check(samples.size() == _loops, "one sample per measured trial")
        _report()
    print("Reload motion · %d checks, %d failures" % [checks, failures])
    await close_desktop()
