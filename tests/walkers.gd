extends SceneTree
## Run with --headless --script res://tests/walkers.gd. With a renderer, append
## -- --sheet=<absolute PNG path> to see six poses per walker beside the idle detective.
const VISUALS := preload("res://growth/world/Visuals.tscn")
const HERO := preload("res://actors/detective.tscn")
const FLOOR := 772.0
const LANES := [741.0, 759.0]
const MIN_ALPHA := 87 # Ignore nearly transparent edge pixels below 34% opacity.

const FRAMES := 24
const INK := preload("res://art/field_ink.tres")
# Median stature of the existing four townspeople. The boots stay on the
# ground while the head rises and falls naturally over each pair of steps.
const STATURE := {&"Courier": 167.45, &"Guest": 170.20, &"Baker": 162.12, &"Maker": 174.48}

var errors := 0
var reader := preload("res://tests/atlas_pixels.gd").new()


class Street:
    enum Mode { FIELD, TALK }
    var mode := Mode.TALK
    var shaded := false
    var won := false
    var record := {"level":6}

    func has(feature: String) -> bool:
        return (feature == "GFX_03" and shaded) or (feature == "won" and won)


func _initialize() -> void:
    run.call_deferred()


func check(state: bool, reason: String) -> void:
    if not state:
        errors += 1
        printerr("FAIL ", reason)


func measure(clip: AnimatedSprite2D, index: int, span := Vector2.ZERO) -> Vector3:
    var texture := clip.sprite_frames.get_frame_texture(clip.animation, index) as AtlasTexture
    var image := reader.cell(texture)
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
    if span != Vector2.ZERO:
        check(first >= 4 and last < image.get_height() - 4, "vertical atlas gutter " + clip.animation)
        var progress := float(index % (FRAMES / 2)) / (FRAMES / 2)
        var support := lerpf(span.y, span.x, progress)
        if clip.animation in [&"Baker", &"Maker"]:
            support *= -1.0
        var distance := INF
        for p in range((last - 8) * width, (last + 1) * width):
            if data[4 * p + 3] >= MIN_ALPHA:
                distance = minf(distance, absf(p % width + origin.x - support))
        check(distance * scale_px.x < 6.0, "%s support shoe %d" % [clip.animation, index])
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
        var stride := (span.y - span.x) * clip.global_scale.x * 2.0
        world._walk_pose(person, stride * index / FRAMES, true)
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
        for sample in range(FRAMES / 2 + 1):
            var distance := step * (side + 2.0 * sample / FRAMES)
            person.position.x = original.x + direction * distance
            world._walk_pose(person, distance, true)
            if sample == 0:
                contact_x = shadow.global_position.x
            check(absf(shadow.global_position.x - contact_x) < 0.002, "sliding contact " + gait.animation)
            check(is_equal_approx(shadow.modulate.a, 1.0), "support shadow " + gait.animation)
            var expected := (side * (FRAMES / 2) + sample) % FRAMES
            check(gait.frame == expected, "contact/passing order " + gait.animation)
    person.position = original


func check_motion(world: Node, group: Node2D, hero: Node) -> void:
    var street := Street.new()
    world._game = street
    world._state = street
    world._hero = hero
    world._strength = 2.0
    # Keep all eight drawings in view for the frame-by-frame comparison.
    # world_art.gd covers walking off screen and jumping the camera back.
    world._width = group.get_viewport_rect().size.x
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
    check(group.y_sort_enabled and is_equal_approx(group.global_position.y, FLOOR), "street reference line")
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
        var baseline_y: float = LANES[i % 2]
        var gait := person.get_node("Walker") as AnimatedSprite2D
        gait.animation = world.CAST[i]
        var frames := gait.sprite_frames
        check(gait.material == INK, "shared outline " + gait.animation)
        check(frames.get_frame_count(gait.animation) == FRAMES, str(gait.animation))
        check(frames.get_animation_loop(gait.animation), "nonlooping " + gait.animation)
        var span: Vector2 = world.walker_foot_span[gait.animation]
        var heights: Array[float] = []
        var horizontal: Array[float] = []
        var cells := {}
        for frame in frames.get_frame_count(gait.animation):
            var atlas := frames.get_frame_texture(gait.animation, frame) as AtlasTexture
            check(atlas.filter_clip and not cells.has(atlas.region), "duplicate or unclipped frame " + gait.animation)
            cells[atlas.region] = true
            var frame_data := measure(gait, frame, span)
            var gap := frame_data.y + person.global_position.y - baseline_y
            check(absf(gap) < .5, "%s floor %d" % [gait.animation, frame])
            heights.append(frame_data.x)
            horizontal.append(frame_data.z)
            if not sheet.is_empty() and frame % 4 == 0:
                pose(gait, frame, 366 + 220 * (frame / 4), y + roundi(person.global_position.y - baseline_y), world)
        for frame in heights.size():
            check(absf(heights[frame] - heights[frame - 1]) < 3.6, "%s vertical jump %d" % [gait.animation, frame])
            check(absf(horizontal[frame] - horizontal[frame - 1]) < .75, "%s sideways jump %d" % [gait.animation, frame])
        check(horizontal.max() - horizontal.min() < 1.25, "%s head drift" % gait.animation)
        var bob := float(heights.max() - heights.min())
        check(bob > 2.0 and bob < 12.5, "%s walk bounce" % gait.animation)
        heights.sort()
        var middle := heights.size() / 2
        var typical := (heights[middle - 1] + heights[middle]) * .5
        check(absf(typical - reference) < 8, "%s height vs detective" % gait.animation)
        check(absf(typical - STATURE[gait.animation]) < 1.0, "%s stature" % gait.animation)
        print("%s median %.2fpx, bounce %.2fpx" % [gait.animation, typical, bob])
    reader = null
    var by_actor := {}
    for district in 7:
        world._dress_walkers(district)
        for person in group.get_children():
            var clip := person.get_node("Walker") as AnimatedSprite2D
            var id := clip.animation
            check(is_equal_approx(person.global_position.y, LANES[person.get_index() % 2]), "pedestrian lane")
            check(clip.global_scale.is_equal_approx(by_actor.get(id, clip.global_scale)),
                    "%s perspective %s" % [id, clip.global_scale])
            by_actor[id] = clip.global_scale
            check_step(world, person)
    check(by_actor.size() == 4, "missing walker")
    check_motion(world, group, hero)
    # 행인의 의심은 그 구역 사건을 풀기 전까지만 한다. 풀린 뒤에는 같은 의심을 띄우지 않는다.
    var street := Street.new()
    world._game = street
    world._state = preload("res://growth/state.gd").new()
    world._zone = 2
    world._index = 2
    check(world._passerby_line() == world._state.chatter[2], "passerby before the case")
    street.won = true
    check(world._passerby_line().is_empty(), "passerby repeats a solved doubt")
    street.record.level = 7
    for district in 7:
        world._index = district
        world._zone = district
        var line: String = world._passerby_line()
        check(not line.is_empty() and line != world._state.chatter[district], "restored chatter %d" % district)
    if not sheet.is_empty() and DisplayServer.get_name() != "headless":
        await process_frame
        await RenderingServer.frame_post_draw
        check(root.get_texture().get_image().save_png(sheet) == OK, "sheet write")
    hero.free()
    world.free()
    if not errors:
        print("PASS 96 walk frames, seven districts, facing, planted steps, stops and 30/60/144 fps")
    quit(1 if errors else 0)
