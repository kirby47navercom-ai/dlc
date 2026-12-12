extends SceneTree
## godot --headless --fixed-fps 60 --script res://tests/companion_motion.gd
const Stage := preload("res://case/investigation.gd").Stage
var file := "user://companion_motion_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var failed := false


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        failed = true
        push_error(label)


func flight(game, fps: int) -> void:
    var world = game.world
    var hero = game.hero
    var owl = world.owl
    var dt := 1.0 / fps
    hero.facing = 1.0
    world.reset_position(1000)
    var start: Vector2 = owl.position
    var size: Vector2 = owl.scale
    var high := 0.0
    var low := 0.0
    var nod := 0.0
    for i in roundi(owl.hover_period * fps):
        world._process(dt)
        high = maxf(high, owl.position.y - start.y)
        low = minf(low, owl.position.y - start.y)
        nod = maxf(nod, owl.rotation_degrees)
    check(absf(high - 5) < 0.1 and absf(low + 5) < 0.1 and owl.position.distance_to(start) < 0.02, "hover cycle")
    check(nod > 1.0 and absf(owl.rotation) < 0.001, "one nod per line")
    for i in fps:
        hero.position.x += hero.walk_speed * dt
        world._process(dt)
    var delay: float = (hero.position.x - world.owl_distance.x - owl.position.x) / hero.walk_speed
    check(absf(delay - owl.follow_delay) < 0.02, "follow lag at %d Hz: %s" % [fps, delay])
    check(owl.rotation_degrees > 7.5 and owl.rotation_degrees <= 8.01, "bank limit")
    hero.facing = -1.0
    var flips := 0
    for i in fps * 2:
        var old: bool = owl.flip_h
        world._process(dt)
        if old != owl.flip_h:
            flips += 1
            check(owl.position.x > hero.position.x, "turned before crossing")
    check(flips == 1 and owl.scale == size and absf(owl.rotation) < 0.001, "turn and settle")
    world.reset_position(2900)
    check(owl.rotation == 0.0 and owl.position.x == 2900 - world.owl_distance.x, "position reset")


func residents(city) -> void:
    city.record.level = 6
    for district in range(1, 6):
        for key in city.record.REWARDS:
            city.record.mark("%d:%s" % [district, key])
    for zone in range(1, 7):
        city.travel(zone)
        city._mode(city.Mode.BUSY)
        var npc: Node2D = city.points.get_node("NPC")
        var idle: Sprite2D = npc.get_node("Icon")
        var reply: Sprite2D = npc.get_node("Gesture")
        var original := idle.scale
        var active := reply.scale
        city.hero.position.x = npc.position.x - 108
        city.clock = city.breath_time * 0.5
        city._residents_tick(0.1, true)
        check(idle.scale.y > original.y and idle.scale.y <= original.y * 1.015, "breath " + str(zone))
        city.hero.position.x = npc.position.x + 12
        city._residents_tick(0.1, true)
        check(not idle.flip_h, "center dead zone")
        city.hero.position.x += 100
        city._residents_tick(city.look_time * 0.25, true)
        check(not idle.flip_h and idle.scale.x < original.x, "anticipate turn")
        city._residents_tick(city.look_time, true)
        check(idle.flip_h and is_equal_approx(idle.scale.x, original.x), "complete turn")
        city._say(city.chapter.talk)
        var low := 2.0
        var high := 0.0
        for i in 30:
            city._residents_tick(1.0 / 120, true)
            var size := reply.scale.y / active.y
            low = minf(low, size)
            high = maxf(high, size)
            check(reply.position == Vector2.ZERO and idle.position == Vector2.ZERO, "feet moved")
        var travel := (high - low) * active.y * absf(reply.offset.y) * 2.0
        check(reply.visible and not idle.visible and reply.flip_h, "speaking pose")
        check(travel > 2.5 and travel < 3.2 and high <= 1.0151, "accent " + str(travel))
        city._residents_tick(0.1, false)
        check(idle.visible and not reply.visible and idle.scale == original and reply.scale == active, "frozen pose")
    for key in city.record.REWARDS:
        city.record.mark("6:" + key)
    city.growth.get_node("Pulse").show()
    city.travel(1)
    var box: Sprite2D = city.growth.get_node("Postbox")
    check(box.visible and is_zero_approx(box.modulate.a) and not city.growth.get_node("Pulse").visible, "clear last guest")
    var rifts: Node2D = city.growth.get_node("Rifts")
    check(rifts.visible and is_zero_approx(rifts.modulate.a), "clear view of the station gathering")
    for i in 90:
        city._process(1.0 / 60)
    check(city.owl.position.distance_to(city.hero.position + Vector2(-82, -85)) < 0.1, "sleep position")
    check(absf(city.owl.rotation - 0.38) < 0.0001, "sleep tilt")
    check(city.street.get_node("Square/Guest4").visible and city._residents.size() == 5, "station gathering")
    city._leave_square()
    check(city.zone == 0 and rifts.visible and rifts.modulate.a == 1.0, "rifts on departure")
    city.travel(1)
    check(rifts.visible and rifts.modulate.a == 1.0, "rifts on return")
    check(box.visible and box.modulate.a == 1.0, "postbox on return")
    city.state.unlock_old(["SYS_OWL"])
    check(city.record.repair(), "repair")
    for zone in [0, 1]:
        city.travel(zone)
        city._field()
        city._process(0.1)
        check(rifts.visible and rifts.modulate.a == 1.0, "rifts after credits")
        check(city.owl.get_node("Gold").visible and city.owl.modulate == Color.WHITE, "awake")
        check(city.points.get_node("NPC/Icon").visible, "residents restored")
    check(city.record.save_game(), "valid isolated motion fixture")


func run() -> void:
    var game = preload("res://scenes/main.tscn").instantiate()
    game.get_node("Investigation").save_path = file
    root.add_child(game)
    for fps in [30, 60, 120]:
        flight(game, fps)
    game.book.stage = Stage.CENSORED
    game.growth.bind(game.book.growth, -1)
    game.world.apply_stage()
    game.world._process(1.0)
    check(not game.world.owl.visible and game.world.owl.rotation == 0, "v0.1 theft")
    game.book.growth.migrate_city(6, {}, 0, 80, 700)
    game._continue_city()
    residents(game.city)
    game.city.music.stop_all()
    game.queue_free()
    var deadline := Time.get_ticks_msec() + 250
    while Time.get_ticks_msec() < deadline:
        OS.delay_msec(2)
        await process_frame
    if not failed:
        print("PASS owl at 30/60/120 Hz, loss, seven resident turns and poses, square and sleep")
    quit(1 if failed else 0)


func _finalize() -> void:
    for path in [file, file + ".city"]:
        preload("res://case/save_slot.gd").clear(path)
