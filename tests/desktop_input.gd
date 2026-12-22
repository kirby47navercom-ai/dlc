extends "res://tests/front_end.gd"
## A mixed-device path from the native entry point through the first choice.
const Mouse := preload("res://tests/pointer_input.gd")
var previews := 0


func read_notices() -> void:
    await choose("Notices")
    await frames(20)
    await tap(KEY_DOWN)
    await tap()
    var scroll: VScrollBar = menu.notices.get_node("Text").get_v_scroll_bar()
    var prev: Rect2 = menu.notices.get_node("Up").get_global_rect()
    var next: Rect2 = menu.notices.get_node("Down").get_global_rect()
    check(prev.end.x + 10 < next.position.x and next.end.x + 10 < menu.notices.get_node("Help").global_position.x,
            "wide page keys keep separate click targets")
    await Mouse.hit(menu.notices.get_node("Down"))
    var second := scroll.value
    await Mouse.hit(menu.notices.get_node("Up"))
    check(second > 0 and is_zero_approx(scroll.value), "click both notice page keys")
    await Mouse.hit(menu.notices.get_node("Help"))
    check(scroll.value == second, "the notice caption also turns a page")
    await tap(KEY_ESCAPE)


func hover(target: Control) -> void:
    var motion := InputEventMouseMotion.new()
    motion.position = Mouse.center(target)
    motion.relative = Vector2(15, 8)
    root.push_input(motion, true)
    await frames(2)


func binding_input() -> void:
    await choose("Options")
    await frames(20)
    var fullscreen: Label = menu.options.get_node("Hints/Full")
    app.get_node("Gamepad")._select_pad(true)
    await frames(6)
    await Mouse.hit(fullscreen)
    check(prefs.values.mode == 2, "the full-screen label stays under the pointer when leaving a controller")
    if prefs.values.mode == 2:
        await Mouse.hit(fullscreen)
    check(prefs.values.mode == 0, "return to the same window mode")
    var limit: Button = menu.options.get_node("Display/frame_limit")
    await Mouse.hit(limit.get_node("More"))
    check(limit.has_focus() and limit.get_node("Value").text == "30 FPS", "click the frame cap arrow")
    await tap(KEY_RIGHT)
    check(limit.get_node("Value").text == "60 FPS", "keyboard continues on the clicked setting")
    await Mouse.hit(limit.get_node("Less"))
    await tap(KEY_LEFT)
    check(prefs.values.frame_limit == 0, "restore the default cap from either device")
    await tap(KEY_PAGEDOWN)
    check(menu.options.page == 1, "PageDown changes settings tabs")
    await tap(KEY_TAB)
    await tap(KEY_TAB)
    var keys = menu.options.bindings
    var first := keys.get_node("Grid/Slot1") as Button
    await Mouse.hit(first)
    await Mouse.hit(first, MOUSE_BUTTON_WHEEL_DOWN)
    check(keys.page == 0 and keys.target == KEY_A, "a stray wheel does not lose key capture")
    await Mouse.hit(first)
    check(keys.target == KEY_NONE, "clicking the waiting button again cancels capture")
    await Mouse.hit(first)
    await Mouse.hit(keys.get_node("Grid/Slot2"))
    check(keys.target == KEY_D, "another deliberate click switches the assignment")
    await Mouse.hit(first, MOUSE_BUTTON_RIGHT)
    check(keys.target == KEY_NONE and menu.page == Menu.Page.OPTIONS, "right click exits only capture")
    var second: Button = keys.get_node("Grid/Slot2")
    await hover(second)
    await hover(menu.options.get_node("Defaults"))
    await Mouse.hit(menu.options.get_node("Hints/Modify"))
    check(keys.target == KEY_D, "change key uses the last selected action after crossing another control")
    await hover(first)
    check(second.has_focus(), "hover cannot move a pending key assignment")
    await Mouse.hit(menu.options.get_node("Hints/A"))
    check(keys.target == KEY_NONE, "pressing the change shortcut again cancels the pending assignment")
    keys.cancel()
    await tap(KEY_ESCAPE)


