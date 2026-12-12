extends SceneTree
## 실제 충돌 이동량, 발소리 시점, 점프 정점의 눈높이를 물리 틱마다 대조한다.

const HERO := preload("res://actors/detective.tscn")
const PROFILE := preload("res://growth/state.gd")
var hero
var contacts: Array[float] = []
var errors := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        if errors < 10:
            push_error(label)
        errors += 1


func frames(count: int) -> void:
    for i in count:
        await physics_frame


func floor_at(normal: Vector2, distance: float) -> void:
    var body := StaticBody2D.new()
    var shape := CollisionShape2D.new()
    var plane := WorldBoundaryShape2D.new()
    plane.normal = normal
    plane.distance = distance
    shape.shape = plane
    body.add_child(shape)
    root.add_child(body)


func contact() -> void:
    var running: bool = hero.clip.animation == &"run"
    check(hero.is_on_floor(), "Midair footstep")
    if hero.clip.animation in [&"roll", &"land"]:
        check(hero.clip.frame == 0, "Late landing sound")
    else:
        check(hero.clip.frame in ([2, 11] if running else [0, 12]), "Footstep outside contact frame")
    contacts.append(hero.position.x)


func cadence(side: StringName, running: bool) -> void:
    hero.position = Vector2(0, -0.5)
    hero.arrive()
    await frames(5)
    contacts.clear()
    Input.action_press(side)
    if running:
        Input.action_press(&"sprint")
    var poses := {}
    for i in 70:
        await physics_frame
        if hero.clip.animation == (&"run" if running else &"walk"):
            var texture: AtlasTexture = hero.clip.sprite_frames.get_frame_texture(hero.clip.animation, hero.clip.frame)
            poses[texture] = true
        check(not hero.clip.is_playing(), "Time-based walk cycle")
        check(is_equal_approx(hero.clip.scale.x, hero.clip.scale.y), "Stretched sprite")
    var step: float = hero.art.run_step if running else hero.art.walk_step
    var tick: float = absf(hero.velocity.x) / Engine.physics_ticks_per_second
    check(poses.size() == (18 if running else 24), "Missing gait pose " + str(poses.size()))
    check(contacts.size() >= 5, "Missing contacts")
    for i in range(1, contacts.size()):
        var advance := absf(contacts[i] - contacts[0])
        check(absf(advance - step * i) <= tick + 0.1, "Stride drift %.2f" % advance)
    Input.action_release(side)
    Input.action_release(&"sprint")
    await frames(12)
    check(hero.clip.animation == &"idle" and absf(hero.clip.position.x) < 0.01, "Settled at rest")


func run() -> void:
    floor_at(Vector2.UP, 0.0)
    floor_at(Vector2.LEFT, -980.0)
    hero = HERO.instantiate()
    root.add_child(hero)
    hero.stepped.connect(contact)
    for side in [&"left", &"right"]:
        await cadence(side, false)
        await cadence(side, true)
    var tuned := PROFILE.new()
    tuned.unlock_old(["MOV_BASE", "MOV_AGILE", "ACH_CASE1"])
    tuned.tuning_levels["OC_SPEED"] = tuned.tune_cap("OC_SPEED")
    tuned.xp = tuned.levels[-1]
    hero.configure(tuned)
    await cadence(&"left", false)
    await cadence(&"left", true)
    var ordinary := PROFILE.new()
    ordinary.unlock_old(["MOV_BASE"])
    hero.configure(ordinary)
    hero.position = Vector2(930, -1)
    Input.action_press(&"right")
    await frames(12)
    contacts.clear()
    await frames(30)
    check(contacts.is_empty() and hero.clip.animation == &"idle", "Walking into a wall")
    Input.action_release(&"right")
    hero.position = Vector2.ZERO
    Input.action_press(&"jump")
    await frames(2)
    Input.action_release(&"jump")
    # 시트에 찍힌 눈동자의 좌표로 캔버스 여백과 원화별 실제 배율까지 검사한다.
    var eyes := {
        &"launch": [Vector2(357, 247), Vector2(358, 267), Vector2(373, 275)],
        &"up": [Vector2(372, 268), Vector2(353, 241), Vector2(347, 217), Vector2(345, 184), Vector2(345, 170), Vector2(346, 169), Vector2(346, 169), Vector2(346, 170), Vector2(347, 170), Vector2(347, 170), Vector2(347, 170), Vector2(348, 172)],
        &"apex": [Vector2(348, 173), Vector2(348, 173), Vector2(347, 175), Vector2(347, 176), Vector2(349, 180), Vector2(351, 183), Vector2(354, 197), Vector2(354, 204), Vector2(355, 211), Vector2(355, 218)],
        &"down": [Vector2(355, 223), Vector2(355, 230), Vector2(354, 238), Vector2(354, 243), Vector2(354, 246), Vector2(353, 253), Vector2(353, 260), Vector2(353, 261), Vector2(353, 261)],
    }
    var previous := 0.0
    for i in 50:
        await physics_frame
        var clip: AnimatedSprite2D = hero.clip
        var tex := clip.sprite_frames.get_frame_texture(clip.animation, clip.frame) as AtlasTexture
        var local_eye: Vector2 = eyes[clip.animation][clip.frame] + tex.margin.position + clip.offset
        var eye := (clip.transform * local_eye).y
        if i > 0:
            check(absf(eye - previous) <= 12.0, "Head snap %.2f" % absf(eye - previous))
        previous = eye
    check(hero.clip.animation == &"down" and contacts.is_empty(), "Apex or air step")
    await frames(25)
    check(contacts.size() == 1, "Single landing step")
    contacts.clear()
    var profile := PROFILE.new()
    hero.configure(profile)
    Input.action_press(&"left")
    await frames(32)
    check(contacts.is_empty() and hero.clip.frame == 0 and hero.clip.rotation == 0.0, "Stolen motion")
    profile.unlock_old(["MOV_BASE", "MOV_DASH"])
    hero.configure(profile)
    hero.dashed.connect(func(): contacts.clear())
    Input.action_press(&"sprint")
    await frames(7)
    check(hero._dash_time > 0.0, "Dash started")
    check(contacts.is_empty() and hero.clip.frame in [0, 9], "Dash should glide")
    Input.action_release(&"left")
    Input.action_release(&"sprint")
    await frames(25)
    check(hero.clip.position.is_zero_approx(), "Dash recovery")
    if not errors:
        print("PASS base and fully tuned strides, boots, cadence, wall, apex, frozen pose, dash")
    quit(1 if errors else 0)
