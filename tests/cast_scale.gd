extends SceneTree
## Measure the drawn figures, not the dimensions of their transparent atlas cells.
## Use --fixed-fps 60. No campaign state or save files are required.
const HERO := preload("res://actors/detective.tscn")
const PROFILE := preload("res://growth/state.gd")
const STREETS := ["post", "station", "foundry", "garden", "press", "canal", "tower"]
# 원화의 정수리에서 턱까지 잰 길이(px). 리본, 포니테일, 뻗은 팔과 다리는 제외한다.
# SpriteFrames에서 원화를 교체하거나 순서를 바꿨을 때 함께 갱신한다.
const HEAD_SPANS := {
    &"idle": [259, 259, 258, 258, 258, 259, 259, 259, 258, 259],
    &"walk": [191.0, 191.2, 191.2, 190.7, 190.7, 189.6, 189.8, 189.8, 189.8, 189.8, 189.8, 190.0, 190.2, 191.2, 190.2, 191.2, 191.0, 191.4, 191.0, 191.0, 190.0, 190.2, 190.2, 190.2],
    &"run": [205, 202, 204, 204, 205, 204, 205, 206, 207, 208, 202, 202],
    &"up": [231],
    &"down": [244],
    &"crouch": [243],
    &"look": [261],
    &"turn": [253, 251, 240, 247],
    &"walk_turn": [252, 252, 244, 244],
    &"pivot": [254, 258, 253, 241],
    &"launch": [222],
    &"apex": [222, 232, 243],
    &"land": [250, 252, 252, 249, 250, 246, 250],
    &"roll": [252, 247],
    &"shift": [248, 247, 252, 251],
    &"ease": [256, 250, 247, 242],
    &"brake": [258, 252, 248, 249],
}
var failures := 0
var bounds := {}
var current_sheet: Texture2D
var sheet_pixels: Image


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, note: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL ", note)


func ink(texture: AtlasTexture) -> Vector3:
    if bounds.has(texture):
        return bounds[texture]
    if current_sheet != texture.atlas:
        current_sheet = texture.atlas
        sheet_pixels = current_sheet.get_image()
    var image := sheet_pixels.get_region(texture.region)
    image.convert(Image.FORMAT_RGBA8)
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


func resident(art: Sprite2D, note: String) -> float:
    var tex := art.texture as AtlasTexture
    var area := ink(tex)
    var origin := art.offset + tex.margin.position - tex.get_size() * 0.5
    var feet := art.position + (origin+Vector2(area.z,area.y))*art.scale
    check(feet.length() < 0.6, note + " drifting shoes " + str(feet))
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
        var stance := resident(npc.get_node("Icon"),key)
        var reply := resident(npc.get_node("Gesture"),key)
        check(absf(stance-reply) < 0.5,key + " talking pose")
        check(absf(stance - sizes.get(npc.caption,stance)) < 0.5,key + " second appearance")
        sizes[npc.caption] = stance
        if key == "station":
            station = street
        else:
            street.free()
    for guest in station.get_node("Square").get_children():
        var copy: Sprite2D = guest.duplicate()
        copy.position.x = 0
        var pixels := resident(copy,guest.name)
        var name_index := int(String(guest.name).right(1))
        check(absf(pixels - sizes[["그레타","클라라","레오","토비"][name_index-2]]) < 0.5,"crowd " + str(guest.name))
        copy.free()
    station.free()
    var intro := preload("res://scenes/main.tscn").instantiate()
    var campaign := preload("res://city/campaign.tscn").instantiate()
    var before: Sprite2D = intro.get_node("World/Owl")
    var after: Sprite2D = campaign.get_node("Owl")
    check(before.texture == after.texture and before.scale == after.scale,"companion handoff")
    var echo: Sprite2D = campaign.get_node("Echo")
    echo.position = Vector2.ZERO
    check(absf(resident(echo,"echo") - sizes["토비"]) < 0.5,"echo height")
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
    var walk_heads: Array[float] = []
    for pose: AnimatedSprite2D in clips.get_children():
        var bank := pose.sprite_frames
        for action in bank.get_animation_names():
            actor._play(pose,action)
            for index in bank.get_frame_count(action):
                pose.frame = index
                var tex := bank.get_frame_texture(action,index) as AtlasTexture
                check(tex.get_size() == Vector2(1024, 768) and pose.offset == Vector2(-512, -720), "canvas " + action)
                var free_space := tex.margin.size - tex.margin.position
                check(tex.margin.position.x >= 0 and tex.margin.position.y >= 0 and free_space.x >= 0 and free_space.y >= 0, "overflow " + action)
                var area := ink(tex)
                var head: float = HEAD_SPANS[action][index] * pose.scale.y
                check(absf(head - 70.5) < 3.1, "%s[%d] head %.2f" % [action, index, head])
                var pixels := area.x * pose.scale.y
                var gap := (area.y + pose.offset.y + tex.margin.position.y)*pose.scale.y
                if action == &"run" and index in [0,6]:
                    check(gap < -15 and gap > -27,"running stride")
                elif action == &"run" and index in [1,5,7,11]:
                    check(gap < -0.5 and gap > -5.0,"toe-off or descent %d gap %.2f" % [index, gap])
                elif action == &"apex" and index > 0:
                    check(gap < -13.0 and gap > -15.0, "folded knees at apex " + str(gap))
                else:
                    check(absf(gap) < 0.5,"ground contact " + action + str(gap))
                if action == &"walk":
                    walk_heights.append(pixels)
                    walk_heads.append(head)
                    check(tex.region.size == Vector2(576, 576) and tex.margin.position == Vector2(158, 188), "walk pivot")
                    check(is_equal_approx(pose.scale.y, 0.3575), "variable walk scale")
                    check(167 < pixels and pixels < 176, "walk height " + str(pixels))
                if action in [&"idle",&"turn",&"walk_turn"] or (action == &"walk" and index in [0,12]):
                    check(absf(pixels-169) < 2,"standing size " + action)
                if action == &"pivot" or (action == &"run" and index not in [0,6]):
                    check(absf(pixels-166) <= 4,"running size " + action + str(pixels))
                check(absf(pose.scale.y-pose.scale.x) < 0.001,"undistorted " + action)
                if action in [&"launch", &"up"]:
                    check(175 < pixels and pixels < 185, "extended jump " + action + str(pixels))
                if action in [&"brake", &"shift", &"ease"]:
                    check(absf(pixels - 169) < 4, "pace height " + action + str(pixels))
                if action in [&"land", &"roll"]:
                    check(160 < pixels and pixels < 175, "landing height " + action + str(pixels))
                frames[tex] = true
    check(frames.size()==80,"missing hero frames")
    check(walk_heads.size() == 24 and walk_heads.max() - walk_heads.min() < 0.9, "walk head size")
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
    print("Actor scale: 80 detective frames, both landings, 7 districts, square, owl, echo, %d failures" % failures)
    quit(1 if failures else 0)
