extends SceneTree
## Measure the drawn figures, not the dimensions of their transparent atlas cells.
## Use --fixed-fps 60. No campaign state or save files are required.
const HERO := preload("res://actors/detective.tscn")
const PROFILE := preload("res://growth/state.gd")
const STREETS := ["post", "station", "foundry", "garden", "press", "canal", "tower"]
# 흰 배경에서 측정한 각 포즈의 전체 높이. 같은 스케일에서 몸을 접을 때의 변화도 검사한다.
const HEIGHTS := {
    &"sail": [516, 515, 511, 494, 469, 461, 461, 464, 464, 464, 464, 488, 520, 522, 516, 516, 516, 516],
    &"rise": [496, 496, 496, 496, 496, 497, 497, 497, 497, 497, 497, 496, 496, 496, 496, 496, 496, 496],
    &"spring": [397, 397, 393, 382, 373, 369, 371, 381, 387, 396, 397, 397, 397, 397, 397, 397, 397, 397],
    &"airstep": [516, 511, 483, 491, 491, 444, 437, 441, 491, 494, 495, 496],
    &"plunge": [516, 516, 516, 516, 515, 479, 473, 459, 453, 461, 478, 502],
    &"idle": [470, 468, 465, 463, 462, 461, 459, 458, 458, 458, 459, 459, 460, 461, 461, 463, 466, 468, 469, 470, 470, 470],
    &"walk": [471, 474, 475, 478, 480, 485, 490, 490, 490, 488, 483, 480, 472, 473, 475, 477, 479, 486, 490, 491, 490, 488, 481, 479],
    &"run": [421, 421, 476, 473, 468, 473, 481, 489, 479, 440, 437, 474, 472, 470, 479, 488, 468, 434],
    &"up": [450, 463, 477, 497, 505, 501, 501, 500, 499, 499, 498, 496],
    &"down": [469, 469, 469, 485, 509, 514, 525, 519, 516],
    &"crouch": [470, 476, 482, 485, 487, 486, 480, 452, 435, 420, 409, 397, 395, 395, 396, 396, 397, 397],
    &"look": [470, 470, 479, 482, 480, 478, 474, 455, 445, 445, 436, 425, 424, 421, 421, 421, 421, 421],
    &"turn": [470, 471, 471, 471, 471, 470],
    &"walk_turn": [471, 472, 487, 489, 492, 471],
    &"pivot": [476, 462, 483, 495, 497, 487],
    &"launch": [463, 450, 445],
    &"apex": [496, 491, 484, 479, 477, 475, 471, 468, 465, 465],
    &"land": [524, 505, 465, 408, 373, 402, 435, 445, 466, 470],
    &"roll": [503, 448, 433, 436],
    &"shift": [471, 461, 448, 451, 476, 450, 422],
    &"ease": [421, 461, 451, 471, 488, 483, 471],
    &"brake": [421, 442, 455, 453, 464, 466, 470, 470],
}
# 발 기준선 위로 부츠가 뜬 거리(시트 px).
const CLEARANCE := {
    &"airstep": [0, 2, 8, 8, 22, 42, 40, 42, 10, 2, 0, 0],
    &"plunge": [0, 0, 0, 0, 0, 9, 18, 16, 20, 12, 8, 0],
    &"run": [65, 64, 0, 0, 0, 0, 0, 0, 14, 51, 51, 0, 0, 0, 0, 0, 22, 55],
    &"down": [42, 35, 29, 22, 14, 8, 0, 0, 0],
    &"apex": [0, 7, 15, 23, 34, 43, 50, 52, 52, 48],
    &"roll": [0, 0, 0, 33],
    &"shift": [0, 0, 0, 0, 0, 30, 65],
    &"ease": [65, 9, 0, 0, 0, 0, 0],
    &"brake": [65, 25, 0, 0, 0, 0, 0, 0],
}
var failures := 0
var bounds := {}
var reader := preload("res://tests/atlas_pixels.gd").new()


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, note: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL ", note)


func ink(texture: AtlasTexture) -> Vector3:
    if bounds.has(texture):
        return bounds[texture]
    var image := reader.cell(texture)
    var data := image.get_data()
    var w := image.get_width()
    var top := image.get_height()
    var last := -1
    for p in range(w * image.get_height()):
        if data[4*p+3] >= 120:
            top = mini(top, p / w)
            last = p / w
    assert(last >= top)
    # Average the outside edges of both shoes, ignoring the cuffs.
    var low := w
    var high := 0
    # 448px 주민 셀에서는 배달 가방이 뒤꿈치까지 내려온다.
    var sole_rows := 13 if texture.region.size.y == 448 else 28
    for p in range((last - sole_rows)*w,(last+1)*w):
        if data[4*p+3] >= 120:
            low = mini(low,p%w)
            high = maxi(high,p%w)
    bounds[texture] = Vector3(last+1-top, last+1, (low+high+1)*0.5)
    return bounds[texture]


func resident(art: Sprite2D, note: String, stance: Vector2) -> float:
    var tex := art.texture as AtlasTexture
    var area := ink(tex)
    var origin := art.offset + tex.margin.position - tex.get_size() * 0.5
    var feet := art.position + (origin+Vector2(area.z,area.y))*art.scale
    check(feet.distance_to(stance) < 0.6, note + " drifting shoes " + str(feet))
    check(is_equal_approx(art.scale.x,art.scale.y), note + " stretched")
    var pixels := art.scale.y*area.x
    check(158 <= pixels and pixels <= 182,note + " unexpected height " + str(pixels))
    return pixels


