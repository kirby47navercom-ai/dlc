extends "res://tests/front_end.gd"
## Street instructions are inert. Nearby interaction buttons still receive real pointer events.
const Mouse := preload("res://tests/pointer_input.gd")
var action: Control
var notice: Control


func play() -> void:
    if DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return
    await boot()
    await gestures()
    await click(menu.items.get_node("New"))
    await frames(54)
    if not menu.game:
        check(false, "enter the alley")
        quit(1)
        return
    sync_game()
    notice = game.hud.notice.get_node("Input")
    action = game.hud.prompt.get_node("Input/First")
    await opening()
    await boxes()
    await drain()
    await colour_restore()
    receipt_time()
    print("Field pointer · %d checks, %d failures" % [checks, failures])
    await close_desktop()


func receipt_time() -> void:
    for language in 2:
        prefs.change("locale", language, false)
        var state := preload("res://growth/state.gd").new()
        state.badge("ACH_CASE1")
        state.badge("ACH_DEEP")
        state.unlock_old(["SYS_INTER"])
        var pickup: float = game.growth._receipt_seconds(state.reward("patrol", 0, false, 1, false, false, true))
        var total: float = game.growth._receipt_seconds(state.reward("inspect"))
        check(pickup >= 2.4 and total > pickup + 1.5 and total <= game.growth.max_receipt_seconds,
                "extra time to read the combined badge, level and job with locale %d" % language)
    prefs.change("locale", 0, false)


func gestures() -> void:
    await click(menu.items.get_node("Controls"))
    var guide: Control = menu.controls
    await Mouse.hit(guide.get_node("Tabs/Mouse"))
    for language in 2:
        prefs.change("locale", language, false)
        await frames(18)
        var label: Label = guide.get_node("Hint")
        check(guide.get_node("MouseGuide").is_visible_in_tree() and label.get_line_count() == 2,
                "movement hint fits both lines")
        var done := "keyboard or controller" if language else "키보드나 패드"
        check(done in label.tr(label.text), "mouse movement hint matches language")
        for gesture in guide.get_node("MouseGuide").get_children():
            check(gesture.get_node("Example").get_line_count() == 1, "gesture fits " + gesture.name)
        await snap("mouse_guide_" + ("en" if language else "ko"))
    prefs.change("locale", 0, false)
    await Mouse.send(self, Vector2(583, 446), MOUSE_BUTTON_RIGHT)
    check(menu.page == Menu.Page.TITLE, "right-click returns from mouse guide")


func hold_notice(cap: Control) -> void:
    var pointer := InputEventMouseMotion.new()
    pointer.relative = Vector2(17, -8)
    # Short notices keep this check about the pointer, not the reading pace.
    game.hud.notice_pace = 1000.0
    for reduced in [1, 0]:
        prefs.change("motion", reduced, false)
        game.hud.lesson(game.text.controls, 0.5, true)
        await frames(18)
        pointer.position = Mouse.center(cap)
        root.push_input(pointer, true)
        await frames(50)
        check(cap.is_visible_in_tree() and is_equal_approx(game.hud.notice.modulate.a, 1.0),
                "read a command past its timeout at full opacity")
        if reduced:
            pointer.position = Vector2(920, 540)
            root.push_input(pointer, true)
            await frames(20)
            check(not cap.is_visible_in_tree(), "leave the notice to let it close")
    # No new mouse movement. A replacement must have its own deadline.
    game.hud.hint(game.text.controls, 0.4)
    await frames(60)
    check(not cap.is_visible_in_tree(), "the pointer does not pin a replacement")
    game.hud.lesson(game.text.controls, 0.5, true)
    await frames(15)
    pointer.position = Mouse.center(cap)
    root.push_input(pointer, true)
    await frames(45)


func opening() -> void:
    for i in 16:
        if game.mode != Mode.TALK:
            break
        await Mouse.send(self, Vector2(850, 57))
    await frames(21)
    check(game.mode == Mode.FIELD and actor.position.is_equal_approx(game.world.spawn),
            "closing dialogue does not walk or jump through the new tip")
    var start: Vector2 = actor.position
    var move := notice.get_node("First")
    await hold_notice(move.get_node("Caps/First"))
    check(not move.clickable and move.get_node("Caption").mouse_filter == Control.MOUSE_FILTER_IGNORE,
            "no hand cursor on direction hints")
    await Mouse.hit(move.get_node("Caps/First"))
    await frames(17)
    check(actor.position.is_equal_approx(start), "no step on the left cap")
    check(prefs.rebind(KEY_D, KEY_J), "change right to J")
    prefs.change("locale", 1)
    game.hud.lesson(game.text.controls, 5, true)
    await frames(12)
    await Mouse.hit(move.get_node("Caps/Second"))
    await Mouse.hit(notice.get_node("Second/Caption"))
    await frames(13)
    check(actor.position.is_equal_approx(start) and actor.is_on_floor(), "remapped right and English jump are passive")
    key(KEY_J, true)
    await frames(10)
    key(KEY_J, false)
    await frames(4)
    check(actor.position.x > start.x + 35, "the rebound direction still works")
    prefs.reset_keys()
    prefs.change("locale", 0)
    game.hud.lesson(game.text.controls, 5, true)
    await frames(14)
    var floor_x: float = actor.position.x
    await Mouse.hit(move.get_node("Caption"))
    await Mouse.drag(self, [Vector2(1400, 750), Vector2(100, 690), Vector2(420, 790)])
    await Mouse.send(self, Vector2(1550, 812))
    await frames(24)
    check(actor.position.x == floor_x and actor.is_on_floor(), "empty pavement, drag and walk label do not move")
    await go(930, false)
    await frames(10)
    await inert_jump()
    await tap(KEY_SPACE)
    await go(1320)
    await frames(42)
    check(actor.is_on_floor() and actor.position.x > alley_x("Crate") and not action.is_visible_in_tree(),
            "clear the crate with keys and retire the prompt")
    await snap("mouse_across")


