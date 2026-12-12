extends SceneTree
## godot --headless --fixed-fps 60 --script res://tests/motion_feel.gd
## No campaign scene, files or saves. Test both sides of each input window.
const HERO := preload("res://actors/detective.tscn")
const PROFILE := preload("res://growth/state.gd")
var actor
var jumps := 0
var dashes := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL ", message, " at ", actor.position, " velocity ", actor.velocity)


func frames(count: int) -> void:
    for i in count:
        await physics_frame


func spawn(pos: Vector2, upgrades = null) -> void:
    if actor:
        actor.free()
    jumps = 0
    dashes = 0
    actor = HERO.instantiate()
    actor.position = pos
    root.add_child(actor)
    actor.jumped.connect(func(): jumps += 1)
    actor.dashed.connect(func(): dashes += 1)
    if upgrades != null:
        var model := PROFILE.new()
        model.unlock_old(upgrades)
        actor.configure(model)


func edge(delay: int, expected: bool, upgrades) -> bool:
    spawn(Vector2(255, -1), upgrades)
    await frames(5)
    check(actor.is_on_floor(), "start on ledge")
    check(is_equal_approx(actor.coyote_time, 0.10) and is_equal_approx(actor.jump_buffer_time, 0.12), "jump windows")
    Input.action_press(&"right")
    for i in 30:
        await physics_frame
        if not actor.is_on_floor():
            break
    Input.action_release(&"right")
    check(not actor.is_on_floor(), "left the ledge")
    await frames(delay)
    Input.action_press(&"jump")
    await frames(3)
    Input.action_release(&"jump")
    check(jumps == int(expected) and (actor.velocity.y < 0) == expected, "edge delay %d" % delay)
    return true


func queue_jump(height: float, mode: String) -> bool:
    spawn(Vector2(0, -height), ["MOV_BASE"])
    actor.velocity.y = 450.0
    await physics_frame
    Input.action_press(&"jump")
    await physics_frame
    Input.action_release(&"jump")
    check(not actor.is_on_floor() and jumps == 0, "jump queued in air")
    if mode == "menu":
        actor.can_move = false
        actor.can_move = true
    elif mode == "travel":
        actor.arrive()
    await frames(16)
    check(jumps == int(mode == "soon"), "queued jump " + mode)
    return true


func landing(sign_x: float) -> bool:
    spawn(Vector2(0, -118), ["MOV_BASE"])
    var key := &"left" if sign_x < 0 else &"right"
    Input.action_press(key)
    await frames(4)
    Input.action_release(key)
    var offset := Vector2(-3, 1)
    actor.art.position = offset
    var lowest := 1.0
    for i in 28:
        await physics_frame
        var art: Transform2D = actor.art.transform
        check(art.origin == offset, "presentation offset")
        check(art.y.y >= 0.95 and art.y.y <= 1.0 and is_zero_approx(art.y.x), "upright and bounded")
        check(sign_x * art.x.x >= 1 and sign_x * art.x.x <= 1.05, "facing and width")
        if not actor.is_on_floor():
            check(art.y.is_equal_approx(Vector2.DOWN), "no midair stretch")
        else:
            lowest = minf(lowest, art.y.y)
            check(absf(actor.position.y) < 1, "shoes on floor")
    check(lowest < 0.98 and actor.art.transform.y.is_equal_approx(Vector2.DOWN), "brief landing impact and recovery")
    return true


func gates() -> bool:
    spawn(Vector2(0, -95), [])
    Input.action_press(&"jump")
    Input.action_press(&"sprint")
    await frames(25)
    check(actor.is_on_floor() and jumps == 0 and dashes == 0, "stripped abilities unavailable")
    check(actor.art.transform.y == Vector2.DOWN and not actor.get_node("DashSteam").visible, "stripped visuals")
    Input.action_release(&"jump")
    Input.action_release(&"sprint")
    var model := PROFILE.new()
    model.unlock_old(["MOV_BASE"])
    actor.configure(model)
    await frames(2)
    actor.can_move = false
    Input.action_press(&"jump")
    actor.can_move = true
    await frames(3)
    check(jumps == 0, "menu confirm must not jump")
    Input.action_release(&"jump")
    await frames(2)
    Input.action_press(&"jump")
    await frames(3)
    check(jumps == 1, "fresh press after menu")
    Input.action_release(&"jump")
    return true


func dash(sign_x: float) -> bool:
    spawn(Vector2(0, -1), ["MOV_BASE", "MOV_DASH"])
    await frames(4)
    var key := &"left" if sign_x < 0 else &"right"
    Input.action_press(key)
    Input.action_press(&"sprint")
    await frames(2)
    var steam: CPUParticles2D = actor.get_node("DashSteam")
    check(dashes == 1 and sign_x * actor.velocity.x == actor.dash_speed, "one dash at original speed")
    check(steam.emitting and steam.one_shot and sign_x * steam.direction.x < 0, "one reverse steam burst")
    Input.action_release(key)
    await frames(40)
    Input.action_release(&"sprint")
    check(dashes == 1 and not steam.emitting, "no repeat or lingering emission")
    return true


func run() -> void:
    var ground := StaticBody2D.new()
    var shape := CollisionShape2D.new()
    var floor_shape := RectangleShape2D.new()
    floor_shape.size = Vector2(600, 40)
    shape.position.y = 20
    shape.shape = floor_shape
    ground.add_child(shape)
    root.add_child(ground)
    check(await edge(3, true, null), "pre-theft")
    check(await edge(5, true, ["MOV_BASE"]), "coyote")
    check(await edge(7, false, ["MOV_BASE"]), "late")
    check(await edge(2, false, []), "stripped")
    for mode in ["soon", "menu", "travel", "expired"]:
        check(await queue_jump(150 if mode == "expired" else 54, mode), "buffer")
    check(await gates(), "unlocks")
    for side in [-1.0, 1.0]:
        check(await landing(side), "landing")
        check(await dash(side), "dash")
    print("Motion: ledges, buffered input, reset, menus, landings and dash in both directions. %d failures" % failures)
    quit(1 if failures else 0)
