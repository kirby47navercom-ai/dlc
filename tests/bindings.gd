extends "res://tests/front_end.gd"
const Keys := preload("res://interface/keys/bindings.gd")
const Command := preload("res://interface/keys/Command.tscn")


class WatchedLabel extends Label:
    var translations := 0

    func _notification(what: int) -> void:
        if what == NOTIFICATION_TRANSLATION_CHANGED:
            translations += 1


func live_legends() -> void:
    var sheet := Control.new()
    sheet.hide()
    var cue := WatchedLabel.new()
    cue.text = "Q   열감 투시"
    var story := WatchedLabel.new()
    story.text = "솔브릿지"
    var command := Command.instantiate()
    command.keys = "Q"
    sheet.add_child(cue)
    sheet.add_child(story)
    sheet.add_child(command)
    root.add_child(sheet)
    var cap = command.get_node("Caps/First")
    check(not cap.has_node("Top"), "closed page retains the binding without mounting the key face")
    var prior := story.translations
    var hints := cue.translations
    var pad = app.get_node("Gamepad")
    pad._select_pad(true)
    check(cue.translations > hints and story.translations == prior,
            "device refresh reaches hidden command text and leaves the story alone")
    sheet.show()
    var glyph: Label = cap.get_node("Top/Glyph")
    check(glyph.text == "LB+X" and cap.is_processing_input(), "first shown frame uses the current device")
    sheet.hide()
    pad._select_pad(false)
    prefs.rebind(KEY_Q, KEY_SHIFT)
    sheet.show()
    check(glyph == cap.get_node("Top/Glyph"), "reuse the face after hiding and remapping")
    check(glyph.text == "Shift" and cap.custom_minimum_size.x > 43.0, "hidden remap refits a wide key")
    command.keys = "A"
    check(cap.get_node("Top/Arrow").visible, "switching to a direction restores its arrow")
    command.arrows = false
    check(not cap.get_node("Top/Arrow").visible, "turning off a direction updates the same cap")
    prefs.reset_keys()
    prefs.change("locale",1,false)
    check(story.translations > prior and story.tr(story.text) != story.text, "language change still updates all text")
    prefs.change("locale",0,false)
    sheet.free()


func revisit_tabs() -> void:
    var options = menu.options
    for index in 5:
        var group = options.groups[index]
        if group == options.bindings:
            await tap(KEY_PAGEDOWN)
        var row = group.get_node("Grid/Slot7") if group == options.bindings else group.get_child(1)
        row.grab_focus()
        await click(options.get_node("Tabs").get_child(index))
        check(row.has_focus(), "active settings tab retains focus %d" % index)
        await tap(KEY_TAB)
        await click(options.get_node("Tabs").get_child(index))
        check(row.has_focus(), "restore settings row %d" % index)
        if group == options.bindings:
            check(group.page == 1, "restore the same page of bindings")
            await tap(KEY_PAGEUP)
        await tap(KEY_TAB)


