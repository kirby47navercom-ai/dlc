extends SceneTree
## godot --headless --script res://tests/portraits.gd
## 창 모드로 -- capture 를 덧붙이면 실제 대화창과 심문 카드를 나란히 비교한다.
## 저장 파일을 생성하거나 읽지 않는다. 원본 사진의 알파값은 측정에만 사용한다.

var hud := preload("res://interface/hud.tscn").instantiate()
var state := preload("res://growth/state.gd").new()
var errors := 0
var board := Control.new()


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, reason: String) -> void:
    if not ok:
        push_error(reason)
        errors += 1


func bounds(texture: Texture2D) -> Rect2:
    var pixels := texture.get_image()
    var size := pixels.get_size()
    var left := size.x
    var top := size.y
    var right := 0
    var bottom := 0
    for y in size.y:
        for x in size.x:
            if pixels.get_pixel(x, y).a > 0.6:
                left = mini(left, x)
                top = mini(top, y)
                right = maxi(right, x)
                bottom = maxi(bottom, y)
    return Rect2(left, top, right - left + 1, bottom - top + 1)


func measure(rect: TextureRect) -> Rect2:
    var source := rect.texture.get_size()
    var actual := bounds(rect.texture)
    var ratio := minf(rect.size.x / source.x, rect.size.y / source.y)
    var origin := rect.position + 0.5 * (rect.size - ratio * source)
    return Rect2(origin + ratio * actual.position, ratio * actual.size)


func sample(section: Control, index: int, row: int, name: String, card := false) -> void:
    var clip := Control.new()
    clip.clip_contents = true
    clip.position = Vector2(index * 198 + 8, row * 221 + 5)
    clip.size = Vector2(193, 186)
    board.add_child(clip)
    var copy := section.duplicate() as Control
    clip.add_child(copy)
    copy.position = Vector2(-1, 63) if not card else Vector2(0, -53)
    copy.scale = Vector2.ONE * (0.66 if not card else 0.7)
    copy.modulate = Color.WHITE
    var title := Label.new()
    title.theme = hud.screen.theme
    title.add_theme_font_size_override("font_size", 16)
    title.text = name
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.position = clip.position + Vector2(0, 187)
    title.size = Vector2(193, 28)
    board.add_child(title)


func check_expressions() -> void:
    var face: TextureRect = hud.get_node("Screen/Talk/Detective")
    var seen := {}
    var script_lines := PackedStringArray()
    for i in 9:
        script_lines.append("탐정@%d|..." % (i+1))
    hud.apply_growth(null)
    hud.say("\n".join(script_lines))
    for i in 9:
        if i: check(hud.advance(), "Expression advance")
        check(face.visible and hud._expression == i+1 and not seen.has(face.texture), "Distinct expression " + str(i+1))
        seen[face.texture] = true
        var area := measure(face)
        check(absf(area.end.y - 177.0) < 1.0 and absf(area.size.y - 259.0) <= 2, "Atlas baseline " + str(i+1))
        check(area.position.x > 0 and area.end.x < 290, "Atlas overflow")
        check(hud.talk.get_node("Speaker").text == "노라" and hud.talk.get_node("Body").get_parsed_text() == "...", "Hidden direction")
        var pose := face.texture as AtlasTexture
        var crop: Vector4 = face.material.get_shader_parameter("crop")
        check(crop.is_equal_approx(Vector4(pose.region.position.x,pose.region.position.y,418,pose.region.size.y) / 1254.0), "Paper edge crosses poses")
        if i:
            check(face.modulate.a == 1 and face.scale == Vector2.ONE, "No fade or resize inside a turn")
    var draft := preload("res://growth/state.gd").new()
    hud.apply_growth(draft)
    hud.say(script_lines[7])
    check(not face.visible, "Prologue loss")
    draft.unlock_old(["UI_GUIDE"])
    hud.apply_growth(draft)
    check(face.visible and face.texture == hud.expressions[0] and not face.material.get_shader_parameter("painted"), "Basic pencil")
    draft.earn(0, draft.levels[5])
    hud.apply_growth(draft)
    check(face.texture == hud.expressions[7], "Level restores fine expressions")
    hud.say("탐정|...\n부엉이|...\n탐정@5|...")
    check(face.texture == hud.expressions[0], "Untagged fallback")
    hud.advance()
    check(not face.visible and hud.talk.get_node("Owl").visible, "Owl answers")
    hud.advance()
    check(face.visible and face.texture == hud.expressions[4] and not hud.talk.get_node("Owl").visible, "Reaction")
    hud.clear()
    check(is_zero_approx(face.rotation) and face.scale == Vector2.ONE, "Interrupted pose returned to baseline")