func repeated_direction(code: Key) -> void:
    var event := InputEventKey.new()
    event.physical_keycode = code
    event.keycode = code
    event.pressed = true
    event.echo = true
    root.push_input(event, true)


func mixer_input() -> void:
    await choose("Options")
    await frames(20)
    var options = menu.options
    options.audition.connect(func() -> void: previews += 1)
    repeated_direction(KEY_RIGHT)
    check(prefs.values.mode == 0, "auto-repeat cannot cycle window modes")
    await tap(KEY_TAB)
    var master: Button = options.get_node("Mixer/volume")
    var music: Button = options.get_node("Mixer/music")
    var effects: Button = options.get_node("Mixer/effects")
    await Mouse.hit(master.get_node("Level"), MOUSE_BUTTON_WHEEL_DOWN)
    check(prefs.values.volume == 95 and master.has_focus(), "wheel takes one five-point step on its own row")
    await Mouse.hit(music.get_node("Percent"), MOUSE_BUTTON_WHEEL_DOWN)
    check(prefs.values.music == 95 and prefs.values.volume == 95 and music.has_focus(), "percentage targets only music")
    await hover(options.get_node("Tabs/Play"))
    await Mouse.hit(options.get_node("Hints/A"))
    check(prefs.values.music == 90 and music.has_focus(), "a shortcut restores the described channel after tab hover")
    await Mouse.hit(music.get_node("Name"), MOUSE_BUTTON_WHEEL_UP)
    check(prefs.values.music == 95 and prefs.values.volume == 95, "wheel on the channel name adjusts the same slider")
    var slider: HSlider = music.get_node("Level")
    for blur in [false, true]:
        var last := await Mouse.missed_release(self, slider, blur)
        check(last > 30 and last < 60 and slider.value == last and prefs.values.music == int(last),
                "unheld pointer motion cannot raise the volume after a lost release")
        check(not prefs._dirty, "the last deliberate level is saved")
    var center := Mouse.center(slider)
    var delta := Vector2(slider.size.x * 0.30, 0)
    await Mouse.drag(self, [center - delta, center, center + delta], true)
    check(slider.value > 70 and slider.value < 90 and prefs.values.music == int(slider.value) and not prefs._dirty,
            "a fast drag saves the release point even if its last motion was coalesced")
    await Mouse.drag(self, [center, center - delta * 2], true)
    check(slider.value == 0 and prefs.values.music == 0 and not prefs._dirty,
            "a fast drag beyond the left end reaches silence")
    await Mouse.drag(self, [Mouse.center(slider), Mouse.center(slider) + Vector2(slider.size.x * 0.5, 0)])
    check(prefs.values.music == 100 and not prefs._dirty, "a fresh music drag can reach full volume")
    await Mouse.hit(effects.get_node("Level"), MOUSE_BUTTON_WHEEL_UP)
    check(prefs.values.effects == 100 and previews == 1, "no sound preview at the upper limit")
    await tap(KEY_HOME)
    check(prefs.values.effects == 0, "Home sets selected channel to zero")
    var heard := previews
    for i in 12:
        repeated_direction(KEY_LEFT)
    check(previews == heard, "no extra previews at the lower limit")
    await tap(KEY_END)
    await frames(64)
    check(not prefs._dirty and prefs.values.effects == 100, "volume changes settle to disk")
    var saved := FileAccess.get_file_as_string(prefs.storage)
    for i in 8:
        repeated_direction(KEY_LEFT)
    check(prefs._dirty and prefs.values.effects == 60 and saved == FileAccess.get_file_as_string(prefs.storage),
            "immediate feedback without writing every adjustment")
    await tap(KEY_ESCAPE)
    var restored: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(prefs.storage))
    check(not prefs._dirty and restored.options.effects == 60, "leaving settings commits even before timeout")
    prefs.reset_defaults()


func chord(code: Key, shift := false, alt := false) -> void:
    for down in [true, false]:
        var event := InputEventKey.new()
        event.physical_keycode = code
        event.keycode = code
        event.pressed = down
        event.shift_pressed = shift
        event.alt_pressed = alt
        root.push_input(event, true)
        await frames(2)


