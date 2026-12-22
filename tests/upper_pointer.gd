extends "res://tests/upper_routes.gd"

const Mouse := preload("res://tests/pointer_input.gd")
var note: Control
var leaps := 0
var flips := 0


# No repositioning. Each leap uses the shown keycap and the live physics clock.
func leap(route: String, second := false, rise := false) -> void:
    await pause(4)
    var target: Node2D = game.roofs.get_node(route)
    check(note.visible and note.charge.visible and note._next == target, "arrow toward " + route)
    var start_y := hero.position.y
    await Mouse.hit(note.charge.get_node("Hold/Caption"))
    check(note.pressure.visible and note.pressure.anchor_right > 0 and note.pressure.anchor_right < 1, "show charge building")
    await pause(23)
    check(hero.crouched and hero.traversal.reserve > 0 and note.pressure.anchor_right == 1, "charge by clicking the caption")
    if leaps == 0:
        await Mouse.hit(note.charge.get_node("Hold/Caps/First"))
        check(not hero.crouched, "second click releases")
        await Mouse.hit(note.charge.get_node("Hold"))
        await pause(23)
    await Mouse.hit(note.charge.get_node("Jump/Caps/First"))
    check(not note.pressure.visible, "release charge at launch")
    check(not hero.is_on_floor() and not hero.crouched and hero.position.y < start_y, "leave " + route)
    if note.swap.visible:
        check(note.swap.clickable and not target.available, "layer available only after launch")
        await Mouse.hit(note.swap)
        check(target.available and not note.swap.clickable, "activate platform once")
        flips += 1
    if second:
        await apex()
        check(note.step_key.modulate == note.ready_ink, "air step cue")
        await Mouse.hit(note.step_key)
        check(hero.traversal.stepped and hero.velocity.y < 0 and not note.step_key.clickable, "air step")
    if rise:
        await apex()
        check(note.jet.modulate == note.ready_ink, "up dash cue")
        await Mouse.hit(note.jet.get_node("Dash/Caption"))
        check(hero.traversal.aimed and hero.traversal.vector == Vector2.UP and not note.jet.get_node("Up").clickable, "aim up")
    for tick in 240:
        if hero.is_on_floor():break
        await physics_frame
    check(hero.is_on_floor() and absf(hero.global_position.y - target.global_position.y) < 2, "land " + route)
    leaps += 1


func apex() -> void:
    for tick in 118:
        if hero.velocity.y >= -95: return
        await physics_frame
    check(false, "apex")


func run() -> void:
    begin_route(6)
    note = game.get_node("HUD/ClimbNote")
    var data = game.state
    data.unlock_old(["MOV_BASE","MOV_AGILE","MOV_DASH","MOV_WIRE","MOV_FLOW","SYS_REVERT","UI_GUIDE",
            "GFX_01","GFX_02","GFX_03","GFX_04","GFX_05","GFX_06","GFX_07",
            "ANI_01","ANI_02","ANI_03","ANI_04","ANI_05","ANI_06"])
    for proof in ["weight","rails","cool","glass","roller","bridge","wing"]:
        data.research.prove(proof)
    await enter(0)
    await pilot.walk_to(868)
    await leap("../Paths/Awning")
    await pause(4)
    await Mouse.hit(note.charge.get_node("Jump"))
    key(KEY_A, true)
    await pause(4)
    check(hero.velocity.x < 0 and not is_finite(hero._pointer_goal), "direction overrides the target")
    key(KEY_A, false)
    await pause(80)
    await leap("Decks/PunchLoft", true, true)
    await enter(5)
    await pilot.walk_to(5300)
    await leap("../Paths/Control2")
    await leap("Decks/Slip")
    await leap("Decks/Shaft", true)
    await leap("Decks/Log", true)
    await enter(6)
    await pilot.walk_to(3580)
    await leap("Decks/Tint")
    await leap("Decks/Beam", true)
    await leap("Decks/Aurora", true)
    await leap("Decks/Dome", true)
    # Two physics ticks may share a draw. The first signal precedes the HUD update.
    await process_frame
    await process_frame
    check(leaps == 10 and flips == 7 and not note.visible, "all prompts")
    await enter(4)
    game.hud.hint("첫 차양 끝에서 점프    ·    Shift   대시    ·    R   옥상에서 호외 추적")
    await pause(16)
    var dash: Control = game.hud.notice.get_node("Input/Second")
    var start := hero.position.x
    check(dash.is_visible_in_tree() and dash.keys == "Shift", "press district hint")
    await Mouse.hit(dash)
    check(hero._dash_time > 0, "street dash starts on click")
    # Mouse.hit spans render frames. At 240 Hz that can be just one physics step.
    await pause(2)
    check(absf(hero.position.x-start) > 20, "street dash moves the detective")
    await Mouse.hit(dash)
    await pause(41)
    check(hero._dash_time <= 0 and is_zero_approx(hero.velocity.x), "no queued dash after cooldown")
    print("PASS %d rooftop leaps, %d midair layer changes by mouse" % [leaps,flips])
    await finish_route()
