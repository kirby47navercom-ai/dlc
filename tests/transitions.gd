extends SceneTree
## godot --headless --fixed-fps 60 --script res://tests/transitions.gd
## 애니메이션 전환 중에도 물리 이동, 입력 우선순위와 접지 시점을 그대로 유지한다.

const HERO := preload("res://actors/detective.tscn")
const PROFILE := preload("res://growth/state.gd")
const WALK := 320.0
const RUN := 565.0
const COUNTS := {&"shift": 7, &"ease": 7, &"brake": 8, &"land": 10, &"roll": 4}

var hero
var failures := 0
var footsteps := 0
var hz := Engine.physics_ticks_per_second


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, message: String) -> void:
    if not ok:
        if failures < 12:
            push_error(message)
        failures += 1


func release_input() -> void:
    for key in [&"left", &"right", &"sprint", &"jump", &"crouch"]:
        Input.action_release(key)


func tick(speed: float) -> void:
    var before: float = hero.position.x
    await physics_frame
    var label := "%s[%d]" % [hero.clip.animation, hero.clip.frame]
    check(is_equal_approx(hero.velocity.x, speed), "%s expected %.2f px/s, got %.2f" % [label, speed, hero.velocity.x])
    check(absf(hero.position.x - before - speed / hz) < 0.05, label + " changed displacement")
    var shown := 0
    for pose in hero.art.get_children():
        if pose is AnimatedSprite2D and pose.visible:
            shown += 1
    check(shown == 1 and hero.clip.is_visible_in_tree(), label + " missing or overlapping pose")


func edge(key: StringName, speed: float) -> void:
    Input.action_press(key)
    # physics_frame 신호 안에서 넣은 입력은 다음 물리 틱에서 just_pressed가 될 수 있다.
    if not Input.is_action_just_pressed(key):
        await tick(speed)
    check(Input.is_action_just_pressed(key), "Missing input edge " + key)


func prepare(speed := 0.0) -> void:
    release_input()
    hero.can_move = true
    hero.facing = 1.0
    hero.position = Vector2(0, -0.5)
    hero.velocity = Vector2.ZERO
    hero.arrive()
    for i in 6:
        await physics_frame
    if speed:
        Input.action_press(&"right")
        if speed == RUN:
            Input.action_press(&"sprint")
        for i in 16:
            await tick(speed)
    var gait := &"idle" if not speed else (&"walk" if speed == WALK else &"run")
    check(hero.is_on_floor() and hero.clip.animation == gait, "Setup " + gait)


func record(order: Array, item: Variant) -> void:
    if order.is_empty() or order.back() != item:
        order.append(item)


# 첫 프레임부터 다음 동작으로 넘어갈 때까지 실제로 표시된 원화만 센다.
func ground_clip(action: StringName, speed: float, duration: float, next: StringName) -> void:
    var seen := []
    var ticks := 0
    for i in ceili(0.3 * hz):
        if hero.clip.animation != action:
            break
        check(hero.is_on_floor(), action + " lifted feet")
        record(seen, hero.clip.frame)
        ticks += 1
        await tick(speed)
    var label := "%s → %s %s (%d ticks)" % [action, next, seen, ticks]
    var first := 2 if action == &"brake" and duration == 0.1 else 0
    check(seen == range(first, COUNTS[action]), label + " order")
    check(absf(ticks - duration * hz) <= 1.01, label + " duration")
    check(hero.clip.animation == next, "%s unexpected exit %s" % [label, hero.clip.animation])


func gaits() -> void:
    await prepare(WALK)
    Input.action_press(&"sprint")
    await tick(RUN)
    await ground_clip(&"shift", RUN, 0.12, &"run")
    Input.action_release(&"sprint")
    await tick(WALK)
    await ground_clip(&"ease", WALK, 0.12, &"walk")
    Input.action_release(&"right")
    await tick(0)
    await ground_clip(&"brake", 0, 0.1, &"idle")
    await prepare(RUN)
    release_input()
    await tick(0)
    await ground_clip(&"brake", 0, 0.16, &"idle")


func launch(speed: float) -> void:
    await edge(&"jump", speed)
    await tick(speed)
    Input.action_release(&"jump")
    check(not hero.is_on_floor() and is_equal_approx(hero.velocity.y, -1025.0), "Delayed or shortened jump")
    check(hero.clip.animation == &"launch" and hero.clip.frame == 0, "Missing launch pose")


func jump_to_contact(speed: float) -> void:
    await prepare(speed)
    var ground: float = hero.position.y
    footsteps = 0
    await launch(speed)
    var poses := []
    var air_frames := {&"launch": [], &"up": [], &"apex": [], &"down": []}
    var height := 0.0
    for i in ceili(1.5 * hz):
        record(poses, hero.clip.animation)
        if hero.is_on_floor():
            break
        check(footsteps == 0, "Airborne footstep")
        record(air_frames[hero.clip.animation], hero.clip.frame)
        height = maxf(height, ground - hero.position.y)
        check(is_equal_approx(hero.velocity.y, -1025.0 + 2250.0 * i / hz), "Jump trajectory changed")
        await tick(speed)
    var contact := &"roll" if speed else &"land"
    check(footsteps == 1, "Expected exactly one contact step")
    check(poses == [&"launch", &"up", &"apex", &"down", contact], "Jump order %s" % [poses])
    for action in air_frames:
        var bank: SpriteFrames = hero.get_node("Art/Air" if action in [&"launch", &"apex"] else "Art/Pose").sprite_frames
        var count := bank.get_frame_count(action)
        check(count >= 3 and air_frames[action] == range(count), "%s order %s" % [action, air_frames[action]])
    check(height > 230.0 and hero.is_on_floor() and absf(hero.position.y - ground) < 1.0, "Jump missed floor")


