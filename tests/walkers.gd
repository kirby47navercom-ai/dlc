extends SceneTree
## Run with --headless --script res://tests/walkers.gd. With a renderer, append
## -- --sheet=<absolute PNG path> to see all walk frames beside the idle detective.
const VISUALS := preload("res://growth/world/Visuals.tscn")
const HERO := preload("res://actors/detective.tscn")
const FLOOR := 772.0
const MIN_ALPHA := 87 # Ignore nearly transparent edge pixels below 34% opacity.

var errors := 0


class Street:
    enum Mode { FIELD, TALK }
    var mode := Mode.TALK
    var shaded := false

    func has(feature: String) -> bool:
        return feature == "GFX_03" and shaded


func _initialize() -> void:
    run.call_deferred()


func check(state: bool, reason: String) -> void:
    if not state:
        errors += 1
        printerr("FAIL ", reason)


func measure(clip: AnimatedSprite2D, index: int) -> Vector3:
    var texture := clip.sprite_frames.get_frame_texture(clip.animation, index) as AtlasTexture
    var image := texture.atlas.get_image().get_region(texture.region)
    image.convert(Image.FORMAT_RGBA8)
    var width := image.get_width()
    var data := image.get_data()
    var first := image.get_height()
    var last := -1
    for px in range(width * image.get_height()):
        if data[4 * px + 3] >= MIN_ALPHA:
            first = mini(first, px / width)
            last = px / width
    var head := 0.0
    var count := 0
    for px in range(first * width, (first + (last - first) / 3) * width):
        if data[4 * px + 3] >= MIN_ALPHA:
            head += px % width
            count += 1
    check(count > 0, "empty frame")
    var origin := clip.offset + texture.margin.position
    if clip.centered:
        origin -= texture.get_size() * .5
    var scale_px := clip.global_scale.abs()
    return Vector3((last + 1 - first) * scale_px.y,
            clip.position.y + (origin.y + last + 1) * scale_px.y,
            (head / maxi(count, 1) + origin.x) * scale_px.x)


func pose(clip: AnimatedSprite2D, index: int, x: int, y: int, world: Node = null) -> void:
    if world:
        var person := clip.get_parent().duplicate() as Node2D
        root.add_child(person)
        person.position = Vector2(x, y)
        person.show()
        var span: Vector2 = world.walker_foot_span[clip.animation]
        var half_step := (span.y - span.x) * clip.global_scale.x * .5
        world._walk_pose(person, half_step * index, true)
        check(person.get_node("Walker").frame == index, "rendered stance " + clip.animation)
    else:
        var copy := clip.duplicate() as AnimatedSprite2D
        copy.autoplay = ""
        copy.stop()
        root.add_child(copy)
        copy.global_scale = clip.global_scale
        copy.position = Vector2(x, y) + clip.position
        copy.animation = clip.animation
        copy.frame = index
        copy.show()
    var tick := ColorRect.new()
    tick.position = Vector2(x - 1, y)
    tick.size = Vector2(2, 8)
    tick.color = Color("774D21")
    root.add_child(tick)


func check_step(world: Node, person: Node2D) -> void:
    var gait: AnimatedSprite2D = person.get_node("Walker")
    var direction := 1.0 if person.get_index() % 2 == 0 else -1.0
    var source_right := gait.animation in [&"Courier", &"Guest"]
    check((source_right != gait.flip_h) == (direction > 0.0), "facing " + gait.animation)
    check(not gait.is_playing(), "free-running frame clock " + gait.animation)
    var span: Vector2 = world.walker_foot_span[gait.animation]
    var step := (span.y - span.x) * gait.global_scale.x
    check(step > 0.0, "positive step length")
    var original := person.position
    for side in 2:
        var shadow: Sprite2D = person.get_node("Contacts").get_child(side)
        var contact_x := 0.0
        for sample in 9:
            var distance := step * (side + sample / 8.0)
            person.position.x = original.x + direction * distance
            world._walk_pose(person, distance, true)
            if sample == 0:
                contact_x = shadow.global_position.x
            check(absf(shadow.global_position.x - contact_x) < 0.002, "sliding contact " + gait.animation)
            check(is_equal_approx(shadow.modulate.a, 1.0), "support shadow " + gait.animation)
            if sample % 4 == 0:
                var expected := (2 * side + sample / 4) % 4
                check(gait.frame == expected, "contact/passing order " + gait.animation)
    person.position = original