func play() -> void:
    if DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return
    await boot()
    live_legends()
    await choose("Options")
    prefs.rebind(KEY_TAB, KEY_SHIFT)
    var shift := Keys.shortcut(KEY_TAB)
    shift.shift_pressed = true
    root.push_input(shift,true)
    shift.pressed = false
    root.push_input(shift,true)
    check(menu.options.page == 1, "Shift bound to Tab moves forward once")
    prefs.reset_keys()
    var reverse := Keys.shortcut(KEY_TAB)
    reverse.shift_pressed = true
    root.push_input(reverse,true)
    reverse.pressed = false
    root.push_input(reverse,true)
    check(menu.options.page == 0, "a separate Shift modifier still moves backward")
    await revisit_tabs()
    for i in 3:
        await tap(KEY_TAB)
    var editor: Control = menu.options.bindings
    check(editor.visible and editor.get_node("Grid/Slot1").has_focus(), "keyboard first key")
    await tap(KEY_ENTER)
    await tap(KEY_F11)
    check(editor.target == KEY_A and prefs.values.mode == 0, "reserve fullscreen while waiting")
    var detail: Label = menu.options.get_node("Detail")
    check(detail.text == "이 키는 지정할 수 없다.", "reserved key explains why capture is still active")
    await tap(KEY_ESCAPE)
    check(menu.page == Menu.Page.OPTIONS and editor.target == KEY_NONE, "cancel assignment")
    await tap(KEY_ENTER)
    await tap(KEY_A)
    check(editor.target == KEY_NONE and detail.text == "이미 같은 동작에 지정돼 있다.", "same binding exits without a misleading change")
    for entry in [[KEY_COMMA,","],[KEY_KP_6,"N6"],[KEY_BACKSLASH,"\\"],[KEY_A,"A"]]:
        await tap(KEY_ENTER)
        await tap(entry[0])
        check(editor.target == KEY_NONE and Keys.keyboard_name(KEY_A) == entry[1],
                "punctuation and keypad show compact physical keys "+str(entry))
    for entry in [[KEY_SEMICOLON,0xD6,"Ö"],[KEY_M,KEY_COMMA,","],[KEY_COMMA,KEY_SEMICOLON,";"],[KEY_SLASH,KEY_NONE,"/"],[KEY_KP_ADD,KEY_KP_ADD,"N+"]]:
        check(Keys.printed(entry[0],entry[1]) == entry[2],"label printed on another layout "+str(entry))
    check(not Keys.allowed(KEY_6) and not Keys.allowed(KEY_F12), "reserve cipher digits and screenshots")
    await tap(KEY_ENTER)
    await tap(KEY_F5)
    check("왼쪽 F5" in detail.text and "빠른 저장 A" in detail.text, "show both sides of a swap across pages")
    prefs.reset_keys()
    await tap(KEY_ENTER)
    await tap(KEY_D)
    check(Keys.physical(KEY_A) == KEY_D and Keys.physical(KEY_D) == KEY_A, "swap both directions")
    check("왼쪽 D" in detail.text and "오른쪽 A" in detail.text, "same-page assignments use the physical keys once")
    await tap(KEY_ENTER)
    check("A–Z" in detail.text and not detail.can_auto_translate(), "allowed key range stays literal after swap")
    await tap(KEY_ESCAPE)
    await tap(KEY_PAGEDOWN)
    check(editor.page == 1, "tools")
    await tap(KEY_PAGEDOWN)
    check(editor.page == 2, "windows and saves")
    await click(editor.get_node("Grid/Slot7"))
    await tap(KEY_J)
    check(Keys.physical(KEY_F5) == KEY_J, "custom quick shortcut")
    await tap(KEY_PAGEUP)
    await tap(KEY_PAGEUP)
    await click(editor.get_node("Grid/Slot7"))
    await tap(KEY_K)
    check(Keys.physical(KEY_E) == KEY_K, "bind inspect")
    check(editor.get_node("Grid/Slot7/Key/Top/Glyph").text == "K", "custom keycap")
    await tap(KEY_ESCAPE)
    check(menu.page == Menu.Page.TITLE, "leave settings")
    app.free()
    await frames(4)
    await boot()
    check(Keys.physical(KEY_E) == KEY_K and Keys.physical(KEY_D) == KEY_A, "bindings survive launch")
    check(not prefs._decode({"version":2,"options":{}}).is_empty(), "older preferences accepted")
    for bad in [[], {"65":68}, {"65":0}, {"65":KEY_ESCAPE}, {"65":1.4}, {"65":"Q"}, {"-2":KEY_J}]:
        check(prefs._decode({"version":2, "options":{}, "keys":bad}).is_empty(), "forbid invalid key data")
    await tap(KEY_E)
    check(menu.page == Menu.Page.TITLE, "old key cannot confirm")
    await tap(KEY_K)
    await frames(26)
    sync_game()
    var spoken: String = game.hud._spoken
    await tap(KEY_E)
    check(game.hud._spoken == spoken, "stale key cannot advance")
    for i in 16:
        if game.mode != Mode.TALK:
            break
        await tap(KEY_K)
    await frames(8)
    check(game.mode == Mode.FIELD, "new inspect through dialogue")
    var x: float = actor.position.x
    key(KEY_A,true)
    await frames(25)
    key(KEY_A,false)
    await frames(8)
    check(actor.position.x > x+15, "swapped physical movement")
    x = actor.position.x
    key(KEY_LEFT,true)
    await frames(20)
    key(KEY_LEFT,false)
    await frames(8)
    check(actor.position.x < x-15, "fixed fallback direction")
    await tap(KEY_F5)
    check(not FileAccess.file_exists(menu.journal.path(Journal.QUICK)), "old shortcut disabled")
    await tap(KEY_J)
    check(not menu.journal.inspect(Journal.QUICK).state.is_empty(), "quick binding writes")
    await tap(KEY_F10)
    prefs.change("volume",63)
    await click(menu.items.get_node("Options"))
    await click(menu.options.get_node("Tabs/Keys"))
    editor = menu.options.bindings
    await tap(KEY_PAGEUP)
    await click(editor.get_node("Grid/Slot9"))
    await tap(KEY_ESCAPE)
    check(Keys.physical(KEY_E) == KEY_K, "cancel reset")
    await tap(KEY_ENTER)
    await tap(KEY_RIGHT)
    await tap(KEY_ENTER)
    check(Keys.assigned.is_empty() and prefs.values.volume == 63, "keys only reset")
    check(InputMap.action_get_events(&"left")[0].physical_keycode == KEY_A, "physics defaults restored")
    print("Key settings · %d checks, %d failures" % [checks, failures])
    await close_desktop()