func check_otto() -> void:
    var actor = hud.talk.get_node("Owl")
    var idle := preload("res://art/dialogue/otto.tres")
    var draft := preload("res://growth/state.gd").new()
    draft.owned = {"MOV_BASE":true, "UI_GUIDE":true, "GFX_01":true, "GFX_03":true}
    var ink: int = hud._stickers.size()
    for stage in 5:
        if stage > 0:
            draft.unlock_old(["ANI_0" + str([0,1,2,3,5][stage])])
        hud.apply_growth(draft)
        hud.say("부엉이|...\n탐정|...")
        check(actor.is_processing() == (stage != 0), "Otto motion follows the film restoration")
        var seen := {}
        for i in 28:
            if actor.is_processing():
                actor._process(1.0 / actor.fps)
            if stage == 4:
                var area := measure(actor)
                check(area.size.y >= 170 and area.size.y < 200 and area.end.x < 285, "Steady owl size")
            var cut: Rect2 = actor.texture.region
            var crop: Vector4 = actor.material.get_shader_parameter("crop")
            check(crop.is_equal_approx(Vector4(cut.position.x,cut.position.y,460,340)
                    / Vector4(3220,1360,3220,1360)), "Owl silhouette follows the cel")
            check(idle.region.position == Vector2.ZERO, "Private playhead")
            seen[actor.frame] = true
        check(seen.size() == [1,4,7,14,28][stage], "Distinct exposures at stage %d · %d" % [stage, seen.size()])
        if actor.is_processing():
            actor._process(0.4)
        check(not actor.is_processing() and actor.frame == 0, "Owl held")
        hud.advance()
        check(not actor.is_processing() and not actor.visible, "Detective takes over")
    var old := preload("res://growth/state.gd").new()
    old.unlock_old(["MOV_BASE", "GFX_03"])
    hud.apply_growth(old)
    hud.say("부엉이|...")
    check(actor.is_processing() and actor._stride == 1, "Legacy save keeps the full take")
    for turn in 5:
        hud.say("부엉이|...")
        actor._process(0.56)
        check(actor.frame > 0, "Answer blink")
        hud.clear()
        check(not actor.is_processing() and actor.frame == 0, "Skip resets Otto")
    check(hud._stickers.size() == ink, "No growing material list during the film")


func timed_expressions() -> void:
    var script := preload("res://case/dialogue.tscn").instantiate()
    var face := hud.get_node("Screen/Talk/Detective") as TextureRect
    var timer: Timer = hud.get_node("ExpressionCue")
    hud.apply_growth(null)
    hud.say(script.opening)
    check(face.texture == hud.expressions[0] and not timer.is_stopped(), "Opening begins with calm pose")
    var text: String = hud.talk.get_node("Body").get_parsed_text()
    await create_timer(0.71).timeout
    check(face.texture == hud.expressions[2] and timer.is_stopped(), "Second beat is skeptical")
    check(text == hud.talk.get_node("Body").get_parsed_text(), "Keep typesetting fixed")
    hud.say(script.opening)
    hud.advance()
    check(timer.is_stopped(), "Cancel on fast forward")
    await create_timer(0.73).timeout
    check(face.texture == hud.expressions[1], "No previous timer firing late")
    hud.say(script.opening)
    hud.clear()
    check(timer.is_stopped() and not hud.talk.visible, "Stop on dismissal")
    hud.apply_growth(preload("res://growth/state.gd").new())
    hud.say(script.opening)
    check(timer.is_stopped() and not face.visible, "No post-theft animation")
    hud.clear()
    script.free()


func print_cast(directory:String) -> void:
    hud.apply_growth(null)
    var page:=Control.new()
    root.add_child(page)
    var backing:=ColorRect.new()
    backing.size=Vector2(1600,900)
    backing.color=Color("193746")
    page.add_child(backing)
    for i in 27:
        var shot:TextureRect
        if i<9:
            hud.say("탐정@%d|..."%(i+1))
            shot=hud.talk.get_node("Detective")
        else:
            hud.say(hud.FACES.keys()[(i-9)/3]+"@%d|..."%(i%3+1))
            shot=hud.talk.get_node("Guest")
        var sample:=shot.duplicate() as TextureRect
        sample.position=Vector2(14+176*(i%9),74+277*(i/9))
        sample.pivot_offset=Vector2.ZERO
        sample.rotation=0.
        sample.scale=Vector2(.60,.60)
        sample.modulate=Color.WHITE
        page.add_child(sample)
        var tag:=Label.new()
        tag.position=Vector2(-1+(i%9)*176,246+277*(i/9))
        tag.size=Vector2(191,32)
        tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
        tag.theme=hud.screen.theme
        tag.add_theme_font_size_override("font_size",20)
        tag.text=shot.texture.resource_name
        page.add_child(tag)
    hud.hide()
    await RenderingServer.frame_post_draw
    check(root.get_texture().get_image().save_png(directory.path_join("cast_cels.png"))==OK,"Contact sheet")
    page.queue_free()


