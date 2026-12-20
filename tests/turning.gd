extends SceneTree
## godot --headless --fixed-fps 60 --script res://tests/turning.gd
## 방향키는 물리 틱 직전에 바꾸고 실제 이동, 표시 중인 그림, 회전 시간을 함께 측정한다.

const HERO := preload("res://actors/detective.tscn")
const PROFILE := preload("res://growth/state.gd")
const ORDER := [0, 1, 2, 3, 4, 5]
const MIN_TIME := 0.09
const MAX_TIME := 0.12

var hero
var turn: AnimatedSprite2D
var rest_scale: Vector2
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, message: String) -> void:
    if not ok:
        if failures < 12:
            push_error(message)
        failures += 1


func frames(count: int) -> void:
    for i in count:
        await physics_frame


func release_input() -> void:
    for key in [&"left", &"right", &"sprint", &"jump"]:
        Input.action_release(key)


func steer(direction: int) -> void:
    Input.action_release(&"left" if direction > 0 else &"right")
    Input.action_press(&"right" if direction > 0 else &"left")


func check_art(label: String) -> void:
    var shown := 0
    for pose in hero.art.get_children():
        if pose is AnimatedSprite2D and pose.visible:
            shown += 1
    check(shown == 1 and hero.clip.is_visible_in_tree(), label + " overlapping or missing clip")
    check(turn.scale.is_equal_approx(rest_scale), label + " changing turn size")
    var art: Transform2D = hero.art.transform
    check(art.x.is_equal_approx(Vector2(hero.facing, 0)) and art.y.is_equal_approx(Vector2.DOWN),
            label + " wrong direction or stretched parent")


func check_frames() -> void:
    var bank := turn.sprite_frames
    var reader := preload("res://tests/atlas_pixels.gd").new()
    check(rest_scale.x > 0.0 and is_equal_approx(rest_scale.x, rest_scale.y), "Turn aspect ratio")
    for action in [&"turn", &"walk_turn", &"pivot"]:
        if not bank.has_animation(action):
            check(false, "Missing Turn animation " + action)
            continue
        var drawings := {}
        for i in bank.get_frame_count(action):
            var texture := bank.get_frame_texture(action, i)
            check(texture != null, "%s empty frame %d" % [action, i])
            if texture:
                drawings[hash(reader.cell(texture).get_data())] = true
        check(bank.get_frame_count(action) == ORDER.size() and drawings.size() == ORDER.size(),
                "%s needs six different drawings" % action)


func prepare(source: int, gait: StringName) -> void:
    release_input()
    hero.can_move = true
    hero.position = Vector2(0, -0.5)
    hero.velocity = Vector2.ZERO
    hero.arrive()
    steer(source)
    if gait == &"run":
        Input.action_press(&"sprint")
    await frames(16)
    if gait == &"idle":
        release_input()
        await frames(10)
    check(hero.is_on_floor() and hero.facing == source and hero.clip.animation == gait,
            "Setup %s facing %d" % [gait, source])


func full_turn(source: int, gait: StringName, tap := false) -> void:
    await prepare(source, gait)
    var action: StringName = {&"idle": &"turn", &"walk": &"walk_turn", &"run": &"pivot"}[gait]
    var label := "%s from %d %s%s" % [action, source, gait, " tap" if tap else ""]
    var start: Vector2 = hero.position
    var velocity: float = -source * (hero.run_speed if gait == &"run" else hero.walk_speed)
    var hz := Engine.physics_ticks_per_second
    var order := []
    var ticks := 0
    steer(-source)
    for i in ceili(MAX_TIME * hz) + 2:
        await physics_frame
        check_art(label)
        check(hero.facing == -source, label + " delayed heading")
        var distance := velocity * (1 if tap else i + 1) / hz
        check(hero.position.distance_to(start + Vector2(distance, 0)) < 0.05, label + " altered displacement")
        if tap and i == 0:
            release_input()
        if hero.clip != turn:
            break
        check(turn.animation == action and turn.flip_h and not turn.flip_v, label + " source orientation")
        if order.is_empty() or order.back() != turn.frame:
            order.append(turn.frame)
        ticks += 1
    check(order == ORDER, "%s pose order %s" % [label, order])
    check(ticks >= roundi(MIN_TIME * hz) and ticks <= ceili(MAX_TIME * hz),
            "%s duration %d ticks at %d Hz" % [label, ticks, hz])
    var after := &"idle" if tap else (&"run" if gait == &"run" else &"walk")
    check(not turn.visible and hero.clip.animation == after, label + " wrong exit")


