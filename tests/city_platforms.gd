extends SceneTree
## godot --headless --fixed-fps 60 --script res://tests/city_platforms.gd
## Start at each street's spawn and reach the upper floors using only normal keyboard input.
const Campaign := preload("res://city/campaign.tscn")

var game
var hero: CharacterBody2D
var file := "user://city_platforms_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]


func _initialize() -> void:
    node_added.connect(preload("res://tests/checkpoint_guard.gd").watch)
    run.call_deferred()


func check(ok: bool, message: String) -> void:
    if ok:
        return
    printerr("FAIL ", message, " zone=", game.zone, " position=", hero.position,
            " velocity=", hero.velocity, " floor=", hero.is_on_floor(), " pixel=", game.pixel)
    quit(1)


func key(code: Key, pressed: bool) -> void:
    var event := InputEventKey.new()
    event.keycode = code
    event.physical_keycode = code
    event.pressed = pressed
    Input.parse_input_event(event)
    Input.flush_buffered_events()


func tap(code: Key) -> void:
    key(code, true)
    await physics_frame
    key(code, false)
    await physics_frame


func enter(zone: int) -> void:
    await game.travel(zone)
    game._field()
    for i in 4:
        await physics_frame
    var floor_y: float = game.street.get_node("Street/Ground").position.y
    check(game.zone == zone and hero.is_on_floor() and absf(hero.position.y - floor_y) < 1, "spawn")


func platform_x(id: String) -> float:
    return game.street.get_node("Paths/" + id).position.x


func walk(x: float) -> void:
    var sign_x := signf(x - hero.position.x)
    var direction := KEY_D if sign_x > 0 else KEY_A
    key(direction, true)
    var steps := ceili(absf(x - hero.position.x) / hero.walk_speed * Engine.physics_ticks_per_second)
    for i in steps + 95:
        if (x - hero.position.x) * sign_x <= 0:
            break
        await physics_frame
    key(direction, false)
    await physics_frame
    check(absf(hero.position.x - x) < 12, "walk to x=%d" % x)


func landing(platform: String) -> void:
    for i in 75:
        if hero.is_on_floor():
            break
        await physics_frame
    var surface := game.street.get_node("Paths/" + platform) as StaticBody2D
    var hit := hero.get_last_slide_collision()
    check(hero.is_on_floor() and hit != null and hit.get_collider() == surface,
            "land on " + platform)


func reach(point: String) -> void:
    var spot := game.points.get_node(point) as Node2D
    await walk(spot.position.x)
    check(hero.is_on_floor() and game._nearest() == spot, "interact with " + point)


func leap(platform: String, dash := false) -> void:
    # The press has periodic headwinds. Wait at the edge for one clear second.
    if game.zone == 4:
        for i in 300:
            var phase := fmod(game.clock, 4.8)
            if phase > 1.90 and phase < 3.65 and hero.wind == 0:
                break
            await physics_frame
        check(hero.wind == 0, "wait for wind to subside")
    key(KEY_D, true)
    key(KEY_SPACE, true)
    if dash:
        key(KEY_SHIFT, true)
    await physics_frame
    key(KEY_SPACE, false)
    await physics_frame
    check(not hero.is_on_floor() and hero.velocity.y < 0, "jump to " + platform)
    if dash:
        check(hero.velocity.x > hero.run_speed, "steam dash")
    await landing(platform)
    key(KEY_D, false)
    if dash:
        key(KEY_SHIFT, false)
    await physics_frame


func post() -> void:
    await enter(0)
    key(KEY_A, true)
    for i in 650:
        if hero.is_on_wall():
            break
        await physics_frame
    check(hero.is_on_wall() and hero.is_on_floor(), "west pillar")
    await tap(KEY_SPACE)
    for i in 30:
        if hero.position.y < 585:
            break
        await physics_frame
    check(hero.is_on_wall_only() and hero.position.y < 585, "climb the wall")
    await tap(KEY_SPACE)
    key(KEY_A, false)
    key(KEY_D, true)
    check(hero.velocity.x > hero.walk_speed and hero.velocity.y < -900, "wall kick")
    await landing("Awning")
    key(KEY_D, false)
    await reach("safe")
    print("PASS post office wall jump to safe")