func check_live_prompt(steps: Node) -> void:
    var hud = game.hud
    var panel: Control = hud.prompt
    var first: Control = panel.get_node("Input/First")
    var bounds := panel.get_global_rect()
    hud.hint(steps.hop, 5.0)
    var timer: Tween = hud._timer
    await tap(KEY_F10)
    check(paused, "change active field labels while paused")
    prefs.change("locale", 1)
    check(prefs.rebind(KEY_E, KEY_SPACE), "wide key for investigate")
    await frames(10)
    var new_bounds := panel.get_global_rect()
    check(new_bounds.size.x > bounds.size.x and absf(new_bounds.get_center().x - bounds.get_center().x) <= 1.0,
            "translated prompt grows around the same object")
    check(new_bounds.encloses(first.get_node("Caption").get_global_rect()), "all prompt text stays inside its button")
    check(hud.notice.visible and hud._timer == timer, "language change preserves the notice timer")
    for part in hud.notice.get_node("Input").get_children():
        if part.visible and part.get_node("Caption").visible:
            check(hud.notice.get_global_rect().encloses(part.get_node("Caption").get_global_rect()), "translated notice fits")
    await tap(KEY_F10)
    await frames(18)
    await Mouse.send(self, Vector2(new_bounds.end.x - 8, new_bounds.get_center().y))
    check(game.mode == Mode.BUSY, "click the expanded end of the inspect button")
    prefs.reset_keys()
    prefs.change("locale", 0)


func left_pair(at: Vector2, double := false) -> void:
    for down in [true, false]:
        var click_event := InputEventMouseButton.new()
        click_event.position = at
        click_event.pressed = down
        click_event.button_index = MOUSE_BUTTON_LEFT
        click_event.double_click = down and double
        root.push_input(click_event, true)
        await frames(2)


func opening_clicks() -> bool:
    var start: Button = menu.items.get_node("New")
    await frames(24)
    var point := Mouse.center(start)
    await click(start)
    await left_pair(point + Vector2(3, -1), true)
    await frames(15)
    if not menu.game:
        check(false, "New opened the story")
        return false
    sync_game()
    check(game.mode == Mode.TALK and game.hud._line_number == 1, "double-click New cannot skip the first line")
    var resume: Button = menu.items.get_node("Continue")
    for reduced in [0, 1]:
        prefs.change("motion", reduced, false)
        await tap(KEY_F10)
        await click(resume)
        await left_pair(Mouse.center(resume), reduced == 0)
        check(not paused and game.hud._line_number == 1, "a quick repeat on Resume leaves the story intact")
        await tap(KEY_F10)
        await frames(24)
        var esc := Mouse.center(menu.get_node("Rail/Resume/Esc"))
        await left_pair(esc)
        await left_pair(esc, reduced == 0)
        check(not paused and game.hud._line_number == 1, "repeating the illustrated Esc control cannot skip dialogue")
    prefs.change("motion", 0, false)
    await tap(KEY_F10)
    await click(resume)
    var away := Vector2(865, 717)
    await left_pair(away)
    check(game.hud._line_number == 2, "a deliberate click elsewhere advances immediately")
    await left_pair(away, true)
    check(game.hud._line_number == 3, "consecutive story clicks still advance normally")
    return true


func return_clicks() -> void:
    # Keep each fade visible long enough for a full press at 30 FPS too.
    menu.transition_time = 0.65
    menu.resume_time = 0.35
    await tap(KEY_F10)
    await choose("Return")
    await accept()
    await frames(12)
    var fade: ColorRect = menu.get_node("Fade")
    check(menu.page == Menu.Page.TITLE and fade.visible, "title is ready while fading in")
    await Mouse.hit(menu.items.get_node("Continue"))
    await frames(5)
    if not menu.game:
        check(false, "Continue receives a click before the title fade ends")
        return
    check(menu.page == Menu.Page.PLAY and fade.visible and fade.mouse_filter == Control.MOUSE_FILTER_STOP,
            "a new field still shields its controls during the transition")
    await tap(KEY_F10)
    check(menu.page == Menu.Page.PAUSE and fade.visible, "pause over the field fade")
    await Mouse.hit(menu.items.get_node("Save"))
    check(menu.page == Menu.Page.SAVE and menu.saves.visible, "Save receives the first click on a new pause page")


