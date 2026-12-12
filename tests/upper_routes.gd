extends "res://tests/city_platforms.gd"
## 한 지점도 영웅 좌표를 쓰지 않는다. 출발점부터 키 입력으로 직접 올라간다.
var visited := 0
var lowest_headroom := 9999.0
var live := DisplayServer.get_name() != "headless"
var rendered := 0


func pause(n: int) -> void:
    for i in n:
        await physics_frame


func capture(id: String) -> void:
    if not live:
        return
    await RenderingServer.frame_post_draw
    var dest := OS.get_environment("DLC_ARTIFACTS")
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture-dir="):
            dest = arg.trim_prefix("--capture-dir=")
    if dest.is_empty():
        dest = "user://"
    check(root.get_texture().get_image().save_png(dest.path_join("route_" + id + ".png")) == OK,"capture")
    rendered += 1


func walk_to(x: float) -> void:
    if absf(hero.position.x-x)<9:
        return
    var direction := KEY_D if x>hero.position.x else KEY_A
    var dx := signf(x-hero.position.x)
    key(direction,true)
    if absf(x-hero.position.x)>450:
        key(KEY_SHIFT,true)
    for i in 1350:
        if i>2 and not Input.is_key_pressed(direction) and not Input.is_physical_key_pressed(direction):
            if not Input.is_action_pressed("left" if direction == KEY_A else "right"):
                print("Restoring held key after focus change at ",hero.position)
                key(direction,true)
        if (x-hero.position.x)*dx<9:
            break
        await physics_frame
    key(KEY_SHIFT,false)
    key(direction,false)
    await pause(3)
    check(absf(hero.position.x-x)<17,"walk to %.0f" % x)


func leap_to(target: Node2D, air := false, jet := false, glide := false, owl := false) -> void:
    var pos := target.global_position
    var label := String(target.name)
    for i in 18:
        if hero._landing<=0.0:
            break
        await physics_frame
    key(KEY_S,true)
    await pause(24)
    var move := signf(pos.x-hero.position.x)
    var side := KEY_A if move<0 else KEY_D
    var start := hero.position
    var shift := absf(pos.x-hero.position.x)>614
    key(KEY_SPACE,true)
    await physics_frame
    key(KEY_S,false)
    key(KEY_SPACE,false)
    if shift:
        key(KEY_SHIFT,true)
    var stage := 0
    var held := false
    var action := 0
    var flipped := false
    for i in 740:
        if i<2 and hero.is_on_floor():
            await physics_frame
            continue
        var dx := (pos.x-hero.position.x)*move
        if (dx>12) != held:
            held = not held
            key(side,held)
        if shift and dx < 240:
            key(KEY_SHIFT,false)
            shift = false
        var y := hero.get_global_transform_with_canvas().origin.y
        lowest_headroom = minf(lowest_headroom,y)
        action = maxi(0,action-1)
        if action == 1:
            if stage == 1 and not glide:
                key(KEY_SPACE,false)
            if stage == 2:
                key(KEY_SHIFT,false)
                key(KEY_W,false)
            if stage == 3:
                key(KEY_F,false)
                key(KEY_W,false)
        if air and i>3 and stage==0 and hero.velocity.y>=-48:
            key(KEY_SPACE,true)
            stage = 1
            action = 4
        elif jet and action==0 and stage==1 and hero.velocity.y>=-46:
            key(KEY_W,true)
            key(KEY_SHIFT,true)
            stage = 2
            action = 4
        elif owl and action==0 and stage==2 and hero.velocity.y>=-46:
            key(KEY_W,true)
            key(KEY_F,true)
            stage = 3
            action = 4
        if "layer" in target and target.layer!=0 and not flipped and not target.available and not hero.is_on_floor() and i>3:
            key(KEY_T,true)
            key(KEY_T,false)
            flipped = true
        if i==22 and label in ["Mirror","Manuscript"]:
            await capture(label+"_jump")
        if i==129 and label in ["Mirror","Manuscript","Finial"]:
            await capture(label+"_air")
        await physics_frame
        if hero.is_on_floor():
            break
    for k in [KEY_SHIFT,KEY_SPACE,KEY_W,KEY_F,side]:
        key(k,false)
    await pause(3)
    if hero.is_on_floor() and absf(pos.y-hero.position.y)<1.5 and absf(pos.x-hero.position.x)<300:
        await walk_to(pos.x)
    check(hero.is_on_floor() and absf(pos.y-hero.position.y)<1.5 and absf(pos.x-hero.position.x)<172,
            "leap %s from %s to %s stage %d" % [label,start,pos,stage])


func jump(id: String, air := false, jet := false, glide := false, owl := false) -> void:
    await leap_to(game.roofs.get_node("Decks/"+id),air,jet,glide,owl)


