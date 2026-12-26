extends SceneTree
## godot --headless --fixed-fps 60 --script res://tests/resident_motion.gd
## 저장 파일 없이 거리 씬에 둔 주민과 광장 손님의 실제 아틀라스 및 재생을 검사한다.

const FIELD := preload("res://city/field.gd")
const INK := preload("res://art/field_ink.tres")
const HEIGHTS := {"station": 178, "foundry": 174, "garden": 171, "press": 163, "post": 166, "tower": 181}

var failures := 0
var checked := {}
var reader := preload("res://tests/atlas_pixels.gd").new()
var city


func check(ok: bool, label: String) -> void:
    if not ok:
        if failures < 12:
            push_error(label)
        failures += 1


func measure(tex: AtlasTexture, sprite: Sprite2D, key: String) -> void:
    if checked.has(tex):
        return
    checked[tex] = true
    var image := reader.cell(tex)
    var bytes := image.get_data()
    var w := image.get_width()
    var h := image.get_height()
    var top := h
    var bottom := 0
    for i in w * h:
        if bytes[4 * i + 3] >= 120:
            top = mini(top, i / w)
            bottom = i / w + 1
    var left := w
    var right := 0
    # 토비의 배달 가방과 클라라의 치맛단을 제외하고 양쪽 밑창만 잰다.
    for i in range(maxi(0, bottom - 14) * w, bottom * w):
        if bytes[4 * i + 3] >= 120:
            left = mini(left, i % w)
            right = maxi(right, i % w + 1)
    var foot := (Vector2((left + right) * 0.5, bottom) + sprite.offset - tex.get_size() * 0.5) * sprite.scale
    var height := (bottom - top) * sprite.scale.y
    var label := "%s frame %s" % [key, tex.region.position]
    check(foot.length() < 0.6, label + " floating shoes " + str(foot))
    check(top > 4 and bottom < h - 4 and absf(height - HEIGHTS[key]) < 5, label + " height " + str(height))


func exercise(icon, gesture: Sprite2D, key: String) -> void:
    var actor := FIELD.Resident.new(key, icon, gesture)
    city._residents.clear()
    city._residents.append(actor)
    icon.get_parent().show()
    city.hero.position.x = icon.global_position.x + 100
    city.hud.talk.get_node("Speaker").text = key
    city.hud.talk.get_node("Body").text = key
    var bank: SpriteFrames = icon.poses
    var rest := bank.get_frame_texture(&"idle", 0)
    check(icon.texture == rest and icon.material == INK, key + " editor pose")
    if gesture:
        check(gesture.scale == icon.scale and gesture.offset == icon.offset and gesture.material == INK,
                key + " speech size/outline")
    var drawings := {}
    for action in [&"idle", &"talk"]:
        check(bank.get_frame_count(action) >= 4 and bank.get_animation_speed(action) > 0, key + " " + action)
        for i in bank.get_frame_count(action):
            var drawing := bank.get_frame_texture(action, i)
            drawings[drawing] = true
            measure(drawing, icon, key)
    check(drawings.size() >= 12, key + " missing drawings")
    for hz in [30, 60, 120]:
        city._residents_tick(0.0, false)
        city.mode = FIELD.Mode.FIELD
        var idle := {}
        var speech := {}
        var dt: float = 1.0 / hz
        for i in 6 * hz:
            city.clock += dt
            city._residents_tick(dt, true)
            idle[icon.texture] = true
            if icon.texture != rest:
                check(is_equal_approx(icon.scale.y, actor.rest_size.y), key + " layered breathing")
        city.mode = FIELD.Mode.TALK
        # This isolated scene has no dialogue runner. Mirror the moment that
        # HUD.say() puts the letter on screen, including the preceding gap.
        city._residents_tick(dt, true)
        check(actor.line.is_empty() and (not gesture or not gesture.visible), key + " hidden letter stays silent")
        city.hud.talk.show()
        for i in 3 * hz:
            city.clock += dt
            city._residents_tick(dt, true)
            var active: Sprite2D = gesture if gesture else icon
            check(active.visible and active.flip_h and active.texture == icon.texture, key + " speaking")
            if active.texture != rest:
                check(is_equal_approx(active.scale.y, actor.rest_size.y), key + " layered gesture")
            if active.texture not in idle:
                speech[active.texture] = true
        check(idle.size() > 2 and speech.size() >= 4, "%s @%d Hz quiet and speech frames" % [key, hz])
        check(icon.texture in idle, key + " kept gesturing on a single line")
        city.hud.talk.get_node("Body").text += "."
        city._residents_tick(0.25, true)
        city.hud.talk.hide()
        city.mode = FIELD.Mode.FIELD
        for i in hz:
            city._residents_tick(dt, true)
        check(icon.texture in idle, key + " speech cancellation")
        city.growth.asides.words.text = key + " / aside"
        city.growth.asides.guest = key
        city._residents_tick(dt, true)
        check(actor.line == city.growth.asides.words.text, key + " speaks while the player walks")
        city.growth.asides.guest = ""
        city._residents_tick(dt, true)
        check(actor.line.is_empty(), key + " hands the line back to the detective")
        city._residents_tick(dt, false)
        check(icon.texture == rest and icon.visible and (not gesture or not gesture.visible), key + " frozen")


func _initialize() -> void:
    # 실제 필드와 대화창을 쓰되 트리에 넣지 않아 게임 저장 및 복원을 시작하지 않는다.
    city = preload("res://city/campaign.tscn").instantiate()
    city.hero = city.get_node("Detective")
    city.growth = city.get_node("Growth")
    city.growth.asides = city.growth.get_node("Asides")
    city.growth.asides.words = city.growth.asides.get_node("Whisper/Slip/Words")
    city.hud = city.get_node("HUD")
    city.hud.talk = city.hud.get_node("Screen/Talk")
    for district in HEIGHTS.keys() + ["canal"]:
        var street = load("res://city/streets/%s.tscn" % district).instantiate()
        var npc = street.get_node("Points/NPC")
        city._witness = npc
        exercise(npc.get_node("Icon"), npc.get_node("Gesture"), "post" if district == "canal" else district)
        if district == "station":
            for guest in street.get_node("Square").get_children():
                var key: String = ["foundry", "garden", "press", "post"][int(String(guest.name).right(1)) - 2]
                exercise(guest, null, key)
        street.free()
    city.free()
    print("Resident motion: 7 districts, 4 square guests, %d drawings, %d failures" % [checked.size(), failures])
    quit(1 if failures else 0)
