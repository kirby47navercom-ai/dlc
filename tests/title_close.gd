extends "res://tests/title_boot.gd"
## Close while the scene reader is still active, before a save is committed.
## Optional -- --close-at=0.3 to check an earlier phase such as media decoding.


func run() -> void:
    if not launch():
        return
    var at := 0.675
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--close-at="):
            at = clampf(float(arg.trim_prefix("--close-at=")), 0.0, 0.97)
    var arrival := menu.get_node("Arrival")
    key(KEY_ENTER)
    var deadline := Time.get_ticks_msec() + 45000
    while arrival.fraction < at and Time.get_ticks_msec() < deadline:
        OS.delay_msec(1)
        await process_frame
    check(not arrival.done and arrival.fraction >= at and menu.get_node("Transit").visible,
            "close at the requested stage")
    root.close_requested.emit()
    deadline = Time.get_ticks_msec() + 4000
    while arrival._reader or not arrival._queued.is_empty():
        if Time.get_ticks_msec() >= deadline:
            check(false, "loading did not stop")
            break
        OS.delay_msec(1)
        await process_frame
    check(menu._closing and not menu.game and not FileAccess.file_exists(menu.journal.path(0)),
            "close without starting an investigation or changing the journal")
    print("Loading interrupted · ", at, ", ", failures, " failures")
    if failures:
        quit(1)
        return
    while Time.get_ticks_msec() < deadline:
        OS.delay_msec(1)
        await process_frame
    push_error("Close timed out while loading")
    quit(1)