func loft(zone: int, first: String, top: String) -> void:
    await enter(zone)
    await walk(platform_x(first) - 210)
    await leap(first)
    await walk(platform_x(first) + 65)
    await leap(top)
    await reach("heat")
    var marker := game.growth.routes.get_node("Amplifier") as Marker2D
    await walk(marker.position.x)
    check(hero.is_on_floor() and hero.position.distance_to(marker.position) < 12 and game._nearest() == null,
            "separate the rift from the heat clue")
    print("PASS ", game.street.name, " loft and optional rift")


func garden() -> void:
    await enter(3)
    await walk(platform_x("Step") - 220)
    await leap("Step")
    await walk(platform_x("Step") + 100)
    await leap("Terrace0")
    for i in 3:
        await reach("prism%d" % i)
    print("PASS greenhouse step and three terraces")


func press() -> void:
    await enter(4)
    await walk(platform_x("RoofStart") - 220)
    await leap("RoofStart")
    await walk(platform_x("RoofStart") + 140)
    await leap("Pipe", true)
    await reach("b")
    for i in 3:
        await walk(hero.position.x + 145)
        await leap("Roof%d" % i)
        await reach("type%d" % i)
    print("PASS printing press dash, pipe and three rooftop terminals")


func toggle(index: int) -> void:
    var id := "switch%d" % index
    await reach(id)
    await tap(KEY_E)
    var expected := index % 2 == 0
    check(game.has(id) and game.pixel == expected, "pixel switch " + id)
    var layer := game.get_node("PixelLayer/Resolution") as ColorRect
    var block: float = layer.material.get_shader_parameter("block_size")
    var street:ColorRect=game.get_node("Detective/MemoryGrid")
    check(block==game.state.pixels(),"keep restored actor resolution "+id)
    check(street.material.get_shader_parameter("block_size")== (13 if expected else 1),"street pixel rendering "+id)
    check(street.visible and street.z_index<hero.z_index,"wave under detective "+id)
    for path in game.street.get_node("Paths").get_children():
        if path.has_meta("mode"):
            check(path.get_node("Surface").disabled != expected, "collision " + str(path.name))


func canal() -> void:
    await enter(5)
    for tag in ["5:npc", "5:a", "5:b", "5:asked"]:
        game.record.mark(tag)
    await toggle(0)
    await leap("Lost1")
    await walk(platform_x("Lost1") + 50)
    await leap("Lost2")
    for i in range(1, 4):
        await toggle(i)
    await reach("Archive")
    await tap(KEY_E)
    check(game.has("won"), "archive")
    print("PASS canal bridges, four switches, gates and archive")

    # Leave and return by the lower walkway. Reusing a terminal is navigation,
    # so it must neither reopen the case nor award another completion.
    await enter(1)
    await enter(5)
    await reach("switch0")
    var wallet := Vector2i(game.state.stamps, game.state.xp)
    for active in [true, false]:
        await tap(KEY_E)
        check(game.pixel == active and game.has("won"), "canal terminal on return")
        var floor_active: bool = active or not game.state.has("ACH_DEEP")
        check(game.street.get_node("Paths/Lost2/Surface").disabled != floor_active, "return bridge collision")
        check(game.street.get_node("Paths/Gate1/Surface").disabled != active, "return gate collision")
        check(wallet == Vector2i(game.state.stamps, game.state.xp), "repeat reward from a bridge")
    print("PASS canal return, bridge on and off with the same terminal")


func run() -> void:
    game = Campaign.instantiate()
    game.save_path = file
    root.add_child(game)
    hero = game.hero
    var body := hero.get_node("Body") as CollisionShape2D
    check(body.shape.height == 142 and body.position.y == -71, "SD capsule")
    game.record.level = 5
    game.state.research.inherit_until(6)
    for district in range(1,5):
        for event in game.record.REWARDS:
            game.record.flags["%d:%s" % [district,event]] = true
    game.state.migrate_city(6, {}, 0, 50, 600)
    game.apply_growth()
    await post()
    await loft(1,"TowerStep","TowerLoft")
    await loft(2,"Step","Loft")
    await garden()
    await press()
    await canal()
    game.music.stop_all()
    game.queue_free()
    # Fixed-FPS playback can finish before the audio thread frees its buffers.
    var until := Time.get_ticks_msec() + 250
    while Time.get_ticks_msec() < until:
        OS.delay_msec(2)
        await process_frame
    quit()


func _finalize() -> void:
    preload("res://case/save_slot.gd").clear(file)
