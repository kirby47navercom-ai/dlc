extends SceneTree
## 정답 연출의 시간, 복원 단계, 대사 보전, 드로잉의 정렬과 마스크를 확인한다.
const HUD = preload("res://interface/hud.tscn")
const State = preload("res://growth/state.gd")
const Lines = preload("res://case/dialogue.tscn")
var live := DisplayServer.get_name() != "headless"
var capture := ""
var failures := 0
var checked := 0
var background: Image
var hud
var cut


func _initialize() -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture-dir="):
            capture = arg.trim_prefix("--capture-dir=")
    run.call_deferred()


func check(ok: bool, note: String) -> void:
    if not ok:
        printerr("FAIL ",note)
        failures += 1


func picture(label: String) -> Image:
    if not live:
        return null
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    check(image.get_size() == Vector2i(1600,900),"native film size")
    if not capture.is_empty():
        var path := capture.path_join("insight_" + label)
        check(image.save_png(path + ".png") == OK,"capture " + label)
        var small := image.duplicate() as Image
        small.resize(960,540,Image.INTERPOLATE_LANCZOS)
        check(small.save_jpg(path + ".jpg",0.96) == OK,"proof " + label)
    # Compare complete rows outside the diagonal, including the entering and leaving frames.
    var before := background.get_data()
    var after := image.get_data()
    var stride := before.size() / 900
    var bpp := stride / 1600
    var unchanged := true
    for y in 900:
        var left := clampi(floori(800.0 + (450.0 - y - 154.0) / 0.144),0,1600)
        var right := clampi(ceili(800.0 + (450.0 - y + 154.0) / 0.144),0,1600)
        var offset := y * stride
        var a := offset + left * bpp
        var b := offset + right * bpp
        if before.slice(offset,a) != after.slice(offset,a) or before.slice(b,offset+stride) != after.slice(b,offset+stride):
            unchanged = false
            break
    check(unchanged,"no darkening or overlay outside the slit " + label)
    checked += 1
    return image


# Only count strongly inked strokes inside the paper margin.
func impression(shot: Image, point: Vector2i) -> int:
    var dots := 0
    for y in range(point.y-70,point.y+70,2):
        for x in range(point.x-125,point.x+125,2):
            var c := shot.get_pixel(x,y)
            if c.r < 0.17 and c.g < 0.19 and c.b < 0.29:
                dots += 1
    return dots


func iris(image: Image, origin: Vector2i) -> int:
    var ruby := 0
    for y in range(origin.y-44,origin.y+44,2):
        for x in range(origin.x-40,origin.x+40,2):
            var c := image.get_pixel(x,y)
            # The new irises are vermilion. Require red to dominate both other channels.
            if c.r - maxf(c.g, c.b) > 0.35 and c.r > 0.56:
                ruby += 1
    return ruby


func sample(at: float, label: String) -> Image:
    cut._step(at)
    return await picture(label)