func current(id: String) -> void:
    var vent: Node2D = game.roofs.get_node("Steam/Stack")
    var pos: Vector2 = game.roofs.get_node("Decks/"+id).global_position
    await walk_to(vent.position.x)
    key(KEY_W,true)
    for i in 181:
        if i == 38 and id == "Chimney":
            await capture("updraft")
        if hero.position.y < pos.y-22:
            break
        await physics_frame
    check(hero.position.y<pos.y,"steam height "+id)
    key(KEY_W,false)
    var side := KEY_D if pos.x>hero.position.x else KEY_A
    var sign_x := signf(pos.x-hero.position.x)
    key(side,true)
    for i in 90:
        if hero.is_on_floor():
            break
        if (pos.x-hero.position.x)*sign_x<8.0:
            key(side,false)
        await physics_frame
    key(side,false)
    check(hero.is_on_floor() and absf(hero.position.y-pos.y)<1.5,"steam arrival "+id)
    await walk_to(pos.x)


func wire(id: String) -> void:
    var target: Node2D = game.roofs.get_node("Decks/"+id)
    await walk_to(target.position.x)
    await tap(KEY_F)
    await pause(45)
    check(absf(hero.position.y-target.position.y)<2 and hero.is_on_floor(),"wire to "+id)


func pick(id: String) -> void:
    var clipping: Node = game.roofs.nearby(hero)
    check(clipping and clipping.id==id,"near "+id)
    if not clipping:
        return
    await pause(7)
    if id in ["time","cart","wall","punch","diary","spare"]:
        await capture(id)
    await tap(KEY_E)
    check(game.state.research.records.has(id) and not game.state.research.proved(id),"record "+id)
    for i in 24:
        if game.mode == game.Mode.FIELD:
            break
        await tap(KEY_E)
    check(game.mode == game.Mode.FIELD,"finish "+id)
    visited += 1
    print("Reached rooftop ",id, " ", hero.position)


func run() -> void:
    game = Campaign.instantiate()
    game.save_path = file
    root.add_child(game)
    hero = game.hero
    game.record.level = 6
    for z in 7:
        for event in ["visited","npc","a","b","asked"]:
            game.record.mark("%d:%s" % [z,event])
    var data = game.state
    data.earn(400,2000)
    data.unlock_old(["MOV_BASE","GFX_01","GFX_02","GFX_03","ANI_01","ANI_02","UI_GUIDE"])
    data.research.prove("weight")
    await enter(1)
    await walk_to(3730)
    await jump("ClockStep")
    await jump("Clock")
    await pick("time")
    data.research.prove("rails")
    game.apply_growth()
    await jump("Signal",true)
    await pick("pause")

    data.unlock_old(["MOV_AGILE","MOV_DASH","ANI_03","GFX_04"])
    await enter(2)
    await walk_to(3500)
    # 'Step'은 원래 주조소 거리의 발판이다.
    await leap_to(game.street.get_node("Paths/Step"))
    await jump("Sluice",true)
    await pick("mold")
    data.research.prove("cool")
    game.apply_growth()
    await walk_to(4100)
    await pause(48)
    await current("Chimney")
    await pick("ticket")
    await enter(1)
    await current("Freight")
    await pick("cart")

    data.unlock_old(["ANI_04","GFX_05"])
    data.research.prove("glass")
    await enter(3)
    await current("Lantern")
    await jump("Mirror",true,false,true)
    await pick("wall")
    await enter(3)
    await current("Lantern")
    await jump("Loft",true,false,true)
    await pick("cups")

    data.unlock_old(["MOV_WIRE","GFX_06","ANI_05"])
    await enter(4)
    await wire("Hanger")
    await jump("Manuscript",true,false,true)
    await pick("draft")
    data.research.prove("roller")
    game.apply_growth()
    await jump("Type",true,true)
    await pick("edit")
    await enter(0)
    await walk_to(868)
    await leap_to(game.street.get_node("Paths/Awning"))
    await walk_to(868)
    await jump("PunchLoft",true,true)
    await pick("punch")

    data.unlock_old(["SYS_REVERT","GFX_07","ANI_06"])
    await enter(5)
    await walk_to(3480)
    await tap(KEY_E)
    await pause(2)
    check(game.pixel,"start bridge")
    await leap_to(game.street.get_node("Paths/Lost2"),true)
    await jump("Sluice",true,true)
    await pick("boots")
    data.research.prove("bridge")
    game.apply_growth()
    await jump("Slip",true,false,true)
    await jump("Shaft",true)
    await jump("Log",true)
    await pick("diary")

    data.unlock_old(["MOV_FLOW","ECO_ARCHIVE"])
    data.research.prove("wing")
    await enter(6)
    await walk_to(3580)
    await jump("Tint")
    await jump("Beam",true)
    await jump("Aurora",true)
    await jump("Dome",true)
    await pick("sun")
    await enter(4)
    await walk_to(7060)
    await jump("Blank",true)
    await jump("Press",true)
    await jump("Attic",true)
    await jump("Ballot",true)
    await pick("consent")
    await enter(6)
    await wire("Winch")
    await jump("Finial",true,true,false,true)
    await pick("spare")
    if live:
        check(rendered == 12, "screenshot count %d" % rendered)
    check(visited==15,"all sites")
    check(lowest_headroom>275,"upper jump clearance %.0f" % lowest_headroom)
    print("PASS 15 upper records, 7 streets, %d screenshots. Minimum height %.1f" % [rendered,lowest_headroom])
    game.music.stop_all()
    game.queue_free()
    var until := Time.get_ticks_msec() + 250
    while Time.get_ticks_msec() < until:
        OS.delay_msec(2)
        await process_frame
    quit()