func play() -> void:
    if DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return
    await boot()
    check(menu.items.get_node("New").has_focus(), "new profile starts on New")
    await tap(KEY_TAB)
    check(menu.items.get_node("Options").has_focus(), "skip Load when empty")
    await chord(KEY_TAB, true)
    check(menu.items.get_node("New").has_focus(), "Shift+Tab goes back")
    await read_notices()
    await binding_input()
    await choose("Controls")
    await frames(20)
    await tap(KEY_PAGEUP)
    check(menu.controls.get_node("PadGuide").visible, "PageUp reaches the last help page")
    await tap(KEY_PAGEDOWN)
    check(menu.controls.page == 0, "PageDown returns to the first help page")
    await chord(KEY_TAB, true)
    check(menu.controls.get_node("PadGuide").visible, "previous help page wraps")
    await Mouse.hit(menu.controls.get_node("Move"))
    check(menu.controls.page == 0, "click the label beside Tab")
    await Mouse.send(self, Vector2(993, 325), MOUSE_BUTTON_WHEEL_DOWN)
    check(menu.controls.page == 1, "wheel turns one help page")
    # A single mouse event after reading can land on another tab. Enter should
    # select that tab before it tries to open the controls exercise.
    await frames(10)
    var other_tab: Button = menu.controls.get_node("Tabs/Saves")
    var motion := InputEventMouseMotion.new()
    motion.position = Mouse.center(other_tab)
    motion.relative = Vector2(225, -90)
    root.push_input(motion, true)
    await frames(2)
    check(other_tab.has_focus() and menu.controls.page == 1, "focus follows the first deliberate move")
    await tap(KEY_ENTER)
    check(menu.controls.page == 3 and not menu.controls.practice.visible, "activate the indicated guide tab")
    await tap(KEY_LEFT)
    check(menu.controls.page == 2, "the parked pointer does not take focus back")
    await Mouse.hit(menu.controls.get_node("Tabs/Mouse"))
    var gestures: Control = menu.controls.get_node("MouseGuide")
    check(gestures.is_visible_in_tree(), "mouse tab opens the gesture guide")
    for row in gestures.get_children():
        check(row.get_node("Example").get_line_count() <= 2 and row.get_node("Example").text != "",
                "one mouse example fits " + row.name)
    await Mouse.send(self, Vector2(950, 400), MOUSE_BUTTON_RIGHT)
    check(menu.page == Menu.Page.TITLE, "back in guide")
    await mixer_input()
    if not await opening_clicks():
        quit(1)
        return
    var first: int = game.hud._line_number
    await tap(KEY_SPACE)
    check(game.mode == Mode.TALK and game.hud._line_number == first + 1, "Space advances once")
    await finish_lines()
    await frames(300)
    check(game.hud.notice.visible and actor.is_on_floor(), "help on idle, no jump from dialogue")
    await snap("idle_walk")
    var steps = game.get_node("FirstSteps")
    var label: Label = game.hud.get_node("Screen/Notice/Line")
    prefs.change("tutorial", 0)
    check(not game.hud.notice.visible, "turning off tips clears the current idle lesson")
    prefs.change("tutorial", 1)
    game.hud.hint(steps.walk,3.8,true)
    await tap(KEY_N)
    check(label.text == steps.start_here and game.mode == Mode.FIELD, "first objective before the incident")
    var first_timer: Tween = game.hud._timer
    await tap(KEY_N)
    check(first_timer == game.hud._timer, "repeated key does not flash")
    await frames(185)
    check(label.text == steps.walk and game.hud.notice.visible, "previous direction resumes")
    game.hud.lesson(steps.walk,3.8,true)
    await tap(KEY_N)
    await tap(KEY_F10)
    check(paused, "pause during a temporary explanation")
    prefs.change("tutorial", 0)
    check(not game.hud.notice.visible, "turning off tips also cancels a pending walkthrough")
    await tap(KEY_ESCAPE)
    await frames(185)
    check(not paused and not game.hud.notice.visible, "disabled lesson stays gone after resuming")
    prefs.change("tutorial", 1)
    game.hud.save_warning()
    var warning := label.text
    prefs.change("tutorial", 0)
    check(game.hud.notice.visible and label.text == warning, "disabling tips keeps the save warning")
    prefs.change("tutorial", 1)
    await tap(KEY_M)
    check(label.text == warning, "never cover a save warning")
    game.hud.dismiss_hint()
    await chord(KEY_TAB, false, true)
    check(game.mode == Mode.FIELD, "Alt+Tab must not open the bag")
    if game.mode != Mode.FIELD:
        await tap(KEY_ESCAPE)
    await tap(KEY_TAB)
    check(game.mode == Mode.BAG, "letter")
    await frames(22)
    await Mouse.send(self, Vector2(900, 560), MOUSE_BUTTON_RIGHT)
    check(game.mode == Mode.FIELD and not paused, "one back closes only the letter")
    await go(930, false)
    await tap(KEY_SPACE)
    await go(alley_x("Capsule") - 30)
    await frames(26)
    check(prefs.rebind(KEY_E, KEY_J), "remap inspect")
    await tap(KEY_E)
    check(game.mode == Mode.FIELD, "old binding no longer inspects")
    await snap("inspect_remapped")
    await check_live_prompt(steps)
    await frames(95)
    for step in 16:
        if game.mode != Mode.TALK:
            break
        await tap(KEY_KP_ENTER)
    check(game.mode == Mode.FIELD and book.stage == Stage.CENSORED, "keypad confirms")
    for entry in [[KEY_N, steps.locked_ledger],[KEY_B, steps.locked_badges],[KEY_M, steps.alley_map]]:
        await tap(entry[0])
        check(game.hud.notice.visible and label.text == entry[1] and game.mode == Mode.FIELD, "locked shortcut %s" % entry[0])
    await tap(KEY_TAB)
    check(game.mode == Mode.FIELD and game.hud.notice.visible, "locked bag explains restoration")
    await tap(KEY_SPACE)
    await frames(15)
    check(game.hud.notice.visible and actor.is_on_floor(), "lost jump gives a hint")
    await snap("lost_jump")
    prefs.change("tutorial", 0)
    check(not game.hud.notice.visible, "turning off tips clears a locked movement explanation")
    await tap(KEY_N)
    await tap(KEY_SPACE)
    game._idle = game.hint_delay
    await frames(300)
    check(not game.hud.notice.visible and actor.is_on_floor(), "no tips when turned off")
    prefs.change("tutorial", 1)
    await go(alley_x("Hat") - 3)
    await tap(KEY_ENTER)
    check(book.found(2) and game.mode == Mode.TALK, "Enter investigates the hat")
    prefs.reset_keys()
    await finish_lines()
    await go(1222)
    await tap(KEY_KP_ENTER)
    check(book.found(3), "keypad Enter investigates the crate")
    await finish_lines()
    await frames(34)
    await tap()
    await frames(40)
    var shop = game.growth.shop
    var budget: int = book.stamps
    var row: int = shop._row
    check(shop.visible, "first workshop opens")
    await Mouse.send(self, Vector2(300, 350), MOUSE_BUTTON_WHEEL_DOWN)
    check(shop._row == row + 1 and book.stamps == budget, "wheel moves one row without buying")
    await Mouse.send(self, Vector2(200, 700), MOUSE_BUTTON_RIGHT)
    check(not shop.visible and not paused and book.stamps == budget, "back cancels the workshop")
    await frames(20)
    await tap(KEY_C)
    check(label.text == steps.locked_bench and not shop.visible, "explain portable bench")
    await Mouse.send(self, Vector2(140, 534), MOUSE_BUTTON_RIGHT)
    check(paused and menu.page == Menu.Page.PAUSE, "right click pauses the street")
    await frames(20)
    await Mouse.send(self, Vector2(140, 534), MOUSE_BUTTON_RIGHT)
    check(not paused and game.mode == Mode.FIELD, "right click resumes once")
    await return_clicks()
    print("Desktop inputs · %d checks, %d failures" % [checks, failures])
    await close_desktop()
