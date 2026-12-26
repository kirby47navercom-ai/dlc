extends SceneTree
## 수첩 구매와 관계없는 임시 상태에서 현장 재질과 작업대 비교판 일곱 쌍을 실제로 그린다.
const Model = preload("res://growth/state.gd")
const SKY = preload("res://art/city/view1.png")
var shop := preload("res://growth/ui/Workshop.tscn").instantiate()
var failures := 0
var drawn := 0
var path := ""
var state


func _initialize() -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture-dir="):
            path = arg.trim_prefix("--capture-dir=")
    run.call_deferred()


func check(valid: bool, note: String) -> void:
    if not valid:
        failures += 1
        printerr("FAIL ",note)


func frames(count: int) -> void:
    for i in count:
        await process_frame


func press(key: Key) -> void:
    var event := InputEventKey.new()
    event.physical_keycode = key
    event.pressed = true
    shop.handle_key(event)


func capture(note: String, compare: bool, keep := true) -> void:
    if DisplayServer.get_name() == "headless":
        return
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    var window: TextureRect = shop.get_node("Desk/Invest/Choice/Graphics/Window")
    var rect := Rect2i(window.get_global_rect())
    var a := image.get_region(Rect2i(rect.position + Vector2i(56,20),Vector2i(135,116)))
    var b := image.get_region(Rect2i(rect.position + Vector2i(298,20),Vector2i(135,116)))
    var variation := 0.0
    var current := 0.0
    var delta := 0.0
    var base := b.get_pixel(0,0).get_luminance()
    var paper := a.get_pixel(0,0).get_luminance()
    for y in range(0,116,3):
        for x in range(0,135,3):
            var l := a.get_pixel(x,y).get_luminance()
            var r := b.get_pixel(x,y).get_luminance()
            variation = maxf(variation,absf(r-base))
            current = maxf(current,absf(l-paper))
            delta = maxf(delta,absf(l-r))
    check(variation > 0.1,note+" printed instead of blank")
    if compare:
        check(current > 0.1,note+" current side is not blank")
        check(delta > 0.1,note+" distinct exposures")
    if not keep:
        return
    if not path.is_empty():
        check(image.save_png(path.path_join(note+".png")) == OK,note+" PNG")
        check(image.get_region(rect).save_png(path.path_join(note+"_study.png")) == OK,note+" preview")
        image.resize(960,540,Image.INTERPOLATE_LANCZOS)
        check(image.save_jpg(path.path_join(note+".jpg"),0.96) == OK,note+" JPEG")
    drawn += 1


func sample(view: SubViewport) -> Image:
    if DisplayServer.get_name() == "headless":
        return null
    var sheet := view.get_texture().get_image()
    return sheet.get_region(Rect2i(123,7,238,138))


func moved(a: Image, b: Image) -> int:
    var n := 0
    for y in a.get_height():
        for x in a.get_width():
            var p := a.get_pixel(x,y)
            var q := b.get_pixel(x,y)
            n += int(absf(p.r-q.r)+absf(p.g-q.g)+absf(p.b-q.b) > .065)
    return n


func purchase(key: String) -> void:
    check(state.purchase(key),"Purchase "+key)
    shop.refresh("")


