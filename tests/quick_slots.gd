extends "res://tests/front_end.gd"
## Exercise the title and both generations of a fast slot without a player profile.
const Mouse := preload("res://tests/pointer_input.gd")


func put(path: String, value: String) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    check(file != null and file.store_string(value), "fixture")
    file.close()


func single_ribbon(active: Button, idle: Button) -> void:
    check(active.has_focus() and active.get_theme_stylebox("hover") == active.get_theme_stylebox("focus")
            and active.get_theme_stylebox("focus") != active.get_theme_stylebox("normal"),
            "only the focused command wears the green ribbon")
    check(idle.get_theme_stylebox("hover") == idle.get_theme_stylebox("normal")
            and idle.get_theme_color("font_hover_color") == idle.get_theme_color("font_color"),
            "a resting pointer cannot paint a second command")


func identify(index: int, action: String, location: String) -> void:
    var record: Dictionary = menu.journal.inspect(index)
    var title: Label = menu.get_node("Dialog/Page/Title")
    var body: Label = menu.get_node("Dialog/Page/Body")
    check(menu.dialog.visible and menu.get_node("Dialog/Page/Cancel").has_focus(), action + " defaults to cancel")
    check(action in title.text and location in body.text and menu.journal.summary(record).date in body.text,
            action + " identifies the selected record")
    check(body.get_line_count() == 2, "location and warning fit two lines")
    single_ribbon(menu.get_node("Dialog/Page/Cancel"), menu.get_node("Dialog/Page/Accept"))


func interrupted_delete(index: int, cause: String) -> void:
    await frames(18)
    var accept_button: Button = menu.get_node("Dialog/Page/Accept")
    var at := Mouse.center(accept_button)
    var press := InputEventMouseButton.new()
    press.position = at
    press.button_index = MOUSE_BUTTON_LEFT
    press.button_mask = MOUSE_BUTTON_MASK_LEFT
    press.pressed = true
    root.push_input(press, true)
    await frames(2)
    check(accept_button.button_pressed, "delete was armed")
    if cause == "outside release":
        # No intermediate motion event. The up position must still count.
        press.position = Mouse.center(menu.get_node("Dialog/Page/Cancel"))
    elif cause == "blur":
        root.focus_exited.emit()
        await frames(3)
        root.focus_entered.emit()
    else:
        var motion := InputEventMouseMotion.new()
        motion.position = at + Vector2.RIGHT
        motion.relative = Vector2.RIGHT
        root.push_input(motion, true)
    await frames(3)
    press.pressed = false
    press.button_mask = 0
    root.push_input(press, true)
    await frames(3)
    check(FileAccess.file_exists(menu.journal.path(index)) and menu.dialog.visible
            and menu.get_node("Dialog/Page/Cancel").has_focus(),
            "a late release cannot delete a record after %s" % cause)


func remove_path(index: int) -> void:
    var card: Button = menu.saves.cards[index]
    var button: Button = menu.saves.get_node("Delete")
    var start := Mouse.center(card)
    for step in 9:
        var motion := InputEventMouseMotion.new()
        motion.position = start.lerp(Mouse.center(button),step / 8.0)
        motion.relative = Vector2(13,3)
        root.push_input(motion, true)
        await process_frame
    check(menu.saves.selected == index and card.get_global_rect().encloses(button.get_global_rect()),
            "the pointer path to Delete stays on the chosen save")
    check(card.get_node("Date").get_global_rect().end.x < button.get_global_rect().position.x,
            "Delete leaves the visible date clear")
    var stamp: Label = card.get_node("Date")
    var hint: Control = button.get_node("Hint")
    check(stamp.get_theme_font_size("font_size") >= 20 and stamp.get_line_count() == 1,
            "the full timestamp stays legible at the smallest window size")
    check(button.get_global_rect().encloses(hint.get_global_rect()) and hint.scale == Vector2.ONE,
            "the entire delete caption and key fit the hit area at native scale")
    await Mouse.hit(button)
    check(menu.dialog.visible and menu.saves.selected == index and menu.get_node("Dialog/Page/Cancel").has_focus(),
            "click opens a reversible prompt for the same save")
    for cause in ["blur", "lost pointer capture", "outside release"]:
        await interrupted_delete(index, cause)
    await tap(KEY_ESCAPE)
    await frames(15)
    check(card.has_focus(), "cancel deletion returns to the record")