func inert_jump() -> void:
    var start: Vector2 = actor.position
    check(action.is_visible_in_tree() and action.keys == "Space" and not action.clickable,
            "jump key is an instruction")
    check(game.hud.prompt.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the prompt border cannot jump")
    for part in ["Caption", "Caps/First"]:
        await Mouse.hit(action.get_node(part))
        await frames(12)
        check(actor.is_on_floor() and actor.position.is_equal_approx(start), "no jump from " + part)


func boxes() -> void:
    var crate: Node2D = game.world.spots.get_node("Crate")
    await go(crate.position.x + crate.reach - 7.0, false)
    await frames(15)
    await inert_jump()
    await tap(KEY_F10)
    check(paused, "pause at a walk instruction")
    await tap(KEY_F10)
    var paused_at: Vector2 = actor.position
    await frames(46)
    check(actor.position == paused_at and actor.position.x > crate.position.x, "no deferred walk after resume")
    await tap(KEY_SPACE)
    await go(895)
    await frames(36)
    check(actor.position.x < crate.position.x - crate.reach and actor.is_on_floor(), "cross back to the left")
    book.stage = Stage.CENSORED
    game.growth.bind(book.growth, -1)
    game.world.apply_stage()
    game._field()
    game.hud.lesson(game.text.controls, 5)
    await frames(24)
    await Mouse.hit(notice.get_node("Second/Caps/First"))
    await frames(12)
    check(actor.is_on_floor() and not actor.mobility, "a stale jump hint cannot restore movement")
    book.evidence = 3
    book.growth.earn(6, 45)
    check(book.growth.purchase("MOV_BASE"), "restore mobility")
    book.sync()
    game.world.apply_stage()
    game._field()
    for side in [-1, 1]:
        game.world.reset_position(crate.position.x + side * 139.0)
        await frames(24)
        await inert_jump()
        await tap(KEY_SPACE)
        await go(crate.position.x, false)
        await frames(38)
        check(game._on_moved_crate() and action.is_visible_in_tree(), "climb onto box from %d" % side)
        if side == 1:
            await snap("mouse_crate")
            await check_silhouette()
        await inert_jump()
        await tap(KEY_SPACE)
        await frames(8)
        await go(548, false)
        await frames(30)
        check(actor.is_on_floor() and game.world.nearby() == game.world.spots.get_node("Awning"),
                "second jump onto the canopy")
    await snap("mouse_canopy")
    await Mouse.hit(action.get_node("Caption"))
    check(book.found(4), "inspect the invoice from the canopy")
    await finish_lines()


func drain() -> void:
    game.world.reset_position(alley_x("Drain"))
    await frames(25)
    check(action.is_visible_in_tree() and action.keys == "S", "crouch prompt")
    await Mouse.hit(action.get_node("Caption"))
    await frames(12)
    check(not actor.crouched and not action.clickable and action.keys == "S", "no click to crouch")
    key(KEY_S, true)
    await frames(8)
    check(actor.crouched and action.clickable and action.keys == "E", "swap to inspect")
    await Mouse.hit(action.get_node("Caption"))
    key(KEY_S, false)
    check(book.found(8), "inspect through the crouch prompt")
    await finish_lines()


func check_silhouette() -> void:
    check(actor.clip.use_parent_material, "neutral print before the first pigment")
    if evidence_dir.is_empty():
        return
    await RenderingServer.frame_post_draw
    var frame := root.get_texture().get_image()
    var scale := Vector2(frame.get_size()) / root.get_visible_rect().size
    var feet: Vector2 = actor.art.get_global_transform_with_canvas().origin
    var light := 0
    var total := 0
    # Sample the body, excluding the white prompt and the crate underneath.
    for y in range(-128, -22, 4):
        for x in range(-50, 50, 4):
            var ink := frame.get_pixelv(Vector2i((feet + Vector2(x, y)) * scale))
            if ink.r > 0.62 and absf(ink.r - ink.g) < 0.03 and absf(ink.b - ink.g) < 0.03:
                light += 1
            total += 1
    check(light > total / 3.0, "Nora stands out from the unpainted canopy")


func colour_restore() -> void:
    book.growth.earn(20, 500)
    game.growth._preview("GFX_01")
    check(not actor.clip.use_parent_material, "preview restores the actual picture")
    game.growth._preview("")
    check(actor.clip.use_parent_material, "leaving the preview returns to paper")
    check(book.growth.purchase("GFX_01"), "restore pigment")
    game.growth.refresh()
    await frames(8)
    for clip in actor.art.get_children():
        if clip is AnimatedSprite2D:
            check(not clip.use_parent_material and clip.material != null, "restored pose %s" % clip.name)