func run() -> void:
    if live:
        var station := TextureRect.new()
        station.texture = preload("res://art/city/view1.png")
        station.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        station.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
        station.size = Vector2(1600,900)
        root.add_child(station)
        await RenderingServer.frame_post_draw
        background = root.get_texture().get_image()
    hud = HUD.instantiate()
    root.add_child(hud)
    cut = hud.insight
    var text := Lines.instantiate()
    var state := State.new()
    var line: String = text.opening
    var first := line.get_slice("\n",0).get_slice("|",1)
    var second := line.get_slice("\n",1).get_slice("|",1)
    text.free()
    hud.apply_growth(state)
    hud.say(line,false,true)
    check(not cut.visible and hud._spoken == first,"no film before the evidence wheel")
    state.owned["MOV_BASE"] = true
    state.owned["UI_RING"] = true
    for tier in 5:
        if tier:
            state.owned["ANI_%02d" % (tier if tier < 4 else 5)] = true
            state.owned["GFX_%02d" % tier] = true
        if tier == 4:
            for n in range(5,8):
                state.owned["GFX_%02d" % n] = true
        hud.apply_growth(state)
        for n in 4:
            var art := hud.ring.get_node("Slot%d/Icon" % n) as TextureRect
            check(art.material.get_shader_parameter("painted") == (tier > 0),"evidence pigment %d/%d" % [tier,n])
        hud.say(line,false,true)
        cut.set_process(false)
        check(cut.visible and not hud.talk.visible,"line withheld")
        check(hud.get_node("ExpressionCue").is_stopped(),"reaction held")
        var poses := {}
        for t in 101:
            cut._step(t/100.0)
            poses[cut._pose] = true
        check(poses.size() == [1,6,10,15,24][tier],"drawing cadence %d" % tier)
        check(cut.material.get_shader_parameter("detail") == (tier >= 3),"print detail unlocked")
        check(cut.material.get_shader_parameter("pixel") == state.pixels(),"matches field quality")
        for plate in ["Hae","Gyeol"]:
            var glyph: Texture2D = cut.get_node(plate).material.get_shader_parameter("lettering")
            var drawing: String = plate.to_lower()
            if cut.tr("해결") != "해결":
                drawing = "case" if plate == "Hae" else "solved"
            check(glyph.resource_path.get_file() == drawing+".svg",plate+" has its own drawing")
        check(cut.get_node("Hae").material != cut.get_node("Gyeol").material,"independent timing")
        check(cut.get_node("Hae").get_child_count() == 0 and cut.get_node("Gyeol").get_child_count() == 0,"original letter artwork")
        check(not cut.find_children("*","Label").size(),"no verdict label or plaque")
        check(cut.get_node("LeftKnock").stream != cut.get_node("RightLock").stream,"distinct press sounds")
        var gap: float = cut._length * (cut._beats.y - cut._beats.x)
        check(gap >= 0.15 and gap <= 0.23,"two beats, no long pause")
        cut._step(cut._beats.x + 0.01)
        check(cut.get_node("Hae").visible and not cut.get_node("Gyeol").visible,"first impression only")
        cut._step(cut._beats.y + 0.01)
        check(cut.get_node("Hae").visible and cut.get_node("Gyeol").visible,"two impressions")
        if tier == 0:
            await sample(0.30,"paper_left")
            await sample(0.66,"draft")
        if tier == 1:
            await sample(0.65,"wash")
        if tier == 4:
            await sample(0.15,"entry")
            var blink := await sample(0.19,"blink")
            check(not cut.get_node("Hae").visible and not cut.get_node("Gyeol").visible,"impact after blink")
            await sample(cut.left_at,"knock")
            check(cut._pose == cut.opening_pose,"eyes start opening at the first impression")
            var first_ink := await sample(0.38,"left")
            check(cut.get_node("Hae").visible and not cut.get_node("Gyeol").visible,"unprinted right side")
            await sample(cut.right_at,"lock")
            check(cut._pose == cut.key_pose,"full gaze on the second impression")
            var open := await sample(cut.right_at + 0.018,"eyes")
            var settled := await sample(0.689,"settled")
            await sample(0.81,"lift")
            await sample(0.90,"exit")
            if live:
                for focus in [Vector2i(625,480),Vector2i(975,430)]:
                    var awake := iris(open,focus)
                    var closed := iris(blink,focus)
                    check(awake > 120 and closed < awake/2.0,"iris opens at %s, %d vs %d" % [focus,awake,closed])
                var left := Vector2i(291,523)
                var right := Vector2i(1309,377)
                var a := impression(first_ink,left)
                var b := impression(first_ink,right)
                var c := impression(settled,left)
                var d := impression(settled,right)
                check(a > 1300 and b < 250,"only left ink on first knock %d/%d" % [a,b])
                check(c > 1300 and d > 1300,"two individual impressions %d/%d" % [c,d])
                check(open.get_pixel(655,470).r > 0.94,"reflection on the eye")
        cut._process(cut._length * (cut._beats.x+0.008))
        check(cut._played == 1,"first knock once")
        cut._process(0.015)
        check(cut._played == 1,"no repeated knock")
        cut._process(gap)
        check(cut._played == 3,"second lock once")
        check(hud.advance(),"skip accepted")
        check(not cut.get_node("LeftKnock").playing and not cut.get_node("RightLock").playing,"skip stops both hits")
        check(not cut.visible and hud.talk.visible and hud._spoken == first,"skip keeps first reply")
        check(hud.advance() and hud._spoken == second,"one reply per input")
    hud.say(line,false,true)
    cut._process(cut._length * (cut.left_at+0.01))
    check(cut._played == 1 and hud.advance(),"dismiss between impressions")
    check(not cut.get_node("RightLock").playing and hud._spoken == first,"no ghost impact or lost line")
    hud.say(line,false,true)
    hud.hint(first,1.8)
    check(not hud._timer.is_running(),"bonus notice waits for cut")
    var started := false
    for i in 300:
        await process_frame
        if not cut.visible:
            started = true
            break
    check(started and hud._spoken == first and hud._timer.is_running(),"automatic first reply and reward")
    check(not cut.is_processing(),"idle film is stopped")
    hud.say(line,false,true)
    hud.clear()
    check(not cut.visible and not cut.is_processing() and not hud.talk.visible,"interrupt by mode change")
    hud.say(line)
    check(not cut.visible and hud._spoken == first,"no cut on regular dialogue")
    hud.queue_free()
    var until := Time.get_ticks_msec() + 170
    while Time.get_ticks_msec() < until:
        OS.delay_msec(2)
        await process_frame
    print("Deduction cut, 5 motion levels, ",checked," rendered frames, ",failures," failures")
    quit(int(failures > 0))