func hold_edge(button: Button, blur := false, return_on_up := false) -> void:
    var at := button.get_global_transform_with_canvas() * Vector2(button.size.x / 2, button.size.y - 2)
    var press := InputEventMouseButton.new()
    press.position = at
    press.button_index = MOUSE_BUTTON_LEFT
    press.button_mask = MOUSE_BUTTON_MASK_LEFT
    press.pressed = true
    root.push_input(press, true)
    check(button.button_pressed, "visible lower edge can start a press")
    await create_timer(0.07).timeout
    if blur:
        root.focus_exited.emit()
        await frames(2)
        root.focus_entered.emit()
    else:
        var still := InputEventMouseMotion.new()
        still.position = at
        still.button_mask = MOUSE_BUTTON_MASK_LEFT
        root.push_input(still, true)
        check(button.get_global_rect().has_point(at), "the button remains beneath the held pointer")
        if return_on_up:
            # The final movement back to the card is missing. Only the
            # release carries the actual end of this drag.
            var outside := InputEventMouseMotion.new()
            outside.position = Vector2(8, 8)
            outside.relative = outside.position - at
            outside.button_mask = MOUSE_BUTTON_MASK_LEFT
            root.push_input(outside, true)
    await frames(2)
    press.pressed = false
    press.button_mask = 0
    root.push_input(press, true)


func press_during_reveal() -> void:
    menu._show_page(Menu.Page.SAVE)
    await create_timer(0.04).timeout
    await hold_edge(menu.saves.cards[3])
    check(menu.dialog.visible and menu.saves.selected == 3, "select slot while the list is entering")
    if menu.dialog.visible:
        await create_timer(0.04).timeout
        await hold_edge(menu.get_node("Dialog/Page/Cancel"))
        check(not menu.dialog.visible and menu.page == Menu.Page.SAVE, "cancel while entering")
        if menu.dialog.visible:
            await tap(KEY_ESCAPE)
    await create_timer(0.30).timeout
    var clicks := [0]
    var count := func(): clicks[0] += 1
    var occupied: Button = menu.saves.cards[3]
    occupied.pressed.connect(count)
    await hold_edge(occupied, false, true)
    occupied.pressed.disconnect(count)
    check(clicks[0] == 1 and menu.dialog.visible and menu.saves.selected == 3,
            "releasing back inside the original card activates it exactly once")
    if menu.dialog.visible:
        await hold_edge(menu.get_node("Dialog/Page/Cancel"), false, true)
        check(not menu.dialog.visible, "the same drag can return to Cancel")
    var before: Dictionary = menu.journal.revision(1)
    await hold_edge(menu.saves.cards[1], true)
    check(menu.journal.revision(1) == before and not menu.dialog.visible,
            "an old release after a window switch cannot fill an empty slot")
    var press := InputEventMouseButton.new()
    press.position = Mouse.center(menu.saves.cards[1])
    press.button_index = MOUSE_BUTTON_LEFT
    press.button_mask = MOUSE_BUTTON_MASK_LEFT
    press.pressed = true
    root.push_input(press, true)
    await tap(KEY_ENTER)
    await wait_for_manual()
    check(menu.journal.inspect(1).status == Journal.Status.READY, "keyboard writes while the button is held")
    press.pressed = false
    press.button_mask = 0
    root.push_input(press, true)
    await frames(3)
    check(not menu.dialog.visible, "a late release cannot ask to overwrite the save just made")
    check(menu.journal.erase(1), "remove mixed press fixture")
    await tap(KEY_ESCAPE)


func _instant_key(code: Key) -> void:
    key(code, true)
    key(code, false)
    Input.flush_buffered_events()


