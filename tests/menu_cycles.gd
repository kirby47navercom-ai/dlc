extends "res://tests/title_revisit.gd"
## Optional soak through visible menu buttons. Uses title_boot's private folder.
## --headless --fixed-fps 240 --script res://tests/menu_cycles.gd -- --loops=120
const Pointer := preload("res://tests/pointer_input.gd")


func wait_frames(count: int) -> void:
    for tick in count:
        await process_frame


func accept() -> void:
    var confirm: Button = menu.get_node("Dialog/Page/Accept")
    check(confirm.is_visible_in_tree() and menu.get_node("Dialog/Page/Cancel").has_focus(),
            "explicit confirmation with Cancel selected")
    if failures:
        return
    await Pointer.hit(confirm)
    await wait_frames(24)


func cycle(index: int) -> void:
    var journal: Journal = menu.journal
    var number := index % Journal.COUNT + 1
    var path := journal.path(number)
    var previous := FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
    await Pointer.hit(menu.items.get_node("Continue"))
    await settle()
    check(menu.game and menu.game.city and menu.game.city.zone == 1, "first click resumes the station")
    if failures:
        return
    var outgoing: int = menu.game.get_instance_id()
    # The legacy fixture visits the station for the first time.
    for line in 20:
        if menu.game.city.mode != menu.game.city.Mode.TALK:
            break
        key(KEY_E)
        await wait_frames(6)
    await wait_frames(12)
    check(menu.game.save_reason().is_empty(), "on the street and free to save")
    if failures:
        return
    key(KEY_F10)
    await wait_frames(20)
    await Pointer.hit(menu.items.get_node("Save"))
    await wait_frames(24)
    check(paused and menu.page == menu.Page.SAVE and menu.saves.visible, "manual saves opened")
    if failures:
        return
    # Even fast headless cycles must write a different generation.
    journal.seconds += 5
    var stamp := int(journal.seconds)
    await Pointer.hit(menu.saves.cards[number])
    if not previous.is_empty():
        await accept()
        if failures:
            return
    var deadline := Time.get_ticks_msec() + 5000
    while menu._writing and Time.get_ticks_msec() < deadline:
        await process_frame
    if menu._writing:
        check(false, "save worker timed out")
        return
    if not previous.is_empty():
        check(FileAccess.get_file_as_bytes(path + ".bak") == previous, "previous manual generation retained")
    await wait_frames(18)
    check(not menu.dialog.visible and journal.inspect(number).state.get("seconds") == stamp, "selected file updated")
    check(FileAccess.get_file_as_bytes(path) == FileAccess.get_file_as_bytes(journal.path(Journal.AUTO)),
            "manual and automatic snapshots match")
    key(KEY_ESCAPE)
    await wait_frames(24)
    await Pointer.hit(menu.items.get_node("Return"))
    await accept()
    await wait_frames(27)
    check(not paused and menu.page == menu.Page.TITLE and not is_instance_id_valid(outgoing), "release prior game")
    check(journal.inspect(Journal.AUTO).state.get("seconds") == stamp, "return retains the saved time")


func run() -> void:
    var count := 12
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--loops="):
            count = clampi(int(arg.trim_prefix("--loops=")), 1, 2000)
    if not launch(seed):
        return
    await settle()
    var completed := 0
    var first_orphans := -1
    for i in count:
        if i % Journal.COUNT == 0:
            var english := i % (2 * Journal.COUNT) >= Journal.COUNT
            app.get_node("Preferences").change("locale", int(english), false)
        await cycle(i)
        if failures:
            break
        completed += 1
        if completed % Journal.COUNT == 0 or completed == count:
            var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
            if first_orphans < 0:
                first_orphans = orphans
            check(orphans <= first_orphans, "no additional detached nodes")
            print("Title ", completed, " static_bytes=", int(Performance.get_monitor(Performance.MEMORY_STATIC)),
                    " resources=", int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
                    " nodes=", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), " orphans=", orphans)
    print("Menu cycles · ", completed, "/", count, " saves and returns, ", failures, " failures")
    if failures:
        quit(1)
        return
    root.close_requested.emit()
