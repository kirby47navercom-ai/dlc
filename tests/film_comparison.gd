extends SceneTree
## 진열장 속 영상이 실제로 서로 다른 원화를 쓰고, 좌우 비율과 발밑이 유지되는지 확인한다.
const Model = preload("res://growth/state.gd")
var film = preload("res://growth/film/Viewer.tscn").instantiate()
var faces = preload("res://growth/film/Faces.tscn").instantiate()
var failures := 0
var _used := {}
var reader := preload("res://tests/atlas_pixels.gd").new()


func _initialize() -> void:
    test.call_deferred()


func check(ok: bool, line: String) -> void:
    if not ok:
        if failures < 8: printerr("FAIL ",line)
        failures += 1


func ink(sprite: Sprite2D) -> Rect2:
    var image := sprite.texture as AtlasTexture
    if not _used.has(image):
        # GPU compression leaves invisible alpha below 3% around the ink.
        var cell: Image = reader.cell(image)
        for y in cell.get_height():
            for x in cell.get_width():
                var ink_color := cell.get_pixel(x,y)
                if ink_color.a > 0.0 and ink_color.a < 0.03:cell.set_pixel(x,y,Color.TRANSPARENT)
        var painted := Rect2(cell.get_used_rect())
        painted.position += image.margin.position
        _used[image] = painted
    var source: Rect2 = _used[image]
    source.position += sprite.offset
    return sprite.transform * source


func reel(row: int, state) -> void:
    film.show_pair(row,state)
    film.set_process(false)
    var draft: Sprite2D = film.get_node("Draft")
    var proof: Sprite2D = film.get_node("Proof")
    var names := {}
    var plain := {}
    var restored := {}
    var turns := {}
    var space := Rect2()
    var title: String = film.get_node("ProofText").text
    for i in (475 if row == 1 else 137):
        film._process(1.0 / 60)
        names[film._action] = true
        turns[signf(proof.scale.x)] = true
        check(draft.scale == proof.scale and draft.position.y == proof.position.y, "Proof synchronization")
        check(title == film.get_node("ProofText").text, "No flickering labels")
        if row in [0,1,2,4]:
            check(proof.scale.abs().is_equal_approx(Vector2.ONE*film.detective_scale), "Same scale for different actions")
        if row in [3,5] or film._action == [&"walk",&"run",&"apex",&"talk",&"walk",&"flight"][row]:
            plain[draft.texture] = true
            restored[proof.texture] = true
        var view: Rect2 = ink(proof)
        space = view if not space.has_area() else space.merge(view)
    check(restored.size() > plain.size(), "More unique drawings for row %d" % row)
    check(space.position.x >= 246 and space.end.x <= 477 and space.position.y >= 14 and space.end.y <= 166, "Aperture %d %s" % [row,space])
    if row == 1:
        for name in film.running:
            check(names.has(StringName(name)), "Missing " + name)
        check(turns.size() == 2, "Change direction")
    if row == 2:
        for name in film.jump:
            check(names.has(StringName(name)), "Missing " + name)
    print(row," ",plain.size()," / ",restored.size()," ",space)


func test() -> void:
    root.add_child(film)
    root.add_child(faces)
    var state := Model.new()
    state.earn(50,220)
    state.unlock_old(["GFX_01","GFX_02","SYS_INTER","ACH_CASE1"])
    for row in 6:
        reel(row,state)
    film.show_pair(3,state)
    check(film._action == &"Guest", "No early witness in the motion viewer")
    film.meetings = {"1:npc":true}
    reel(3,state)
    check(film._action == &"talk", "A real witness after meeting")
    film.show_pair(1,state)
    film._process(2.6)
    film.show_pair(0,state)
    check(film.get_node("Proof").scale.x > 0 and film._step == 0, "Fresh reel facing")
    faces.compare(true,state)
    check(faces._met.is_empty(), "A route unlock is not a witness meeting")
    faces.meetings = {"1:npc":true}
    faces.compare(true,state)
    var before := faces.get_node("Current")
    var after := faces.get_node("Next")
    check(before.visible and before.texture == after.texture, "Rest before acting")
    faces._process(0.52)
    check(before.texture != after.texture and after.texture == faces.cast.expressions[5], "Face changes")
    faces._process(0.78)
    faces._process(0.42)
    check(before.texture == faces.cast.guests["마르코"][0] and after.texture == faces.cast.guests["마르코"][1], "Witness acts")
    faces.compare(true,state,true)
    var single := faces.get_node("Single")
    check(single.visible and not before.visible and not after.visible, "Owned portrait fills one aperture")
    faces._process(.49)
    check(single.texture == faces.cast.expressions[5], "Reaction after purchase")
    faces._process(.74)
    faces._process(.42)
    check(single.texture == faces.cast.guests["마르코"][1], "Met witness on the finished print")
    faces.meetings = {}
    var solo := Model.new()
    solo.earn(50,500)
    faces.compare(true,solo)
    check(not before.visible and after.visible, "Absent conversation paper stays absent on the left")
    solo.unlock_old(["UI_GUIDE"])
    faces.compare(true,solo)
    faces._process(0.48)
    check(before.visible and before.texture == after.texture and before.texture == faces.cast.expressions[5], "Level six reactions already recovered")
    faces._process(0.8)
    faces._process(0.48)
    check(before.texture == after.texture and after.texture == faces.cast.expressions[4], "Solo reel advances every beat")
    faces.compare(false,state)
    check(not faces.visible and not faces.is_processing(), "No hidden playback")
    print("Workshop film: synchronized walk, acceleration, turn, jump, landing, owl, portraits, %d failures" % failures)
    quit(1 if failures else 0)