func quick_during_pause() -> void:
    var records: Journal = menu.journal
    var replacement := records.inspect(Journal.QUICK).state as Dictionary
    replacement.seconds += 900
    var update := JSON.stringify(replacement, "", true, true)
    for index in [Journal.QUICK, Journal.AUTO]:
        var path := records.path(index)
        var original := FileAccess.get_file_as_string(path)
        # This signal falls between F9 reading the record and drawing the
        # question. Emulate a sync that lands in precisely that interval.
        menu.rail.visibility_changed.connect(put.bind(path, update), CONNECT_ONE_SHOT)
        await tap(KEY_F9)
        check(menu.dialog.visible and FileAccess.get_file_as_string(path) == update, "file replaced while opening pause")
        var auto := records.revision(Journal.AUTO)
        await accept()
        check(menu.game == game and paused and menu.page == Menu.Page.PAUSE and menu.dialog.visible
                and not menu.get_node("Dialog/Page/Accept").visible and records.revision(Journal.AUTO) == auto
                and FileAccess.get_file_as_string(path) == update, "F9 protects the record originally shown %d" % index)
        put(path, original)
        await tap(KEY_ESCAPE)
        await tap(KEY_ESCAPE)
        check(not paused and menu.page == Menu.Page.PLAY, "resume after changed record warning")


func quick_followup() -> void:
    var records: Journal = menu.journal
    var quick := records.path(Journal.QUICK)
    var previous := FileAccess.get_file_as_bytes(quick)
    records.seconds += 37
    var stamp := int(records.seconds)
    _instant_key(KEY_F5)
    _instant_key(KEY_F9)
    check(not menu._quick and menu.dialog.visible and menu.get_node("Dialog/Page/Cancel").has_focus() and
            records.inspect(Journal.QUICK).state.seconds == stamp and FileAccess.get_file_as_bytes(quick + ".bak") == previous,
            "same-frame F9 offers the mark just made by F5")
    _instant_key(KEY_ESCAPE)
    check(DirAccess.make_dir_absolute(quick + ".tmp") == OK, "block only the next quick write")
    records.seconds += 12
    _instant_key(KEY_F5)
    _instant_key(KEY_F9)
    check(not menu._quick and not menu.dialog.visible and "실패" in menu.get_node("Toast/Text").text
            and records.inspect(Journal.QUICK).state.seconds == stamp, "failed F5 never offers a stale mark as new")
    _instant_key(KEY_F5)
    root.close_requested.emit()
    check(not menu._closing and menu.game == game and "실패" in menu.get_node("Toast/Text").text,
            "closing the window reports a failed F5 first")
    check(DirAccess.remove_absolute(quick + ".tmp") == OK, "restore quick save access")
    _instant_key(KEY_F5)
    await wait_for_quick()
    check(records.inspect(Journal.QUICK).state.seconds == stamp + 12, "next F5 retries without leaving pause")


func during_write() -> void:
    var source: Journal = menu.journal
    await choose("Save")
    await frames(24)
    check(menu.saves.selected == 1 and source.revision(1).is_empty(), "clear destination for immediate input")
    _instant_key(KEY_ENTER)
    check(menu._writing != null and not menu.dialog.visible, "submitting an empty slot returns before completion")
    _instant_key(KEY_RIGHT)
    await wait_for_manual()
    check(menu.saves.selected == 2 and menu.saves.cards[2].has_focus()
            and not menu.saves.entries[1].state.is_empty(), "completion does not steal the next selection")

    _instant_key(KEY_LEFT)
    _instant_key(KEY_ENTER)
    check(menu.dialog.visible, "explicit overwrite after writing")
    _instant_key(KEY_RIGHT)
    _instant_key(KEY_ENTER)
    # A new key arrives in the same event batch as Accept. Never block to
    # refresh, lose the action, or approve the next dialog automatically.
    _instant_key(KEY_DOWN)
    _instant_key(KEY_ENTER)
    await wait_for_manual()
    check(menu.dialog.visible and menu.saves.selected == 3 and menu.get_node("Dialog/Page/Cancel").has_focus(),
            "another occupied slot still opens its own confirmation")
    _instant_key(KEY_ESCAPE)
    _instant_key(KEY_RIGHT)
    check(menu.saves.selected == 4, "different empty slot")
    _instant_key(KEY_ENTER)
    _instant_key(KEY_DOWN)
    _instant_key(KEY_ENTER)
    check(menu.saves.selected == 6 and menu._after_write.is_valid(), "queue one more empty slot before Back")
    var back := InputEventMouseButton.new()
    back.button_index = MOUSE_BUTTON_RIGHT
    back.pressed = true
    root.push_input(back, true)
    back.pressed = false
    root.push_input(back, true)
    await wait_for_manual()
    check(menu.page == Menu.Page.PAUSE and not menu.dialog.visible
            and FileAccess.get_file_as_bytes(source.path(4)) == FileAccess.get_file_as_bytes(source.path(0))
            and source.inspect(6).status == Journal.Status.EMPTY,
            "right-click Back keeps the active save, cancels the queued one and leaves exactly once")
    check(source.erase(1) and source.erase(4), "clear immediate input fixtures")


