extends "res://tests/gamepad.gd"
## A keyboard or controller release can arrive while the window is being deactivated.
## Exercise the same evidence three ways, leaving the last clue deliberately unsolved.
const Mouse := preload("res://tests/pointer_input.gd")


func trace() -> void:
    book.growth.earn(580,3000)
    for id in ["MOV_BASE","UI_LENS","UI_RING"]:
        check(book.growth.purchase(id), "fixture " + id)
    for item in book.growth.upgrades:
        if not book.growth.has(item.id) and item.id != "SYS_OWL":
            check(book.growth.purchase(item.id), "fixture " + item.id)
    book.evidence = 31
    book.solved = 0
    book.growth.research.inherit_until(1)
    book.stage = Stage.TRACE
    book.growth.last_badge = ""
    game.growth.bind(book.growth,-1)
    game.world.reset_position(alley_x("Drain") - 5)
    game.world.apply_stage()
    game._field()
    await frames(31)


func blur(auto_pause: bool, controller: bool) -> void:
    prefs.change("focus_pause",int(auto_pause))
    if controller:
        button(JOY_BUTTON_X,true)
    else:
        key(KEY_E,true)
    await frames(27)
    check(game.mode == Mode.RING and not game._pointer_ring and game.choice == 0, "hold before blur")
    root.focus_exited.emit()
    await frames(3)
    if controller:
        button(JOY_BUTTON_X,false)
    else:
        key(KEY_E,false)
    await frames(6)
    check((menu.page == Menu.Page.PAUSE) == auto_pause, "honor focus pause preference")
    check(not Input.is_action_pressed(&"inspect") and book.solved == 6, "focus release never submits")
    root.focus_entered.emit()
    await frames(5)
    if menu.page == Menu.Page.PAUSE:
        await tap(KEY_ESCAPE)
    await frames(18)
    check(game.mode == Mode.FIELD and book.solved == 6, "resume without a pending comparison")


func play() -> void:
    if DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return
    await boot()
    await choose("New")
    await frames(44)
    sync_game()
    await finish_lines()
    await trace()
    var hud = game.hud
    await tap(KEY_TAB)
    await tap(KEY_D)
    for nested in [KEY_B, KEY_N]:
        await tap(nested)
        check(game.mode == Mode.BENCH, "nested shortcut from clue bag")
        await tap(KEY_ESCAPE)
        check(game.mode == Mode.BAG and game.choice == 1, "same clue after nested shortcut")
    await tap(KEY_TAB)
    await frames(20)
    await tap(KEY_ENTER)
    check(game.mode == Mode.RING and game._pointer_ring, "tap pins the ring without holding")
    await tap(KEY_ENTER)
    check(game.mode == Mode.RING and not book.solved, "double tap cannot submit the default")
    await tap(KEY_LEFT)
    check(game.choice == 3 and game.mode == Mode.RING, "choose with both hands off Inspect")
    await tap(KEY_ESCAPE)
    check(game.mode == Mode.FIELD and not book.solved, "cancel a pinned comparison")
    await frames(20)
    await Mouse.hit(hud.prompt)
    await frames(20)
    check(game.mode == Mode.RING and game._pointer_ring, "pointer opens comparison")
    await Mouse.hit(hud.ring.get_node("Slot3"))
    await frames(20)
    check(game.choice == 3 and book.solved == 0, "selection does not submit")
    await tap(KEY_F10)
    check(menu.page == Menu.Page.PAUSE, "pause comparison")
    await tap(KEY_ESCAPE)
    check(game.mode == Mode.RING and game.choice == 3, "click selection survives pause")
    await Mouse.send(self, Vector2(850,615), MOUSE_BUTTON_RIGHT)
    check(game.mode == Mode.FIELD and book.solved == 0, "right-click cancels")
    key(KEY_ENTER,true)
    await frames(26)
    check(game.mode == Mode.RING and not game._pointer_ring, "Return hold")
    await tap(KEY_F10)
    key(KEY_ENTER,false)
    await frames(20)
    await tap(KEY_ESCAPE)
    check(game.mode == Mode.FIELD and book.solved == 0, "release during pause cancels")
    await frames(24)
    await Mouse.hit(hud.prompt)
    await frames(22)
    await Mouse.hit(hud.ring.get_node("Slot3"))
    await frames(10)
    await Mouse.hit(hud.ring.get_node("Instruction/Apply/Caption"))
    check(game.mode == Mode.TALK and book.solved == 4, "click to submit the selected evidence")
    await finish_lines()
    game.world.reset_position(alley_x("Capsule") - 5)
    await frames(30)
    key(KEY_KP_ENTER,true)
    await frames(32)
    await tap(KEY_DOWN)
    await tap(KEY_DOWN)
    key(KEY_KP_ENTER,false)
    await frames(10)
    check(game.mode == Mode.TALK and book.solved == 6, "numpad hold and arrows")
    await finish_lines()
    game.world.reset_position(alley_x("Hat"))
    await frames(28)
    for auto_pause in [false,true]:
        await blur(auto_pause,false)
        await blur(auto_pause,true)
    await press(JOY_BUTTON_X)
    await frames(12)
    check(game.mode == Mode.RING and game._pointer_ring, "pad tap pins ring")
    await press(JOY_BUTTON_B)
    check(game.mode == Mode.FIELD and book.solved == 6, "pad back does not submit")
    prefs.change("focus_pause",0)
    key(KEY_D,true)
    await frames(10)
    root.focus_exited.emit()
    await frames(8)
    check(not Input.is_action_pressed(&"right"), "blur releases movement without key-up")
    key(KEY_D,false)
    root.focus_entered.emit()
    await frames(5)
    game.world.reset_position(alley_x("Hat"))
    await frames(25)
    prefs.rebind(KEY_E, KEY_J)
    await tap(KEY_J)
    await tap(KEY_RIGHT)
    await tap(KEY_J)
    check(game.mode == Mode.TALK and book.solved == 7, "remapped tap, choose, tap submits once")
    print("Evidence controls · %d checks, %d failures" % [checks,failures])
    await close_desktop()
