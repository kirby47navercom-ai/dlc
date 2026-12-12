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


func iris(image: Image, origin: Vector2i) -> int:
    var ruby := 0
    for y in range(origin.y-44,origin.y+44,2):
        for x in range(origin.x-40,origin.x+40,2):
            var c := image.get_pixel(x,y)
            if c.r - c.g > 0.35 and c.b > c.g and c.r > 0.56:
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
        hud.say(line,false,true)
        cut.set_process(false)
        check(cut.visible and not hud.talk.visible,"line withheld")
        check(hud.get_node("ExpressionCue").is_stopped(),"reaction held")
        var poses := {}
        for t in 101:
            cut._step(t/100.0)
            poses[cut._pose] = true
        check(poses.size() == [1,6,10,15,24][tier],"drawing cadence %d" % tier)
        check(cut.material.get_shader_parameter("streaks") == (tier >= 3),"speed lines unlocked")
        check(cut.material.get_shader_parameter("pixel") == state.pixels(),"matches field quality")
        if tier == 0:
            await sample(0.47,"draft")
        if tier == 1:
            await sample(0.47,"wash")
        if tier == 4:
            await sample(0.15,"entry")
            var blink := await sample(0.285,"blink")
            check(cut.get_node("Press").modulate.a == 0.0,"impact after blink")
            var open := await sample(0.47,"eyes")
            check(cut.get_node("Press").modulate.a > 0.98 and cut.get_node("Press/Strike").visible,"mark in sync")
            await sample(0.90,"exit")
            if live:
                for focus in [Vector2i(725,465),Vector2i(1075,418)]:
                    var awake := iris(open,focus)
                    var closed := iris(blink,focus)
                    check(awake > 120 and closed < awake/2.0,"iris opens at %s, %d vs %d" % [focus,awake,closed])
                check(open.get_pixel(1538,300).b > 0.38,"speed streak")
                var red := 0
                for y in range(334,392,2):
                    for x in range(1350,1480,2):
                        var color := open.get_pixel(x,y)
                        if color.r - color.g > 0.31:
                            red += 1
                check(red > 480,"vermilion confirmation enters with the gaze")
        check(hud.advance(),"skip accepted")
        check(not cut.visible and hud.talk.visible and hud._spoken == first,"skip keeps first reply")
        check(hud.advance() and hud._spoken == second,"one reply per input")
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