func save_page_clicks() -> void:
    var journal: RefCounted = menu.journal
    var save: Button = menu.items.get_node("Save")
    await frames(20)
    # The right half of Save sits over the first manual slot.
    var at := Mouse.center(save) + Vector2(72, 0)
    var before: Dictionary = journal.revision(1)
    await Mouse.send(self, at)
    await Mouse.send(self, at + Vector2.RIGHT)
    check(menu.page == Menu.Page.SAVE and not menu.dialog.visible and journal.revision(1) == before,
            "double-clicking Save opens the list without writing the slot below")
    if menu.dialog.visible:
        await tap(KEY_ESCAPE)
    await frames(22)
    var third: Button = menu.saves.cards[3]
    var third_hash: Dictionary = journal.revision(3)
    await Mouse.hit(third)
    await frames(22)
    var cancel: Button = menu.get_node("Dialog/Page/Cancel")
    at = Mouse.center(cancel)
    check(menu.dialog.visible and third.get_global_rect().has_point(at), "Cancel covers slot three")
    await Mouse.send(self, at)
    await Mouse.send(self, at + Vector2.ONE)
    check(not menu.dialog.visible and journal.revision(3) == third_hash,
            "the second Cancel cannot choose a card or its Delete button")
    if menu.dialog.visible:
        await tap(KEY_ESCAPE)
    await tap(KEY_ESCAPE)


func confirm_without_moving(button: Button) -> void:
    var at := Mouse.center(button)
    var press := InputEventMouseButton.new()
    press.position = at
    press.button_index = MOUSE_BUTTON_LEFT
    press.button_mask = MOUSE_BUTTON_MASK_LEFT
    press.pressed = true
    root.push_input(press, true)
    await process_frame
    # A stationary hover refresh can arrive without the physical button mask.
    var still := InputEventMouseMotion.new()
    still.position = at
    root.push_input(still, true)
    await process_frame
    press.pressed = false
    press.button_mask = 0
    root.push_input(press, true)
    await process_frame


func cover_slot_four() -> void:
    var journal: RefCounted = menu.journal
    check(journal.store(4), "prepare overlapping slot")
    var accept_button: Button = menu.get_node("Dialog/Page/Accept")
    for writing in [false, true]:
        prefs.change("locale",int(writing),false)
        prefs.change("motion",int(writing),false)
        await choose("Save" if writing else "Load")
        await frames(46)
        await remove_path(4 if writing else Journal.QUICK)
        var card: Button = menu.saves.cards[4]
        var overlap := card.get_global_rect().intersection(accept_button.get_global_rect())
        var at := overlap.position + overlap.size * Vector2(0.22, 0.5)
        var auto := FileAccess.get_sha256(journal.path(0))
        var manual := FileAccess.get_sha256(journal.path(4))
        await Mouse.send(self, at)
        await Mouse.send(self, at + Vector2(2, 1))
        check(menu.dialog.visible and paused and menu.saves.selected == 4,
                "double click on slot four never confirms its own prompt")
        check(auto == FileAccess.get_sha256(journal.path(0)) and manual == FileAccess.get_sha256(journal.path(4)),
                "no change to automatic or manual record")
        if not menu.dialog.visible:
            quit(1)
            return
        identify(4, "Overwrite Slot 04" if writing else "04번 기록 불러오기",
                "Post Office Alley" if writing else "우체국 하역 골목")
        if writing:
            await snap("confirm_overwrite")
            var writes := []
            var posted := func(): writes.append(journal.revision(4))
            journal.saved.connect(posted)
            await confirm_without_moving(accept_button)
            check(not menu.dialog.visible and menu.page == Menu.Page.SAVE,
                    "stationary pointer refresh preserves a deliberate press on overwrite")
            if menu.dialog.visible:
                await tap(KEY_ESCAPE)
            else:
                # Deliver the second click immediately. A fixed-fps test can
                # advance past the whole double-click interval while I/O runs.
                await Mouse.send(self, Mouse.center(accept_button))
                await wait_for_manual()
                check(not menu.dialog.visible and writes.size() == 1 and journal.revision(4) == writes[0],
                        "repeating a confirmation cannot reopen slot four")
                if menu.dialog.visible:
                    await tap(KEY_ESCAPE)
            journal.saved.disconnect(posted)
        else:
            await frames(16)
            await snap("confirm_load")
            await frames(24)
            var hover := InputEventMouseMotion.new()
            hover.position = at + Vector2(4, 1)
            hover.relative = Vector2(2, 0)
            root.push_input(hover, true)
            check(accept_button.has_focus(), "after the double-click interval the covered area responds to hover")
            await tap(KEY_LEFT)
            await tap(KEY_RIGHT)
            single_ribbon(accept_button, menu.get_node("Dialog/Page/Cancel"))
            await tap(KEY_LEFT)
            single_ribbon(menu.get_node("Dialog/Page/Cancel"), accept_button)
            await tap(KEY_ESCAPE)
            check(card.has_focus(), "cancel back to slot four")
        await tap(KEY_ESCAPE)
    prefs.change("locale",0,false)
    prefs.change("motion",0,false)
    check(journal.erase(4), "remove temporary fourth slot")


