extends SceneTree
## Run with --headless --script res://tests/walkers.gd. With a renderer, append
## -- --sheet=<absolute PNG path> to see all walk frames beside the idle detective.
const VISUALS := preload("res://growth/world/Visuals.tscn")
const HERO := preload("res://actors/detective.tscn")
const FLOOR := 772.0
const MIN_ALPHA := 87 # Ignore nearly transparent edge pixels below 34% opacity.

var errors := 0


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


func pose(clip: AnimatedSprite2D, index: int, x: int, y: int) -> void:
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
                pose(gait, frame, 480 + 284 * frame, y + roundi(person.global_position.y - FLOOR))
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
    check(by_actor.size() == 4, "missing walker")
    if not sheet.is_empty() and DisplayServer.get_name() != "headless":
        await process_frame
        await RenderingServer.frame_post_draw
        check(root.get_texture().get_image().save_png(sheet) == OK, "sheet write")
    hero.free()
    world.free()
    if not errors:
        print("PASS 16 walk frames, seven districts, steady sizes and boot anchors")
    quit(1 if errors else 0)