func cast() -> void:
    var sizes := {}
    var station: Node2D
    for key in STREETS:
        var street = load("res://city/streets/%s.tscn" % key).instantiate()
        var npc = street.get_node("Points/NPC")
        var at: Vector2 = npc.get_node("Shade").position
        var stance := resident(npc.get_node("Icon"),key,at)
        var reply := resident(npc.get_node("Gesture"),key,at)
        check(absf(stance-reply) < 0.5,key + " talking pose")
        check(absf(stance - sizes.get(npc.caption,stance)) < 0.5,key + " second appearance")
        sizes[npc.caption] = stance
        if key == "station":
            station = street
        else:
            street.free()
    for guest in station.get_node("Square").get_children():
        var pixels := resident(guest,guest.name,guest.position + guest.get_node("Shade").position)
        var name_index := int(String(guest.name).right(1))
        check(absf(pixels - sizes[["그레타","클라라","레오","토비"][name_index-2]]) < 0.5,"crowd " + str(guest.name))
    station.free()
    var intro := preload("res://scenes/main.tscn").instantiate()
    var campaign := preload("res://city/campaign.tscn").instantiate()
    var before: Sprite2D = intro.get_node("World/Owl")
    var after: Sprite2D = campaign.get_node("Owl")
    check(before.texture == after.texture and before.scale == after.scale,"companion handoff")
    var echo: Sprite2D = campaign.get_node("Echo")
    echo.position = Vector2.ZERO
    check(absf(resident(echo,"echo",Vector2.ZERO) - sizes["토비"]) < 0.5,"echo height")
    intro.free()
    campaign.free()


func run() -> void:
    cast()
    var actor := HERO.instantiate()
    var floor_node := StaticBody2D.new()
    var shape := CollisionShape2D.new()
    shape.shape = WorldBoundaryShape2D.new()
    floor_node.add_child(shape)
    root.add_child(floor_node)
    root.add_child(actor)
    var model := PROFILE.new()
    model.unlock_old(["MOV_BASE","ACH_ROOF","MOV_AGILE"])
    actor.configure(model)
    var clips := actor.get_node("Art")
    var frames := {}
    var walk_heights: Array[float] = []
    var actions := {}
    for pose: AnimatedSprite2D in clips.get_children():
        var bank := pose.sprite_frames
        for action in bank.get_animation_names():
            actions[action] = true
            check(bank.get_frame_count(action) == HEIGHTS[action].size(), "frame count " + action)
            actor._play(pose,action)
            for index in bank.get_frame_count(action):
                pose.frame = index
                var tex := bank.get_frame_texture(action,index) as AtlasTexture
                check(tex.get_size() == Vector2(1024, 768) and pose.offset == Vector2(-512, -720), "canvas " + action)
                var free_space := tex.margin.size - tex.margin.position
                check(tex.margin.position.x >= 0 and tex.margin.position.y >= 0 and free_space.x >= 0 and free_space.y >= 0, "overflow " + action)
                var area := ink(tex)
                var label := "%s[%d]" % [action, index]
                check(tex.region.size == Vector2(576,576), "cell " + label)
                check(tex.region.position.x >= 0 and tex.region.position.y >= 0
                        and tex.region.end.x <= tex.atlas.get_width()
                        and tex.region.end.y <= tex.atlas.get_height(), "crop " + label)
                check(pose.scale.is_equal_approx(Vector2(0.3575,0.3575)), "variable scale " + label)
                check(absf(area.x - HEIGHTS[action][index]) <= 2.0, "silhouette " + label + str(area.x))
                var lift: float = CLEARANCE[action][index] if CLEARANCE.has(action) else 0.0
                var gap := area.y + pose.offset.y + tex.margin.position.y
                check(absf(gap + lift) <= 1.0, "boot line " + label + str(gap))
                var pixels := area.x * pose.scale.y
                if action == &"walk":
                    walk_heights.append(pixels)
                    check(tex.margin.position == Vector2(158, 188), "walk pivot")
                    check(167 < pixels and pixels < 176, "walk height " + str(pixels))
                if action == &"idle" or action == &"turn":
                    check(absf(pixels-167) <= 4, "standing size " + label)
                if action == &"run" and index in [2, 11]:
                    # One source pixel is a third of a pixel on screen, within block compression.
                    check(absf(pixels-169) < 3 and absf(gap) <= 1.0, "running contact %s %.2f %.1f" % [label,pixels,gap])
                if action == &"run" and index in [0,9]:
                    check(gap < -45 and gap > -70, "running stride " + label)
                frames[tex] = true
    check(frames.size() == 266 and actions.size() == 22, "missing hero drawings or clips")
    check(walk_heights.size() == 24, "walk frame count")
    for i in walk_heights.size():
        check(absf(walk_heights[i] - walk_heights[i-1]) < 3.0, "walk seam or height pop at " + str(i))
    # A mirrored transform in Godot may have a negative Y scale. A landing tween
    # that writes scale.y can flip the entire body through zero.
    for direction in [actor.left_action, actor.right_action]:
        actor.position = Vector2(0,-430)
        actor.velocity = Vector2.ZERO
        Input.action_press(direction)
        for i in 50:
            if i == 8:
                Input.action_release(direction)
            await physics_frame
            var art: Transform2D = actor.art.transform
            check(is_equal_approx(art.x.length(),1) and art.y.is_equal_approx(Vector2.DOWN),"landing distortion")
            check(signf(art.x.x) == actor.facing,"landing flipped")
        check(actor.is_on_floor() and absf(actor.position.y) < 1, "never landed")
    print("Actor scale: 266 detective frames, both landings, 7 districts, square, owl, echo, %d failures" % failures)
    quit(1 if failures else 0)