func run() -> void:
    root.add_child(hud)
    root.add_child(board)
    check_expressions()
    check_otto()
    await timed_expressions()
    state.unlock_old(["UI_GUIDE"])
    var names: Array = ["탐정", "부엉이"] + hud.FACES.keys()
    var measured := {}
    var materials := []
    check(names.size() == 8, "Speaker count")
    for mode in 2:
        if mode:
            state.unlock_old(["GFX_03"])
        hud.apply_growth(state)
        for i in names.size():
            var who: String = names[i]
            var pose := "표정" if mode else "기본"
            hud.say(who + "|...")
            var slot: TextureRect = hud.get_node("Screen/Talk/Detective" if i == 0 else "Screen/Talk/Owl")
            if i >= 2:
                slot = hud.get_node("Screen/Talk/Guest")
            check(slot.visible, "Hidden " + who)
            var area := measure(slot)
            sample(hud.talk, i, mode * 2, who + " · " + pose)
            check(area.position.x >= 0 and area.end.x < 290, "Speaker overlap " + who)
            if i == 1:
                check(area.size.y >= 170 and area.size.y < 200, "Owl size")
                continue
            check(absf(area.end.y - 177.0) < 1.0, "Baseline " + who)
            check(absf(area.size.y - 260.0) < 8, "Portrait scale " + who)
            if mode == 0:
                measured[who] = area.size.y
            else:
                check(absf(measured[who] - area.size.y) < 7, "Pose scale " + who)
            if i == 0:
                continue
            check(slot.texture == hud.FACES[who][mode], "Pose " + who)
            if slot.texture in hud.wide_poses:
                check(not slot.material in materials, "Shared pose crop")
                materials.append(slot.material)
            hud.panel("심문", who, "...", "E", hud.FACES[who][mode])
            var icon := hud.card.get_node("Item") as TextureRect
            var inset := measure(icon)
            sample(hud.card, i, mode * 2 + 1, who + " · 심문 " + pose, true)
            check(hud.card.get_node("PortraitBase").visible, "Missing base")
            check(inset.position.x >= 44 and inset.end.x <= 254, "Item overlap " + who)
            check(absf(inset.size.y - 184.0) < 5 and absf(inset.end.y - 291.0) < 1.0, "Interview framing " + who)
            if "metrics" in OS.get_cmdline_user_args():
                print(who, " ", pose, " | ", area, " | ", inset)
    for who in hud.FACES:
        var pictures: Array=hud.FACES[who]
        check(pictures.size()==3,"three attitudes "+who)
        var guest:=hud.talk.get_node("Guest") as TextureRect
        var neutral := preload("res://growth/state.gd").new()
        neutral.unlock_old(["UI_GUIDE"])
        hud.apply_growth(neutral)
        hud.say(who+"@3|...")
        check(guest.texture==pictures[0],"lost detail "+who)
        hud.apply_growth(state)
        for n in 3:
            hud.say(who+"@%d|..."%(n+1))
            var area:=measure(guest)
            check(guest.texture==pictures[n] and pictures.count(pictures[n])==1,"coded attitude "+who)
            check(absf(area.end.y-177)<1 and absf(measured[who]-area.size.y)<5,"scale "+who)
            check(guest.material!=hud.talk.get_node("Detective").material,"own print "+who)
            check(guest.material.get_shader_parameter("crop").z<.4,"clip adjacent cells")
    var first:String="클라라@1>2/580|..."
    hud.say(first+"\n클라라@3|...")
    var portrait:=hud.talk.get_node("Guest") as TextureRect
    check(portrait.texture==hud.FACES["클라라"][0],"Clara greets")
    await create_timer(.66).timeout
    check(portrait.texture==hud.FACES["클라라"][1] and hud._spoken=="...","Clara forgets")
    hud.say(first+"\n클라라@3|...")
    hud.advance()
    await create_timer(.66).timeout
    check(portrait.texture==hud.FACES["클라라"][2],"cue cancelled")
    hud.say("!토비@1|...")
    check(hud._lie and hud.talk.get_node("Speaker").text=="토비","testimony still recognized")
    hud.imprint.bind(null,"탐정@1|...\n!토비@1>3/700|...")
    check(hud.imprint._key=="read_"+"탐정@1|...\n!토비|...".md5_text(),"old read markers")
    var speech := "그 기사 제 이름으로 나갔죠? 제발 믿지 마요. 내가 쓴 게 아니에요."
    hud.say("레오|" + speech)
    var balanced: String = hud.talk.get_node("Body").get_parsed_text()
    check(balanced.replace("\n", " ") == speech, "Dialogue changed")
    check(balanced.get_slice("\n", balanced.count("\n")).length() > 5, "Orphan syllable")
    hud.apply_growth(preload("res://growth/state.gd").new())
    hud.say("토비|...")
    check(not hud.get_node("Screen/Talk/Guest").visible, "No portraits after censorship")
    hud.apply_growth(state)
    hud.panel("단서 가방", "붉은 송장", "...", "Tab", preload("res://art/slices/letter.tres"))
    check(not hud.card.get_node("PortraitBase").visible, "Evidence presentation")
    hud.hide()
    if DisplayServer.get_name() != "headless" and "capture" in OS.get_cmdline_user_args():
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("user://portraits_after.png")
    for arg in OS.get_cmdline_user_args():
        if DisplayServer.get_name()!="headless" and arg.begins_with("--capture-dir="):
            board.hide()
            await print_cast(arg.trim_prefix("--capture-dir="))
    if not errors:
        print("PASS dialogue and interview portraits, 6 guests x 3 poses, 9 detective expressions, owl, censorship")
    quit(errors)
