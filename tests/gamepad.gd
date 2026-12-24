extends "res://tests/front_end.gd"
const Keys := preload("res://interface/keys/bindings.gd")
const Pad := preload("res://interface/keys/gamepad.gd")
const DEVICE := 137


func button(id: int, down: bool, flush := true) -> void:
    var event := InputEventJoypadButton.new()
    event.device = DEVICE
    event.button_index = id
    event.pressed = down
    Input.parse_input_event(event)
    if flush:
        Input.flush_buffered_events()


func axis(id: int, value: float) -> void:
    var event := InputEventJoypadMotion.new()
    event.device = DEVICE
    event.axis = id
    event.axis_value = value
    Input.parse_input_event(event)
    Input.flush_buffered_events()


func press(id: int) -> void:
    button(id,true)
    await frames(2)
    button(id,false)
    await frames(2)


func stick_navigation() -> void:
    await frames(20)
    var display = menu.options.get_node("Display")
    axis(JOY_AXIS_LEFT_X, 0.61)
    axis(JOY_AXIS_LEFT_Y, 0.91)
    await frames(4)
    check(display.get_node("size").has_focus() and prefs.values.mode == 0,
            "a vertical diagonal moves to the next row without changing the window")
    axis(JOY_AXIS_LEFT_Y, 0)
    await frames(2)
    check(prefs.values.size == 1, "the trailing horizontal axis cannot adjust the next row")
    axis(JOY_AXIS_LEFT_X, 0)
    axis(JOY_AXIS_LEFT_Y, 0.60)
    axis(JOY_AXIS_LEFT_X, 0.85)
    await frames(4)
    check(display.get_node("size").has_focus() and prefs.values.size == 2,
            "a horizontal diagonal changes a single value")
    axis(JOY_AXIS_LEFT_X, 0)
    axis(JOY_AXIS_LEFT_Y, 0)
    await press(JOY_BUTTON_DPAD_LEFT)
    await press(JOY_BUTTON_DPAD_UP)
    var motion := InputEventMouseMotion.new()
    motion.position = display.get_node("size/Less").get_global_rect().get_center()
    motion.relative = Vector2(1, 1)
    root.push_input(motion, true)
    check(Keys.using_pad and display.get_node("mode").has_focus(), "minor mouse jitter cannot steal pad focus")
    motion.relative = Vector2(16, 1)
    root.push_input(motion, true)
    await frames(2)
    check(not Keys.using_pad and display.get_node("size").has_focus(), "deliberate motion returns pointer control")
    await press(JOY_BUTTON_DPAD_UP)


func label_checks() -> void:
    const Profile := Keys.PadProfile
    check(Profile.detect("DualSense Wireless Controller")==Profile.Family.PS and
            Profile.detect("Wireless Controller",0x054c)==Profile.Family.PS, "identify Sony name or vendor")
    check(Profile.detect("Nintendo Switch Pro Controller")==Profile.Family.SWITCH and
            Profile.detect("Joy-Con (R)")==Profile.Family.SWITCH and
            Profile.detect("Gamepad",0x057e)==Profile.Family.SWITCH,"identify Nintendo")
    check(Profile.detect("8BitDo Pro 2")==Profile.Family.XBOX, "do not assume any Pro controller is a Switch")
    var guide: Node = menu.controls.get_node("PadGuide")
    var jump: Label = guide.get_node("Control1/Keys/First/Top/Glyph")
    var action: Label = guide.get_node("Control2/Keys/First/Top/Glyph")
    var back: Label = guide.get_node("Control3/Keys/First/Top/Glyph")
    var chord: Label = guide.get_node("Control9/Keys/First/Top/Glyph")
    for name in ["×","○","□","△","−"]:
        check(jump.get_theme_font("font").has_char(name.unicode_at(0)), "controller typeface "+name)
    prefs.change("button_style",Profile.Family.PS)
    check([jump.text,action.text,back.text,chord.text]==["×","□","○","L1+←"] and
            Keys.pad_name(KEY_T)=="R2" and Keys.pad_name(KEY_X)=="△","PlayStation face and shoulders")
    await capture("pad_ps")
    prefs.change("button_style",Profile.Family.SWITCH)
    check([jump.text,action.text,back.text,chord.text]==["B","Y","A","L+←"] and
            Keys.pad_name(KEY_T)=="ZR" and Keys.pad_name(KEY_H)=="ZL+Y", "Switch face, trigger and chord")
    check(tr("T   선화로 바꿔 다음 발판을 연다.").begins_with("ZR "), "inline commands match the chosen pad")
    await capture("pad_switch")
    prefs.change("button_style",Profile.Family.AUTO)
    check(jump.text=="A" and chord.text=="LB+←", "back to the automatic profile")