func run() -> void:
    root.add_child(shop)
    shop.request_buy.connect(purchase)
    state = Model.new()
    state.earn(100,45)
    shop.open(state,"GFX_01")
    check(not shop.has_node("Desk/Badges"), "opening the workbench does not build the album")
    var desk = shop.get_node("Desk/Invest/Choice")
    var preview = desk.get_node("Graphics")
    var faces = desk.get_node("Faces")
    check(not preview.visible and not preview.has_node("After") and not preview.has_node("Before"),
        "no graphics viewports before desk lens")
    press(KEY_ESCAPE)
    var painted = Model.new()
    painted.earn(100,850)
    painted.unlock_old(["GFX_01"])
    shop.open(painted,"GFX_01")
    await frames(37)
    check(preview.has_node("After") and not preview.has_node("Before"),"owned print uses one viewport")
    await capture("owned",false,false)
    press(KEY_ESCAPE)
    var last = preview.get_node("After")
    var unpainted = Model.new()
    unpainted.earn(100,850)
    for id in ["GFX_03","GFX_04","GFX_06"]:
        shop.open(unpainted,id)
        await frames(37)
        check(preview.get_node("Before/Study/Detective").visible and not faces.get_node("Current").visible,
            id+" uses a field reference without leaking dialogue art")
        await capture(id,true,false)
        press(KEY_ESCAPE)
    var first = preview.get_node("Before")
    # The campaign covers the color-first offer. Buy movement first here
    # so its recommendation never replaces the degree of detail under study.
    check(state.purchase("MOV_BASE"), "movement first keeps the graphics tab open")
    var required := [80,130,220,330,570,700,840]
    for i in 7:
        state.earn(0,required[i]-state.xp)
        if i == 2:
            state.unlock_old(["UI_GUIDE"])
            shop.frame_field(SKY,Color("5e91c1"),Color("ffdb9b"),{"1:npc":true},false)
        var key := "GFX_0"+str(i+1)
        shop.open(state,key)
        await frames(37)
        var a = first.get_node("Study")
        var b = last.get_node("Study")
        check(preview.visible and preview.is_processing(),key+" active")
        check(first.render_target_update_mode != SubViewport.UPDATE_ALWAYS,key+" static print")
        check(last.render_target_update_mode == SubViewport.UPDATE_ALWAYS,key+" animated proof")
        check(a.grade == i and b.grade == i+1,key+" different grades")
        check(a.get_node("Street").texture == b.get_node("Street").texture,key+" same district")
        if i >= 2:
            check(b.get_node("Street").texture == SKY,key+" current district")
        check(b.get_node("Detective").texture == a.get_node("Detective").texture,key+" same source drawing")
        check(a.get_node("Detective").scale == b.get_node("Detective").scale,key+" scale")
        check(not a.get_node("Steam").emitting and b.get_node("Steam").emitting == (i==1), key+" steam")
        check(faces.visible == (i==2),key+" cast")
        check(not a.get_node("Towpath").visible and b.get_node("Towpath").visible == (i==3),key+" train")
        check(not a.get_node("Petals").emitting and b.get_node("Petals").emitting == (i==5),key+" petals")
        if i == 5:
            check(b.get_node("Petals").texture == b.paper,"station prints loose paper instead of flowers")
        check(not a.coat.get_shader_parameter("rim") and b.coat.get_shader_parameter("rim") == (i==6),key+" rim")
        await capture("pair"+str(i+1),true)
        var start: Vector2 = b.get_node("Towpath/Train").position
        var starting := sample(last)
        await frames(14)
        if starting and i in [1,3,4,5]:
            await RenderingServer.frame_post_draw
            var n := moved(starting,sample(last))
            print(key," active pixels ",n)
            check(n>15,key+" live animation")
        if i == 3: check(b.get_node("Towpath/Train").position.x > start.x,"moving train")
        if i == 4: check(not is_zero_approx(b.coat.get_shader_parameter("swing")),"sway")
        press(KEY_E)
        # The paper lifts for Otto's reply. An isolated workshop has no
        # street behind it, so only sample the restored print once it settles.
        var exposed := false
        for frame in 360:
            await process_frame
            if not exposed and shop.get_node("Banner").visible and shop.get_node("Desk").modulate.a < 0.02:
                exposed = true
                check(last.render_target_update_mode != SubViewport.UPDATE_ALWAYS, key+" hidden print rests")
                check(is_zero_approx(preview.sheet.get_shader_parameter("spread")), key+" wait for paper")
                if i == 4:
                    press(KEY_E) # Even a skipped reply must start the print.
            if exposed and not shop.get_node("Banner").visible:
                break
        check(exposed and not shop.get_node("Banner").visible, key+" field reveal completes")
        check(shop.get_node("Desk").modulate.a > 0.99 and preview.is_visible_in_tree(), key+" return to the print")
        await frames(32 if i == 4 else 2)
        check(last.render_target_update_mode == SubViewport.UPDATE_ALWAYS,key+" live restored print")
        check(is_equal_approx(preview.sheet.get_shader_parameter("spread"),1.0),key+" ink catches up")
        if i == 3:
            var engine: float = b.get_node("Towpath/Train").position.x
            check(engine > 120 and engine < 364,"train passes across the visible paper")
        check(state.has(key) and first.render_target_update_mode == SubViewport.UPDATE_DISABLED,key+" purchase")
        check(not desk.get_node("Divider").visible and not desk.get_node("Comparison").visible,key+" one print")
        if i == 2: check(faces.get_node("Single").is_visible_in_tree(),"Portrait stays after purchase")
        await capture("bought"+str(i+1),false)
        press(KEY_B)
        check(not preview.is_processing() and not faces.is_processing(),key+" album stops film")
        press(KEY_B)
        press(KEY_D)
        check(not preview.visible and not preview.is_processing(),key+" tab stops film")
        press(KEY_ESCAPE)
        check(last.render_target_update_mode == SubViewport.UPDATE_DISABLED,key+" no hidden viewport")
    shop.queue_free()
    await frames(3)
    print("Graphic previews: 7 purchases, %d rendered frames, %d failures" % [drawn,failures])
    quit(1 if failures else 0)