func interrupt(reason: String) -> void:
    if reason == "dash":
        var boosted := PROFILE.new()
        boosted.unlock_old(["MOV_BASE", "MOV_DASH"])
        hero.configure(boosted)
    await prepare(1, &"walk")
    steer(-1)
    await frames(4 if reason == "late reversal" else 1)
    check(hero.clip == turn, reason + " started outside pivot")
    var before: float = hero.position.x
    match reason:
        "quick reversal", "late reversal": steer(1)
        "jump": Input.action_press(&"jump")
        "dash": Input.action_press(&"sprint")
        "locked": hero.can_move = false
        "inspect": hero.examining = true
        "crouch": Input.action_press(&"crouch")
        "arrival":
            release_input()
            hero.position = Vector2(444, -0.5)
            hero.arrive()
        "stripped": hero.configure(PROFILE.new())
    if reason in ["jump", "dash"]:
        # action_press registers the just-pressed edge at the next physics_frame.
        # That signal precedes the detective's _physics_process for the same tick.
        var key := &"jump" if reason == "jump" else &"sprint"
        if not Input.is_action_just_pressed(key):
            await physics_frame
        check(Input.is_action_just_pressed(key) and hero.clip == turn, reason + " missing input edge in turn")
    var ended := false
    for i in 12:
        await physics_frame
        check_art(reason)
        if i == 0:
            match reason:
                "quick reversal", "late reversal":
                    check(hero.facing == 1 and hero.position.x > before, reason + " input lag")
                "jump": check(hero.velocity.y < 0 and hero.clip.animation == &"launch", "Jump priority")
                "dash": check(hero._dash_time > 0 and hero.clip.animation == &"run", "Dash priority")
                "inspect": check(hero.clip.animation == &"look", "Inspect priority")
                "crouch": check(hero.clip.animation == &"crouch", "Crouch priority")
                "locked": check(is_equal_approx(hero.position.x, before), "Movement lock")
                "arrival": check(is_equal_approx(hero.position.x, 444), "Arrival offset")
                "stripped": check(hero.clip.animation == &"idle" and hero.clip.frame == 0, "Stolen pose")
        if reason != "late reversal" or ended:
            check(not turn.visible and hero.clip != turn, reason + " stale turn")
        ended = ended or hero.clip != turn
    hero.examining = false
    Input.action_release(&"crouch")
    check(ended and not turn.is_playing(), reason + " unfinished turn")


func run() -> void:
    var floor_node := StaticBody2D.new()
    var collider := CollisionShape2D.new()
    collider.shape = WorldBoundaryShape2D.new()
    floor_node.add_child(collider)
    root.add_child(floor_node)
    hero = HERO.instantiate()
    root.add_child(hero)
    turn = hero.get_node_or_null("Art/Turn")
    if turn == null:
        push_error("Missing Art/Turn")
        quit(1)
        return
    rest_scale = turn.scale
    check_frames()
    for source in [1, -1]:
        for gait in [&"idle", &"walk", &"run"]:
            await full_turn(source, gait)
        await full_turn(source, &"idle", true)
    for event in ["quick reversal", "late reversal", "locked", "arrival", "inspect", "crouch", "jump", "dash", "stripped"]:
        await interrupt(event)
    release_input()
    if not failures:
        print("PASS two directions, standing, walking and running turns, tap, first-tick movement, nine interrupts")
    quit(1 if failures else 0)