func moving_landing(speed: float, gait: StringName, step: float) -> void:
    await jump_to_contact(speed)
    var contact_x: float = hero.position.x
    await ground_clip(&"roll", speed, 0.067, gait)
    for i in ceili(step * hz / speed) + 2:
        if footsteps >= 2:
            break
        await tick(speed)
    var distance: float = hero.position.x - contact_x
    check(footsteps == 2 and absf(distance - step) <= speed / hz + 0.1,
            "Second step after %s at %.2f px" % [gait, distance])


func landings() -> void:
    await jump_to_contact(0)
    await ground_clip(&"land", 0, 0.18, &"idle")
    check(footsteps == 1, "Repeated step on stationary landing")
    await moving_landing(WALK, &"walk", 64)
    await moving_landing(RUN, &"run", 96)
    await jump_to_contact(0)
    await launch(0)
    for i in 10:
        await tick(0)
        check(hero.clip.animation in [&"launch", &"up"], "Landing resumed after re-jump")
    await jump_to_contact(0)
    await tick(0)
    Input.action_press(&"right")
    for i in 4:
        await tick(WALK)
    check(hero.clip.animation == &"walk", "Landing blocked walk")


func interrupts() -> void:
    await prepare(WALK)
    for i in 5:
        Input.action_press(&"sprint")
        await tick(RUN)
        Input.action_release(&"sprint")
        await tick(WALK)
    for i in 12:
        await tick(WALK)
    check(hero.clip.animation == &"walk", "Rapid sprint toggles stuck")
    for reason in ["reverse", "lock", "crouch", "jump", "strip"]:
        await prepare(WALK)
        Input.action_press(&"sprint")
        await tick(RUN)
        check(hero.clip.animation == &"shift", reason + " started outside shift")
        match reason:
            "reverse":
                Input.action_release(&"right")
                Input.action_press(&"left")
                await tick(-RUN)
                check(hero.facing == -1 and hero.art.transform.x.x < 0, "Delayed reversal")
                check(hero.clip.animation in [&"pivot", &"walk_turn", &"turn"], "Turn priority")
                for i in 12:
                    await tick(-RUN)
                check(hero.clip.animation == &"run", "Shift survived turn")
            "lock":
                hero.can_move = false
                for i in 12:
                    await tick(0)
                    check(hero.clip.animation == &"idle", "Movement lock left transition active")
            "crouch":
                Input.action_press(&"crouch")
                await tick(0)
                check(hero.crouched and hero.clip.animation == &"crouch", "Crouch priority")
            "jump":
                await launch(RUN)
            "strip":
                hero.configure(PROFILE.new())
                Input.action_press(&"jump")
                for i in 18:
                    await tick(227)
                    check(hero.clip.animation == &"idle" and hero.clip.frame == 0 and not hero.clip.is_playing()
                            and hero.is_on_floor() and hero.clip.rotation == 0.0, "Stolen motion still active")


func poses() -> void:
    var profile := PROFILE.new()
    profile.unlock_old(["MOV_BASE"])
    hero.configure(profile)
    for action in [&"crouch", &"look"]:
        await prepare()
        if action == &"crouch":
            Input.action_press(action)
        else:
            hero.examining = true
        var count: int = hero.get_node("Art/Pose").sprite_frames.get_frame_count(action)
        var forward := []
        for i in hz:
            await tick(0)
            check(hero.clip.animation == action, "Failed to hold " + action)
            record(forward, hero.clip.frame)
        check(count >= 6 and forward == range(count), "Missing " + action + " entry frames " + str(forward))
        release_input()
        hero.examining = false
        var back := []
        for i in hz:
            if hero.clip.animation != action:
                break
            record(back, hero.clip.frame)
            await tick(0)
        check(back == range(count-1,-1,-1) and hero.clip.animation == &"idle", "Missing exit frames " + str(back))
        Input.action_press(&"crouch")
        for i in 12:
            await tick(0)
        Input.action_release(&"crouch")
        Input.action_press(&"right")
        await tick(WALK)
        check(hero.clip.animation == &"walk", "Pose blocked movement")


func dash_from_brake() -> void:
    var boosted := PROFILE.new()
    boosted.unlock_old(["MOV_BASE", "MOV_DASH"])
    hero.configure(boosted)
    await prepare(WALK)
    Input.action_release(&"right")
    await tick(0)
    await edge(&"sprint", 0)
    check(hero.clip.animation == &"brake", "Dash started outside brake")
    for i in 6:
        await tick(1130)
        check(hero._dash_time > 0.0 and hero.clip.animation == &"run", "Dash priority")


func run() -> void:
    var floor_node := StaticBody2D.new()
    var collider := CollisionShape2D.new()
    collider.shape = WorldBoundaryShape2D.new()
    floor_node.add_child(collider)
    root.add_child(floor_node)
    hero = HERO.instantiate()
    root.add_child(hero)
    hero.stepped.connect(func(): footsteps += 1)
    await gaits()
    await landings()
    await interrupts()
    await poses()
    await dash_from_brake()
    release_input()
    if not failures:
        print("PASS gait shifts, braking, jump arcs, landings, re-jump, immediate speeds and interruptions")
    quit(1 if failures else 0)
