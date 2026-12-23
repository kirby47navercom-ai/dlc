extends "res://tests/title_boot.gd"
## No opening scene preload. Keep the early save in a different chapter
## from the automatic one, as a player returning to a later case would.
const Journal := preload("res://case/journal.gd")
const REEL := "res://art/sd/detective/motion/pull.png"


func put(path: String, value: String) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    check(file != null and file.store_string(value), "write a private record")
    file.close()


func seed() -> void:
    var j := Journal.new(folder)
    var old := folder.path_join(Journal.LEGACY)
    put(old, '{"version":1,"stage":6,"evidence":31,"solved":7,"x":4400}')
    put(old + ".city", '{"version":1,"level":1,"zone":1,"flags":{}}')
    check(j.resume(0) and j.store(2), "town record")
    check(j.begin() and j.store(1), "opening record")
    check(j.resume(2), "start in the town")


func settle() -> void:
    var deadline := Time.get_ticks_msec() + 45000
    while not menu.get_node("Arrival").done or menu._changing:
        if Time.get_ticks_msec() >= deadline:
            check(false, "loading timed out")
            quit(1)
            return
        OS.delay_msec(1)
        await process_frame
    for i in 12:
        await process_frame


func early_record() -> void:
    menu._ask_load(1, menu.journal.inspect(1, true), menu.journal.inspect(Journal.AUTO, true))
    key(KEY_RIGHT)
    key(KEY_ENTER)
    check(menu.get_node("Transit").visible and not menu._changing, "the missing reel must load before promotion")


func run() -> void:
    if not launch(seed):
        return
    var j: Journal = menu.journal
    key(KEY_ENTER)
    await settle()
    check(menu.game and menu.game.city and not ResourceLoader.has_cached(REEL), "town skips opening assets")
    if failures:
        quit(1)
        return
    var town: int = menu.game.get_instance_id()
    var automatic := FileAccess.get_file_as_bytes(j.path(0))
    var opening := FileAccess.get_file_as_bytes(j.path(1))
    key(KEY_F10)
    early_record()
    key(KEY_ESCAPE)
    await settle()
    check(menu.page == menu.Page.PAUSE and menu.game.get_instance_id() == town
            and FileAccess.get_file_as_bytes(j.path(0)) == automatic and not ResourceLoader.has_cached(REEL),
            "a cancelled load leaves the current game and autosave intact")
    # Replacing the manual file must cancel promotion.
    early_record()
    put(j.path(1), "changed while waiting")
    await settle()
    check(menu.dialog.visible and menu.game.get_instance_id() == town and not ResourceLoader.has_cached(REEL)
            and FileAccess.get_file_as_bytes(j.path(0)) == automatic, "recheck both files before switching chapters")
    key(KEY_ESCAPE)
    put(j.path(1) + ".bak", opening.get_string_from_utf8())
    check(j.inspect(1).status == Journal.Status.BACKUP, "only the backup is readable")
    early_record()
    await settle()
    check(j.recovered and menu.game and not menu.game.city and ResourceLoader.has_cached(REEL)
            and FileAccess.get_file_as_bytes(j.path(0)) == opening, "restore the complete opening after reading")
    key(KEY_F10)
    menu._start(2)
    await settle()
    check(menu.game and menu.game.city and not ResourceLoader.has_cached(REEL), "release the reel after returning")
    menu._leave(false)
    await settle()
    var old_auto := FileAccess.get_file_as_bytes(j.path(0))
    menu._new_game()
    key(KEY_RIGHT)
    key(KEY_ENTER)
    check(menu.get_node("Transit").visible, "start over through the same loading card")
    key(KEY_ESCAPE)
    await settle()
    check(not menu.game and FileAccess.get_file_as_bytes(j.path(0)) == old_auto, "cancel before a reset")
    print("Opening stream · ", failures, " failures")
    if failures:
        quit(1)
        return
    root.close_requested.emit()