func play() -> void:
    if DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return
    await boot()
    var pad: Node = app.get_node("Gamepad")
    print("Physical gamepads detected: ", Input.get_connected_joypads().size())
    axis(JOY_AXIS_LEFT_Y,0.12)
    check(not Keys.using_pad and menu.items.get_node("New").has_focus(), "stick noise ignored")
    await press(JOY_BUTTON_GUIDE)
    check(not Keys.using_pad, "unassigned buttons cannot change prompts")
    axis(JOY_AXIS_LEFT_Y,0.85)
    await frames(3)
    check(Keys.using_pad and menu.items.get_node("Options").has_focus(), "stick skips disabled Load")
    axis(JOY_AXIS_LEFT_Y,0.45)
    axis(JOY_AXIS_LEFT_Y,0.68)
    await frames(4)
    check(menu.items.get_node("Options").has_focus(), "one stick edge")
    axis(JOY_AXIS_LEFT_Y,0)
    await press(JOY_BUTTON_A)
    check(menu.page == Menu.Page.OPTIONS, "confirm settings")
    await stick_navigation()
    for i in 3:
        await press(JOY_BUTTON_DPAD_DOWN)
    await press(JOY_BUTTON_DPAD_LEFT)
    check(menu.options.get_node("Display/frame_limit").has_focus() and prefs.values.frame_limit == prefs.LIMITS.frame_limit,
            "pad reaches the highest frame cap in one tap")
    await press(JOY_BUTTON_DPAD_RIGHT)
    check(prefs.values.frame_limit == 0,"pad returns to the default cap")
    for i in 3:
        await press(JOY_BUTTON_DPAD_UP)
    await press(JOY_BUTTON_DPAD_RIGHT)
    check(prefs.values.mode == 1, "no double press")
    # Accept is on the right. A controller can report the next sample on
    # the opposite side, with no zero between it and a confirm button.
    for stick in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
        menu._ask_defaults()
        axis(stick, 0.9)
        await frames(6)
        check(menu.get_node("Dialog/Page/Accept").has_focus(), "initial tilt selects reset")
        axis(stick, -0.9)
        await press(JOY_BUTTON_A)
        check(not menu.dialog.visible and prefs.values.mode == 1,
                "immediate reversal before A cancels reset without a neutral sample")
        axis(stick, 0.0)
    button(JOY_BUTTON_LEFT_SHOULDER,true)
    await press(JOY_BUTTON_START)
    check(prefs.values.mode == 2 and menu.page == Menu.Page.OPTIONS, "pad fullscreen chord")
    await press(JOY_BUTTON_START)
    button(JOY_BUTTON_LEFT_SHOULDER,false)
    check(prefs.values.mode == 1, "pad restores the previous window mode")
    await press(JOY_BUTTON_BACK)
    check(menu.options.page == 1, "next tab")
    await press(JOY_BUTTON_BACK)
    await press(JOY_BUTTON_BACK)
    await press(JOY_BUTTON_A)
    var detail: Label = menu.options.get_node("Detail")
    check(menu.options.bindings.target == KEY_A and not detail.can_auto_translate() and
            detail.text == tr(menu.options.bindings.PAD_WAITING,&"commands") and " B" in detail.text,
            "keyboard capture names the actual cancel button")
    await press(JOY_BUTTON_B)
    check(menu.options.bindings.target == KEY_NONE and menu.page == Menu.Page.OPTIONS, "B cancels capture")
    await press(JOY_BUTTON_DPAD_UP)
    await press(JOY_BUTTON_DPAD_RIGHT)
    check(menu.options.bindings.get_node("Next").has_focus(), "binding page arrows are horizontal neighbors")
    await press(JOY_BUTTON_A)
    check(menu.options.bindings.page == 1 and menu.options.bindings.target == KEY_NONE, "pad turns the key page")
    await press(JOY_BUTTON_BACK)
    check(detail.can_auto_translate(), "ordinary option descriptions resume translation")
    await press(JOY_BUTTON_B)
    check(menu.page == Menu.Page.TITLE, "cancel")
    await press(JOY_BUTTON_DPAD_DOWN)
    await press(JOY_BUTTON_A)
    check(menu.page == Menu.Page.GUIDE, "open guide")
    await press(JOY_BUTTON_DPAD_LEFT)
    check(menu.controls.get_node("PadGuide").visible, "gamepad guide")
    await label_checks()
    prefs.rebind(KEY_A,KEY_U)
    check(menu.controls.get_node("PadGuide/Control1/Keys/First/Top/Glyph").text == "A", "face label independent of keyboard")
    prefs.reset_keys()
    await press(JOY_BUTTON_DPAD_LEFT)
    check(menu.controls.get_node("MouseGuide").visible, "mouse gestures are available beside gamepad controls")
    await press(JOY_BUTTON_DPAD_LEFT)
    check(menu.controls.get_node("Shortcuts/Control0/Keys/First/Top/Glyph").text == "LB+←", "quick chord displayed")
    check(menu.controls.get_node("Shortcuts/Control2/Keys/First/Top/Glyph").text == "LT+View", "delete chord displayed")
    await press(JOY_BUTTON_B)
    await press(JOY_BUTTON_DPAD_UP)
    await press(JOY_BUTTON_DPAD_UP)
    check(menu.items.get_node("New").has_focus(), "first entry")
    await press(JOY_BUTTON_DPAD_UP)
    await press(JOY_BUTTON_A)
    await frames(20)
    await press(JOY_BUTTON_DPAD_DOWN)
    await press(JOY_BUTTON_A)
    var scroll: VScrollBar = menu.notices.get_node("Text").get_v_scroll_bar()
    await press(JOY_BUTTON_DPAD_RIGHT)
    check(menu.notices.get_node("Sources/Gowun").has_focus() and scroll.value > 0 and
            menu.notices.get_node("Down/Top/Glyph").text == "→", "read text without leaving the source list")
    await press(JOY_BUTTON_DPAD_LEFT)
    check(is_zero_approx(scroll.value), "return to the first lines")
    await press(JOY_BUTTON_B)
    await press(JOY_BUTTON_DPAD_DOWN)
    check(menu.items.get_node("New").has_focus(), "wrap from notices")
    await press(JOY_BUTTON_A)
    await frames(24)
    if not menu.game:
        check(false, "pad starts a game")
        quit(1)
        return
    sync_game()
    check(game.mode == Mode.TALK and game.hud._line_number == 1, "game entered once")
    for i in 14:
        if game.mode != Mode.TALK:
            break
        await press(JOY_BUTTON_A)
    await frames(14)
    check(game.mode == Mode.FIELD, "continue speaking")
    prefs.rebind(KEY_D,KEY_J)
    prefs.rebind(KEY_E,KEY_K)
    var clock: Control = game.growth.games.get_node("Overclock")
    var prompt: Label = clock.get_node("Response/Button/X")
    var switch: Label = clock.get_node("Pads/P1/Switch/Name")
    check(prompt.text == "Y" and switch.text == "X", "challenge uses pad controls")
    prefs.rebind(KEY_X, KEY_SPACE)
    pad._select_pad(false)
    check(prompt.text == "Space" and prompt.get_theme_font_size("font_size") < 39
            and switch.text == "K", "challenge fits reassigned keys")
    prefs.rebind(KEY_X, KEY_X)
    pad._select_pad(true)
    check(prompt.text == "Y" and prompt.get_theme_font_size("font_size") == 39
            and switch.text == "X", "challenge restores pad legends and type size")
    var x: float = actor.position.x
    axis(JOY_AXIS_LEFT_X,0.98)
    await frames(19)
    pad._connection(DEVICE+1,false)
    check(not paused and Keys.using_pad and Input.is_action_pressed("right"), "disconnecting a spare pad preserves play")
    button(JOY_BUTTON_DPAD_RIGHT,true)
    axis(JOY_AXIS_LEFT_X,0)
    await frames(3)
    check(actor.position.x > x+12 and Input.is_action_pressed("right"), "movement still held by D-pad")
    button(JOY_BUTTON_DPAD_RIGHT,false)
    await frames(12)
    check(not Input.is_action_pressed("right"), "movement released after both")
    # Leave enough room before the crate for both release orders.
    axis(JOY_AXIS_LEFT_X,-0.9)
    await frames(24)
    axis(JOY_AXIS_LEFT_X,0.0)
    await frames(4)
    for keyboard_first in [true,false]:
        axis(JOY_AXIS_LEFT_X,0.9)
        key(KEY_J,true)
        await frames(4)
        if keyboard_first:
            key(KEY_J,false)
        else:
            axis(JOY_AXIS_LEFT_X,0.0)
        x = actor.position.x
        await frames(5)
        check(Input.is_action_pressed("right") and actor.position.x > x+3,
                "keyboard and pad share movement until the final release " + str(keyboard_first))
        if keyboard_first:
            axis(JOY_AXIS_LEFT_X,0.0)
        else:
            key(KEY_J,false)
        await frames(4)
        check(not Input.is_action_pressed("right"), "final mixed release " + str(keyboard_first))
    await press(JOY_BUTTON_A)
    check(not actor.is_on_floor(), "jump from field")
    await frames(80)
    button(JOY_BUTTON_LEFT_SHOULDER,true)
    await press(JOY_BUTTON_DPAD_LEFT)
    button(JOY_BUTTON_LEFT_SHOULDER,false)
    check(not menu.journal.inspect(Journal.QUICK).state.is_empty(), "quick save chord")
    button(JOY_BUTTON_LEFT_SHOULDER,true)
    await press(JOY_BUTTON_DPAD_RIGHT)
    button(JOY_BUTTON_LEFT_SHOULDER,false)
    check(menu.dialog.visible and paused, "quick load confirmation")
    await press(JOY_BUTTON_B)
    check(not paused and menu.game == game, "return from quick prompt")
    await press(JOY_BUTTON_BACK)
    check(game.mode == Mode.BAG, "open bag")
    await press(JOY_BUTTON_B)
    check(game.mode == Mode.FIELD, "bag owns cancel")
    button(JOY_BUTTON_LEFT_SHOULDER,true)
    button(JOY_BUTTON_A,true)
    button(JOY_BUTTON_LEFT_SHOULDER,false)
    await frames(4)
    check(not Input.is_action_pressed("jump") and actor.is_on_floor(), "hook bound on press, no surprise jump")
    button(JOY_BUTTON_A,false)
    axis(JOY_AXIS_TRIGGER_LEFT,0.9)
    await press(JOY_BUTTON_DPAD_DOWN)
    axis(JOY_AXIS_TRIGGER_LEFT,0.0)
    check(game.mode == Mode.FIELD and not game.growth.shop.visible, "locked workbench stays locked")
    key(KEY_K,true)
    await frames(2)
    button(JOY_BUTTON_X,true)
    await press(JOY_BUTTON_START)
    check(paused and menu._inspect_held, "pause remembers a mixed inspect hold")
    key(KEY_K,false)
    await frames(2)
    check(Input.is_action_pressed("inspect") and menu._inspect_held, "keep inspect until both release")
    button(JOY_BUTTON_X,false)
    await frames(2)
    check(not Input.is_action_pressed("inspect") and not menu._inspect_held, "last release clears paused hold")
    check(menu.journal.store(3), "seed an independent record before testing Delete")
    var saved: Dictionary = menu.journal.revision(3)
    menu._show_page(menu.Page.LOAD)
    menu.saves.cards[3].grab_focus()
    for confirm in ["A", "Enter", "immediate Enter"]:
        await tap(KEY_DELETE)
        axis(JOY_AXIS_LEFT_X, 0.92)
        await frames(6)
        check(menu.get_node("Dialog/Page/Accept").has_focus(), "select Delete with the stick")
        axis(JOY_AXIS_LEFT_X, -0.92)
        if confirm == "A":
            await press(JOY_BUTTON_A)
        elif confirm == "Enter":
            await tap(KEY_ENTER)
        else:
            # Dispatch the keyboard before the deferred stick decision.
            key(KEY_ENTER, true)
            Input.flush_buffered_events()
            key(KEY_ENTER, false)
            await frames(4)
        axis(JOY_AXIS_LEFT_X, 0.0)
        check(not menu.dialog.visible and menu.journal.revision(3) == saved and menu.saves.cards[3].has_focus(),
                "reversing to Cancel before %s leaves the record and selection intact" % confirm)
    # Send both physical events in one batch. Adding a simulated arrow
    # or Enter to the end of this queue once deleted the selected slot.
    for cancel in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_B, JOY_BUTTON_A]:
        await tap(KEY_DELETE)
        if cancel != JOY_BUTTON_A:
            await press(JOY_BUTTON_DPAD_RIGHT)
            check(menu.get_node("Dialog/Page/Accept").has_focus(), "D-pad selects Delete")
        var second := KEY_RIGHT if cancel == JOY_BUTTON_A else KEY_ENTER
        button(cancel, true, false)
        key(second, true)
        Input.flush_buffered_events()
        await frames(2)
        button(cancel, false)
        key(second, false)
        await frames(4)
        check(not menu.dialog.visible and menu.page == menu.Page.LOAD and menu.saves.cards[3].has_focus(),
                "no buffered press reaches the page behind Cancel")
        check(menu.journal.revision(3) == saved and not pad._held.has(Vector2i(DEVICE, cancel)),
                "same-batch pad and keyboard preserve the record and release the button")
    await press(JOY_BUTTON_B)
    await press(JOY_BUTTON_START)
    button(JOY_BUTTON_X,true)
    await frames(3)
    check(Input.is_action_pressed("inspect"), "inspect hold with remapped keyboard")
    pad._connection(DEVICE,false)
    await frames(3)
    check(paused and not Input.is_action_pressed("inspect") and pad._held.is_empty(), "unplug releases and pauses")
    await press(JOY_BUTTON_START)
    check(not paused, "start resumes")
    axis(JOY_AXIS_LEFT_X,-0.9)
    root.focus_exited.emit()
    await frames(3)
    check(paused and not Input.is_action_pressed("left"), "focus releases stick")
    root.focus_entered.emit()
    await frames(3)
    await tap(KEY_ESCAPE)
    check(not Keys.using_pad and not paused, "keyboard takes over")
    for logical in Keys.CAPTIONS:
        check(logical in Pad.BASIC.values() or logical in Pad.TOOLS.values() or logical in Pad.MENUS.values(),
                "mapped " + str(logical))
    button(JOY_BUTTON_DPAD_RIGHT,true)
    check(Input.is_action_pressed("right"), "held direction before shutdown")
    root.close_requested.emit()
    check(menu._closing and not menu.game and not pad.is_processing_input(), "pad closes with the session")
    button(JOY_BUTTON_A,true)
    axis(JOY_AXIS_LEFT_Y,0.85)
    axis(JOY_AXIS_LEFT_Y,0)
    button(JOY_BUTTON_DPAD_RIGHT,false)
    button(JOY_BUTTON_A,false)
    check(pad._held.is_empty() and pad._queued.is_empty() and not Input.is_action_pressed("right"),
            "late buttons and stick motion cannot reactivate a disposed scene")
    print("Controller · %d checks, %d failures" % [checks,failures])
    await close_desktop()