func check_motion(world: Node, group: Node2D, hero: Node) -> void:
    var street := Street.new()
    world._game = street
    world._state = street
    world._hero = hero
    world._strength = 2.0
    group.show()
    world._dress_walkers(0)
    world._town(0.0)
    var first := group.get_child(0)
    check(not first.get_node("Contacts").visible, "shadow before GFX_03")
    street.shaded = true
    var snapshots := []
    for fps in [30, 60, 144]:
        world._distance = 0.0
        world._town(0.0)
        var start := Vector2(first.position.x, group.get_child(1).position.x)
        for tick in fps:
            world._town(1.0 / fps)
        var end := Vector2(first.position.x, group.get_child(1).position.x)
        check((end - start).is_equal_approx(Vector2(1, -1) * world.pass_speed), "speed at %d fps" % fps)
        var result := []
        for actor in group.get_children():
            var clip: AnimatedSprite2D = actor.get_node("Walker")
            result.append(Vector2(clip.frame, clip.frame_progress))
        snapshots.append(result)
    check(snapshots[0] == snapshots[1] and snapshots[1] == snapshots[2], "frame rate affects stride")
    check(first.get_node("Contacts").visible, "missing contact shadow after GFX_03")
    var saved_speed: float = world.pass_speed
    world.pass_speed = 0.0
    world._town(1.5)
    var gait: AnimatedSprite2D = first.get_node("Walker")
    check(Vector2(gait.frame, gait.frame_progress) == snapshots[0][0], "walking in place")
    world.pass_speed = saved_speed


func run() -> void:
    var sheet := ""
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--sheet="):
            sheet = arg.trim_prefix("--sheet=")
    RenderingServer.set_default_clear_color(Color("EFDCBE"))
    check(sheet.is_empty() or DisplayServer.get_name() != "headless", "--sheet needs a renderer")
    var hero := HERO.instantiate()
    var idle := hero.get_node("Art/Idle") as AnimatedSprite2D
    var reference := measure(idle, 0).x
    var world := VISUALS.instantiate()
    root.add_child(world)
    var group := world.get_node("Crowd") as Node2D
    world._dress_walkers(0)
    print("Idle height %.1fpx" % reference)
    for i in 4:
        var y := 199 + 218 * i
        if not sheet.is_empty():
            var baseline := ColorRect.new()
            baseline.position.y = y
            baseline.size = Vector2(1600, 1)
            baseline.color = Color("8B6845")
            root.add_child(baseline)
            pose(idle, 0, 160, y)
        var person := group.get_child(i) as Node2D
        var gait := person.get_node("Walker") as AnimatedSprite2D
        gait.animation = world.CAST[i]
        var sample := PackedStringArray()
        check(gait.sprite_frames.get_frame_count(gait.animation) == 4, str(gait.animation))
        var heights := []
        var horizontal := []
        for frame in gait.sprite_frames.get_frame_count(gait.animation):
            var frame_data := measure(gait, frame)
            var gap := frame_data.y + person.global_position.y - FLOOR
            sample.append("%.2f/%.2f/%.2f" % [frame_data.x, gap, frame_data.z])
            check(absf(frame_data.x - reference) < 8, "%s height %d" % [gait.animation, frame])
            check(absf(gap) < .5, "%s floor %d" % [gait.animation, frame])
            heights.append(frame_data.x)
            horizontal.append(frame_data.z)
            if not sheet.is_empty():
                pose(gait, frame, 480 + 284 * frame, y + roundi(person.global_position.y - FLOOR), world)
        check(heights.max() - heights.min() <= 2, "%s height drift" % gait.animation)
        check(horizontal.max() - horizontal.min() <= 1, "%s head drift" % gait.animation)
        print(gait.animation, " height/feet/head X ", sample)
    var by_actor := {}
    for district in 7:
        world._dress_walkers(district)
        for person in group.get_children():
            var clip := person.get_node("Walker") as AnimatedSprite2D
            var id := clip.animation
            check(is_equal_approx(person.global_position.y, FLOOR), "street floor")
            check(clip.global_scale.is_equal_approx(by_actor.get(id, clip.global_scale)),
                    "%s perspective %s" % [id, clip.global_scale])
            by_actor[id] = clip.global_scale
            check_step(world, person)
    check(by_actor.size() == 4, "missing walker")
    check_motion(world, group, hero)
    if not sheet.is_empty() and DisplayServer.get_name() != "headless":
        await process_frame
        await RenderingServer.frame_post_draw
        check(root.get_texture().get_image().save_png(sheet) == OK, "sheet write")
    hero.free()
    world.free()
    if not errors:
        print("PASS 16 walk frames, seven districts, facing, planted steps, stops and 30/60/144 fps")
    quit(1 if errors else 0)