func replace_while_confirming(path: String, replacement: String) -> void:
    root.focus_exited.emit()
    put(path, replacement)
    var disk := FileAccess.get_sha256(path)
    root.focus_entered.emit()
    await frames(3)
    await accept()
    check(FileAccess.file_exists(path) and FileAccess.get_sha256(path) == disk,
            "an earlier confirmation cannot modify the replaced save")
    check(menu.dialog.visible and not menu.get_node("Dialog/Page/Accept").visible and
            menu.get_node("Dialog/Page/Title").tr(menu.get_node("Dialog/Page/Title").text)
            in ["저장 기록 변경","Save Data Changed"], "explain why the action stopped")
    await tap(KEY_ESCAPE)


func changed_before_click(path: String) -> void:
    var before := FileAccess.get_file_as_string(path)
    var target: Button = menu.saves.cards[5]
    check(Journal.Slot.clear(path), "simulate a slot removed while the list is open")
    await click(target)
    check(not FileAccess.file_exists(path) and menu.dialog.visible and
            not menu.get_node("Dialog/Page/Accept").visible, "a stale card cannot silently create a new save")
    await tap(KEY_ESCAPE)
    check(target.has_focus() and menu.saves.entries[5].status == Journal.Status.EMPTY, "keep the empty slot selected")
    check(not menu.saves.get_node("Playtime").visible, "an empty destination cannot show another file's time")
    root.focus_exited.emit()
    put(path, '{"version":99}')
    root.focus_entered.emit()
    await frames(4)
    check(target.disabled and menu.saves.selected != 5, "a protected replacement becomes unavailable on return")
    var back: Button = menu.get_node("Folio/Back")
    back.grab_focus()
    put(path, before)
    root.focus_entered.emit()
    await frames(4)
    check(back.has_focus() and not target.disabled, "refresh keeps Back selected")
    target.grab_focus()
    var update: Dictionary = JSON.parse_string(before)
    update.seconds += 1
    put(path, JSON.stringify(update))
    await tap(KEY_DELETE)
    check(menu.dialog.visible and not menu.get_node("Dialog/Page/Accept").visible and
            menu.saves.entries[5].state.seconds == update.seconds, "Delete cannot target a replacement")
    await tap(KEY_ESCAPE)
    put(path,before)
    root.focus_entered.emit()
    await frames(4)


func changed_auto_on_page(automatic: String, replacement: String) -> void:
    var cards: Array = menu.saves.cards
    var journal: Journal = menu.journal
    for suffix: String in ["", ".bak"]:
        var changed := automatic + suffix
        var before := FileAccess.get_file_as_string(changed) if FileAccess.file_exists(changed) else ""
        put(changed, replacement)
        await click(cards[1])
        await wait_for_manual()
        check(menu.dialog.visible and not menu.get_node("Dialog/Page/Accept").visible
                and FileAccess.get_file_as_string(changed) == replacement and journal.revision(1).is_empty(),
                "an empty destination cannot silently replace a changed automatic generation " + suffix)
        if before.is_empty():
            check(DirAccess.remove_absolute(changed) == OK, "clear temporary automatic backup")
        else:
            put(changed, before)
        await tap(KEY_ESCAPE)


