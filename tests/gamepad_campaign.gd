extends "res://tests/front_campaign.gd"
## Same route and progress checks as front_campaign. Every event delivered
## to the game is a joystick button or trigger, including cold start and menus.
const Pad := preload("res://interface/keys/gamepad.gd")
const Slots := preload("res://case/journal.gd")
const DEV := 149
var quick_restores := 0


func spawn() -> void:
    device_name = "controller"
    super.spawn()
    if starts == 1:
        # Swapped keyboard bindings expose any driver still sending raw
        # keyboard events instead of following the controller's input path.
        for pair in [[KEY_A,KEY_D],[KEY_E,KEY_K],[KEY_SPACE,KEY_SHIFT],[KEY_TAB,KEY_B],
                [KEY_X,KEY_L],[KEY_T,KEY_F],[KEY_M,KEY_C],[KEY_F5,KEY_F8]]:
            check(menu.prefs.rebind(pair[0],pair[1]),"Remap " + str(pair[0]))
        menu.prefs.language.trace = true
        menu.prefs.change("locale",1)
        menu.prefs.change("type_size",2)


func reload_city() -> void:
    var target := 1 - int(menu.prefs.values.locale)
    # Keep the two finale replays on their original autosaves. For the eleven
    # mid-case checks, load the same progress in the opposite language first.
    var quick: bool = city.record.level < 7
    var session: int = game.get_instance_id()
    if quick:
        await frames(6)
        check(game.save_reason().is_empty(),"Safe save point")
        var prior := FileAccess.get_sha256(menu.journal.path(Slots.AUTO))
        await tap(KEY_F5)
        check(not menu.journal.inspect(Slots.QUICK).state.is_empty(),"Controller quicksave")
        check(FileAccess.get_sha256(menu.journal.path(Slots.AUTO)) == prior,"Separate autosave")
    menu.prefs.change("locale",target)
    if quick:
        await tap(KEY_F9)
        check(paused and menu.get_node("Dialog/Page/Cancel").has_focus(),"Protected controller quickload")
        var prompt: Label = menu.get_node("Dialog/Page/Body")
        check(prompt.get_line_count() == 2 and tr(menu.story.get_child(city.zone).region) in prompt.text,
                "Quickload shows the saved district and fits the paper")
        await tap(KEY_ESCAPE)
        check(not paused and game.get_instance_id() == session,"Cancel keeps the live investigation")
        await tap(KEY_F9)
        await tap(KEY_RIGHT)
        await tap(KEY_ENTER)
        await frames(10)
        bind_city_session()
        check(not paused and game.get_instance_id() != session and city.mode == city.Mode.FIELD,"Quickload session")
        quick_restores += 1
    await super.reload_city()
    check(TranslationServer.get_locale() == ("en" if target else "ko"),"Language on Continue")
    check(menu.prefs.values.type_size == 2,"Large dialogue on Continue")


func districts() -> void:
    await super.districts()
    check(quick_restores == resumes, "One bilingual quickload at each story resume")
    print("PASS ",quick_restores," ",device_name," quickloads across languages")
    for source in menu.prefs.language.missing:
        printerr("FAIL missing controller text ",source)
    check(menu.prefs.language.missing.is_empty(),"Controller prompts in both languages")


func _pad(button: int, down: bool) -> void:
    if button == Pad.LT or button == Pad.RT:
        var axis := InputEventJoypadMotion.new()
        axis.axis = JOY_AXIS_TRIGGER_LEFT if button == Pad.LT else JOY_AXIS_TRIGGER_RIGHT
        axis.axis_value = 1.0 if down else 0.0
        axis.device = DEV
        Input.parse_input_event(axis)
    else:
        var event := InputEventJoypadButton.new()
        event.button_index = button
        event.device = DEV
        event.pressed = down
        Input.parse_input_event(event)


func send_input(code: Key, pressed: bool) -> void:
    var input: int = {KEY_RIGHT:KEY_D, KEY_UP:KEY_W, KEY_ENTER:KEY_SPACE}.get(code,code)
    if input in Pad.BASIC.values():
        _pad(Pad.BASIC.find_key(input),pressed)
        return
    var tools := input in Pad.TOOLS.values()
    var buttons := Pad.TOOLS if tools else Pad.MENUS
    var modifier := JOY_BUTTON_LEFT_SHOULDER if tools else Pad.LT
    if not input in buttons.values():
        push_error("Missing pad mapping for " + OS.get_keycode_string(code))
        quit(1)
        return
    if pressed:
        _pad(modifier,true)
    _pad(buttons.find_key(input),pressed)
    if not pressed:
        _pad(modifier,false)
