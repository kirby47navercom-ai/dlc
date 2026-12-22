extends "res://tests/upper_routes.gd"

const Mouse := preload("res://tests/pointer_input.gd")
var note: Control
var leaps := 0
var flips := 0


# Keep the guide, pressure meter and layer button. Never steer the detective
# by clicking an illustrated movement key, even on a live jump.
func leap(route: String, second := false, rise := false) -> void:
    await pause(4)
    var target: Node2D = game.roofs.get_node(route)
    check(note.visible and note.charge.visible and note._next == target, "arrow toward " + route)
    var start := hero.position
    for cmd in [note.hold, note.jump, note.step_key, note.up, note.dash]:
        check(not cmd.clickable and cmd.mouse_filter == Control.MOUSE_FILTER_IGNORE,
                "passive movement cue " + cmd.name)
    await Mouse.hit(note.hold.get_node("Caption"))
    await Mouse.hit(note.jump.get_node("Caps/First"))
    await pause(8)
    check(hero.position.is_equal_approx(start) and not hero.crouched and not note.pressure.visible,
            "no jump or charge on a click")
    var swap: bool = note.swap.visible
    var hits := flips
    watch_jump(second, rise, swap)
    await pilot.leap_to(target, second, rise)
    check(flips == hits + int(swap), "one layer switch when needed")
    check(hero.is_on_floor() and absf(hero.global_position.y - target.global_position.y) < 2, "land " + route)
    leaps += 1


func watch_jump(second: bool, rise: bool, swap: bool) -> void:
    await pause(12)
    check(note.pressure.visible and note.pressure.anchor_right > 0 and note.pressure.anchor_right < 1,
            "charge with the crouch key")
    await pause(11)
    check(hero.crouched and hero.traversal.reserve > 0, "charge ready")
    for tick in 10:
        await physics_frame
        if hero.is_on_floor() or note.pressure.visible:
            continue
        if swap:
            if not note.swap.clickable:
                continue
            var at := Mouse.center(note.swap)
            for down in [true,false]:
                var click := InputEventMouseButton.new()
                click.button_index = MOUSE_BUTTON_LEFT
                click.pressed = down
                click.position = at
                root.push_input(click,true)
            check(note._next.available, "the layer button still switches the deck")
            flips += 1
        break
    check(not hero.is_on_floor() and not note.pressure.visible, "release charge at launch")
    if second:
        await cue(note.step_key)
    if rise:
        await cue(note.jet)


func cue(command: Control) -> void:
    for tick in 140:
        await physics_frame
        if command.modulate == note.ready_ink:
            check(not note.step_key.clickable and not note.up.clickable and not note.dash.clickable,
                    "apex cue shows timing without steering")
            return
    check(false, "missing apex cue "+command.name)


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
    await pause(25)
    check(not dash.clickable and is_equal_approx(hero.position.x, start) and hero._dash_time <= 0,
            "street dash is a hint")
    await tap(KEY_SHIFT)
    await pause(3)
    check(hero._dash_time > 0 and absf(hero.position.x-start) > 20, "direct input dashes")
    await Mouse.hit(dash)
    await pause(41)
    check(hero._dash_time <= 0 and is_zero_approx(hero.velocity.x), "no queued dash after cooldown")
    game.hud.hint("황동 고리 아래에서 F   와이어")
    await pause(15)
    var wire: Control = game.hud.notice.get_node("Input/Second")
    check(wire.is_visible_in_tree() and wire.keys == "F" and not wire.clickable, "wire key is a cue")
    print("PASS %d keyboard leaps, %d mouse layer switches, no pointer movement" % [leaps,flips])
    await finish_route()