func changed_records() -> void:
    var journal: RefCounted = menu.journal
    check(journal.store(5), "set aside slot five")
    var file: String = journal.path(5)
    var update: Dictionary = journal.inspect(5).state
    update.seconds += 90
    var other := JSON.stringify(update, "", true, true)
    var auto: String = journal.path(Journal.AUTO)
    var original := FileAccess.get_file_as_string(auto)
    await choose("Save")
    await changed_auto_on_page(auto, other)
    await changed_before_click(file)
    await click(menu.saves.cards[5])
    await replace_while_confirming(file, other)
    check(menu.saves.entries[5].state.seconds == update.seconds and menu.saves.cards[5].has_focus(),
            "refresh slot details and selection")
    var clock: Label = menu.saves.get_node("Playtime")
    check(clock.visible and clock.text == menu.saves.duration(int(update.seconds)) and
            clock.text != menu.saves.duration(int(menu.saves.entries[0].state.seconds)),
            "the save page shows the selected manual record's own play time")
    await tap(KEY_DELETE)
    await replace_while_confirming(file + ".bak", original)
    check(FileAccess.get_file_as_string(file) == other, "changing only the backup also cancels deletion")
    await tap(KEY_ESCAPE)
    check(journal.erase(5), "remove changed fixture")
    prefs.change("locale",1,false)
    await tap(KEY_F9)
    await replace_while_confirming(auto, other)
    check(paused and menu.game == game and menu.page == Menu.Page.PAUSE, "changed autosave cancels quickload")
    prefs.change("locale",0,false)
    put(auto, original)
    var backup := auto + ".bak"
    var prior := FileAccess.get_file_as_string(backup) if FileAccess.file_exists(backup) else ""
    var newer := '{"version":99}'
    put(backup, newer)
    await tap(KEY_F9)
    check(paused and not menu.dialog.visible and "보호" in menu.get_node("Toast/Text").text
            and FileAccess.get_file_as_string(backup) == newer,
            "a new backup blocks a second quickload even when the primary was previewed")
    if prior.is_empty():
        check(DirAccess.remove_absolute(backup) == OK, "remove newer backup fixture")
    else:
        put(backup, prior)
    await tap(KEY_F9)
    check(menu.dialog.visible and menu.get_node("Dialog/Page/Cancel").has_focus(),
            "quickload becomes available as soon as the backup is restored")
    await tap(KEY_ESCAPE)


func quick_warnings(path: String) -> void:
    var notice: Label = menu.get_node("Toast/Text")
    await tap(KEY_F9)
    check("없다" in notice.text and not menu.dialog.visible, "empty quick slot")
    put(path,'{"version":99}')
    prefs.change("locale",1,false)
    await tap(KEY_F9)
    check("protected" in notice.tr(notice.text) and menu.get_node("Toast").position.x > 0,
            "a protected quicksave is not reported missing")
    put(path,"{broken")
    await tap(KEY_F9)
    check("damaged" in notice.tr(notice.text) and not FileAccess.file_exists(path + ".bak"),
            "a damaged quicksave explains why it cannot load")
    prefs.change("locale",0,false)


func play() -> void:
    if DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return
    await boot()
    var journal: RefCounted = menu.journal
    var settings: Button = menu.items.get_node("Options")
    check("Settings" in settings.tr(settings.text), "English speakers can find settings on a fresh start")
    var load_button: Button = menu.items.get_node("Load")
    var auto: String = journal.path(0)
    var quick: String = journal.path(Journal.QUICK)
    var manual: String = journal.path(3)
    check(load_button.visible and load_button.disabled and not journal.can_load(), "empty")
    await click(load_button)
    check(menu.page == Menu.Page.TITLE and not load_button.has_focus(), "disabled to mouse")
    await tap(KEY_TAB)
    check(menu.items.get_node("Options").has_focus(), "disabled to Tab")
    single_ribbon(settings, menu.items.get_node("New"))
    await quick_warnings(quick)
    put(manual, '{"version":87}')
    put(auto + ".tmp", '{"version":2}')
    root.focus_entered.emit()
    await frames(4)
    check(load_button.disabled and not journal.can_load(), "unreadable and temp files are not saves")
    check(menu.items.get_node("Manage").visible and not load_button.visible,"only damaged quicksave exposes management")
    await choose("Manage")
    await frames(18)
    check(menu.page == Menu.Page.LOAD and menu.saves.selected == Journal.QUICK
            and menu.saves.get_node("Delete").visible and menu.saves.cards[3].disabled, "focus the damaged slot and protect newer saves")
    await tap(KEY_DELETE)
    check(menu.dialog.visible and menu.get_node("Dialog/Page/Cancel").has_focus(), "deletion still needs confirmation")
    await tap(KEY_ESCAPE)
    await tap(KEY_ESCAPE)
    await frames(18)
    check(menu.page == Menu.Page.TITLE and FileAccess.get_file_as_string(quick) == "{broken", "cancel preserves the damaged file")
    await tap(KEY_F9)
    check(not menu.dialog.visible and menu.game == null and "손상" in menu.get_node("Toast/Text").text,
            "no load of damaged data")
    check(DirAccess.remove_absolute(manual) == OK, "remove future fixture")
    await choose("New")
    await frames(24)
    sync_game()
    await tap(KEY_F5)
    check(game.mode == Mode.TALK and FileAccess.get_file_as_string(quick) == "{broken", "cannot save mid-dialogue")
    await finish_lines()
    await frames(16)
    await tap(KEY_F5)
    await wait_for_quick()
    check(FileAccess.get_file_as_string(quick) == "{broken" and "손상" in menu.get_node("Toast/Text").text,
            "damaged quick record must be preserved and explained")
    check(journal.erase(Journal.QUICK), "explicitly clear bad data")
    await tap(KEY_SPACE)
    await tap(KEY_F5)
    check(not actor.is_on_floor() and not FileAccess.file_exists(quick), "cannot save mid-jump")
    await frames(90)
    check(Journal.Slot.clear(auto), "simulate removal of the only local record")
    await tap(KEY_F10)
    check(load_button.disabled, "nothing to load while paused")
    _instant_key(KEY_F5)
    check(menu._quick != null and load_button.disabled, "submit without reporting success or enabling Load early")
    await wait_for_quick()
    check(not load_button.disabled and load_button.focus_mode == Control.FOCUS_ALL and journal.can_load(),
            "a first quicksave enables Load immediately without closing pause")
    await quick_followup()
    await tap(KEY_ESCAPE)
    check(game.checkpoint() and journal.erase(Journal.QUICK), "restore automatic-only fixture")
    check(journal.store(3), "prepare manual")
    var before := FileAccess.get_sha256(auto)
    var manual_sha := FileAccess.get_sha256(manual)
    await tap(KEY_F5)
    var saved: Dictionary = journal.inspect(Journal.QUICK).state
    if saved.is_empty():
        check(false, "F5 wrote a snapshot")
        quit(1)
        return
    check(saved.first.stage == Stage.NORMAL and saved.first.x == actor.position.x, "saved active field")
    check(not journal.store(Journal.QUICK) and FileAccess.get_sha256(auto) == before and
            FileAccess.get_sha256(manual) == manual_sha, "independent quick file")
    await go(actor.position.x + 180)
    await quick_during_pause()
    await tap(KEY_F9)
    check(paused and menu.get_node("Dialog/Page/Cancel").has_focus(), "confirm before rewinding")
    var body: Label = menu.get_node("Dialog/Page/Body")
    var info: Dictionary = journal.summary(journal.inspect(Journal.QUICK))
    check(info.date in body.text and "우체국 하역 골목" in body.text and body.get_line_count() == 2,
            "quickload identifies the checkpoint without the slot list")
    await tap(KEY_F5)
    await tap(KEY_ESCAPE)
    check(not paused and menu.game == game and menu.page == Menu.Page.PLAY, "cancel returns directly")
    check(journal.inspect(Journal.QUICK).state.first.x == saved.first.x, "modal eats quick shortcuts")
    await tap(KEY_ESCAPE)
    check(menu.page == Menu.Page.PAUSE, "paused before independent quicksave")
    await tap(KEY_F5)
    check(paused and menu.page == Menu.Page.PAUSE and journal.inspect(Journal.QUICK).state.first.x != saved.first.x,
            "F5 in pause replaces quick only, without resuming")
    await during_write()
    await save_page_clicks()
    await press_during_reveal()
    await cover_slot_four()
    await changed_records()
    put(quick,"{damaged")
    await choose("Load")
    await tap(KEY_RIGHT)
    check(menu.saves.selected == Journal.QUICK and menu.saves.entries[Journal.QUICK].status == Journal.Status.BACKUP,
            "backup selectable on the top right")
    var progress: Label = menu.saves.cards[Journal.QUICK].get_node("Progress")
    prefs.change("locale",1,false)
    check(progress.tr(progress.text).ends_with("Backup") and "Before censorship" in progress.tr(progress.text),
            "English backup card identifies the prologue")
    var clock: Label = menu.saves.get_node("Playtime")
    check(clock.visible and clock.tr(clock.text).begins_with("Play Time") and
            clock.tr(menu.saves.duration(60)) == "Play Time   1 min" and
            clock.tr(menu.saves.duration(3660)) == "Play Time   1h 01m",
            "the prologue and recovered backups have a localized clock")
    await tap(KEY_DELETE)
    identify(Journal.QUICK, "Delete Quicksave", "Post Office Alley")
    check("Backup" in menu.get_node("Dialog/Page/Title").text and "backup" in body.text,
            "identify the recovered backup and warn before removing it")
    await frames(16)
    await snap("confirm_backup")
    await tap(KEY_ESCAPE)
    prefs.change("locale",0,false)
    check(progress.tr(progress.text).ends_with("백업") and menu.saves.selected == Journal.QUICK,
            "switch back without changing the selected save")
    await tap(KEY_DOWN)
    check(menu.saves.selected == 3 and menu.saves.cards[2].disabled, "quick skips empty first row")
    await tap(KEY_UP)
    check(menu.saves.selected == 0, "manual returns to automatic in its column")
    await tap(KEY_ESCAPE)
    await tap(KEY_ESCAPE)
    await tap(KEY_F9)
    check("백업" in menu.get_node("Dialog/Page/Title").text, "identify a recovered quicksave")
    await accept()
    await frames(24)
    sync_game()
    check(not paused and absf(actor.position.x - saved.first.x) < 1 and game.mode == Mode.FIELD, "quick backup load")
    check(FileAccess.get_sha256(manual) == manual_sha, "quick load preserves manual")
    await tap(KEY_F10)
    await choose("Return")
    await accept()
    await frames(22)
    await choose("New")
    identify(Journal.AUTO, "새로 시작", "우체국 하역 골목")
    check("수동 저장" in body.text and "빠른 저장" in body.text, "new game names both preserved save types")
    await frames(16)
    await snap("confirm_new")
    await tap(KEY_ESCAPE)
    check(Journal.Slot.clear(auto), "simulate profile with no automatic save")
    put(auto, '{"version":87}')
    root.focus_entered.emit()
    await frames(4)
    check(load_button.disabled and not menu.items.get_node("Continue").visible,
            "a protected autosave prevents a manual or quick replacement")
    await tap(KEY_F9)
    check(not menu.dialog.visible and menu.game == null and FileAccess.get_file_as_string(auto) == '{"version":87}',
            "a shortcut cannot replace a protected autosave")
    check(DirAccess.remove_absolute(auto) == OK, "remove future autosave fixture")
    root.focus_entered.emit()
    await frames(4)
    check(not load_button.disabled and not menu.items.get_node("Continue").visible, "manual and backup only")
    await choose("Load")
    check(menu.saves.selected == 3, "first manual even if automatic missing")
    await tap(KEY_DELETE)
    await accept()
    await tap(KEY_ESCAPE)
    check(not load_button.disabled, "backup alone enables Load")
    await choose("Load")
    check(menu.saves.selected == Journal.QUICK, "quick alone")
    await tap(KEY_DELETE)
    await accept()
    check(menu.page == Menu.Page.TITLE and load_button.disabled and menu.items.get_node("New").has_focus(),
            "removing the last record restores usable focus")
    check(not FileAccess.file_exists(quick) and not FileAccess.file_exists(quick + ".bak"), "removed both generations")
    print("Quick slots · %d checks, %d failures" % [checks,failures])
    await close_desktop()
