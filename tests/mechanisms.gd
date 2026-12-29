extends "res://tests/automation.gd"
## 레버와 장갑, 인쇄물, 구역별 장치를 같은 입력으로 검사한다.
const Mouse := preload("res://tests/pointer_input.gd")
var rendered := 0
var contact_frames := 0
var events: Array[String] = []


func picture(label: String) -> void:
    if DisplayServer.get_name() == "headless":
        return
    await snap("gear_" + label)
    rendered += 1


func contact() -> void:
    var grip = game.world.grip
    var valve: Sprite2D = game.world.pressure.valve
    if valve.frame > 0 and grip.visible:
        check(not actor.art.visible and actor.is_on_floor() and actor.global_position.distance_to(grip.global_position) < 1.0, "single grounded actor at handle")
        check(grip.frame == grip.contact_poses[valve.frame], "glove follows knob at %d" % valve.frame)
        contact_frames += 1


func check_visible_drop() -> void:
    var world = game.world
    check(not world.get_node("PneumaticTube/InductionArm/Current").visible, "power cut before the fall")
    check(not world.get_node("Pickups/GateKey").visible, "key stayed inside until impact")
    check(world.tube.position.y < world.tube_rest.position.y - 20.0
            and world.hat.position.y < world.tube.position.y, "the capsule falls first")
    for prop: Sprite2D in [world.tube, world.hat, world.get_node("PneumaticTube/InductionArm/Magnet")]:
        var region: Rect2 = prop.get_global_transform_with_canvas() * prop.get_rect()
        check(root.get_visible_rect().encloses(region), "offscreen during release " + str(prop.get_path()))


func pressure() -> void:
    spawn()
    await frames(18)
    await finish_lines()
    book.save_failed.connect(func(): check(false, "case checkpoint"))
    book.growth.earn(580, 3000)
    for id in ["MOV_BASE", "UI_LENS", "UI_RING"]:
        check(book.growth.purchase(id), "case prerequisite " + id)
    for item in book.growth.upgrades:
        if not book.growth.has(item.id) and item.id != "SYS_OWL":
            check(book.growth.purchase(item.id), "case setup " + item.id)
    book.evidence = 31
    book.solved = 7
    book.growth.research.inherit_until(1)
    book.stage = Stage.TRACE
    book.growth.last_badge = ""
    game.growth.bind(book.growth, -1)
    game.world.reset_position(alley_x("Lever"))
    game.world.apply_stage()
    game._field()
    var press = game.world.pressure
    var grip = game.world.grip
    var key_film = game.world.get_node("Pickups/GateKey")
    press.valve.frame_changed.connect(contact)
    press.latched.connect(func(): events.append("latch"))
    press.vented.connect(func(): events.append("vent"))
    await frames(45)
    check(press.valve.frame == 0 and press.needle.frame == 0, "unreleased")
    await picture("station")
    await tap()
    check(game.mode == Mode.BUSY and book.stage == Stage.RELEASED, "immediate receipt")
    var checkpoint = preload("res://case/investigation.gd").new()
    checkpoint.save_path = file
    check(checkpoint.restore() and checkpoint.stage == Stage.RELEASED, "save during approach")
    checkpoint.free()
    for i in 68:
        if press.valve.frame > 0:
            break
        await physics_frame
    check(grip.visible and press.valve.frame in range(1,14), "partial pull")
    await frames(3)
    await picture("contact")
    for i in 28:
        if not events.is_empty():
            break
        await physics_frame
    check(events == ["latch"] and press.valve.frame == 14 and press.needle.frame == 0, "dial trails the latch")
    check(contact_frames >= 4, "contact poses")
    await picture("latched")
    for i in 25:
        if press.needle.frame >= 6:
            break
        await physics_frame
    check(events == ["latch","vent"] and press.needle.frame in range(1,23), "moving needle")
    await picture("dial")
    var descent := false
    for i in 65:
        if key_film.visible and key_film.frame > 0:
            break
        if not descent and game.world.tube.position.y > game.world.tube_y + 45.0:
            descent = true
            check_visible_drop()
            await picture("drop")
        await physics_frame
    check(descent and game.world.tube.position.is_equal_approx(game.world.tube_rest.position)
            and game.world.hat.position.is_equal_approx(game.world.hat_rest.position),
            "the key leaves the end of the capsule after impact")
    check(not grip.visible and actor.art.visible and key_film.visible, "release to key")
    check(game.world.camera.offset.x < -400.0, "normal camera follows the released key")
    await frames(12)
    await picture("key")
    await frames(62)
    check(game.mode == Mode.TALK and not key_film.visible and press.needle.frame == 23, "latch settles")
    game.world.apply_stage()
    check(not grip.visible and press.valve.frame == 14 and not press.get_node("Puff").emitting, "restore is silent")
    await finish_lines()
    # 색을 되찾기 전의 흰 실루엣은 레버를 당기는 필름에도 이어진다.
    actor.art.material = game.growth.get_node("Prototype").silhouette
    grip.begin(actor, press, true, false)
    check(actor.art.material != null and grip.material == actor.art.material, "Nora stays white against the lever")
    grip.clear(actor)
    actor.art.material = null
    # 빠른 감압을 복원하고 손잡이 바로 앞에서 살짝 떠 있는 상태로 누른다.
    book.growth.research.inherit_until(1)
    book.stage = Stage.TRACE
    book.growth.badge("ACH_PUSH")
    game.world.apply_stage()
    game._field()
    actor.position = grip.global_position - Vector2(9, 13)
    actor.velocity = Vector2(0, -260)
    await frames(1)
    check(not actor.is_on_floor(), "airborne approach")
    var still := preload("res://interface/front/preferences.gd").new()
    still.values.motion = 1
    game.hud.preferences = still
    events.clear()
    await tap()
    check(game.mode == Mode.BUSY and not grip.visible, "wait for feet before grasp")
    for i in 52:
        if grip.visible:
            break
        await physics_frame
    check(grip.visible and actor.is_on_floor(), "grip after landing")
    await frames(15)
    check(not events.is_empty() and events[0] == "latch", "short stroke on push badge")
    var fixed_frames := 0
    var fixed_drop := false
    var centred: float = (game.world.tube.global_position.x - actor.global_position.x) * 0.5
    for i in 103:
        await physics_frame
        if not fixed_drop and game.world.tube.position.y > game.world.tube_y + 45.0:
            fixed_drop = true
            check_visible_drop()
        if key_film.visible:
            fixed_frames += 1
            check(is_equal_approx(game.world.camera.offset.x, centred), "no tracking during the wide shot")
    check(fixed_drop and fixed_frames > 20 and is_zero_approx(game.world.camera.offset.x), "wide shot returns to the detective")
    game.hud.preferences = null
    still.free()
    check(events == ["latch","vent"] and not grip.visible and actor.art.visible, "accelerated release once")
    await finish_lines()
    await go(alley_x("Gate") - 60)
    var gate = game.world.get_node("Spots/Gate/Gateway")
    var origin: Vector2 = gate.position
    await tap()
    await frames(20)
    check(gate.position == origin and gate.get_node("Doors").frame in range(1,24), "fixed arch and moving doors")
    await picture("gates")
    await frames(32)
    check(gate.get_node("Doors").frame == 24, "doors remain open")
    await frames(125)
    await picture("wheels")
    game.queue_free()
    await frames(7)


func workshop() -> void:
    await station()
    city.record.save_failed.connect(func(): check(false, "city checkpoint"))
    city.state.earn(620, 3020)
    city.state.prior_film = false
    for item in city.state.upgrades:
        if item.id != "SYS_OWL" and not item.id.begins_with("ANI_") and not city.state.has(item.id):
            check(city.state.purchase(item.id), "setup " + item.id)
    city.state.last_badge = ""
    city.apply_growth()
    city.growth.open()
    var shop = city.growth.shop
    var handle = shop.get_node("Desk/Invest/Choice/Restore/Handle")
    var desk = shop.get_node("Desk")
    var printed: Array[String] = []
    shop.part_seated.connect(func(id: String):
        check(handle.progress == 1.0 and desk.modulate.a == 1.0, "latch precedes reveal")
        printed.append(id))
    shop.open(city.state, "ANI_01")
    await frames(30)
    await picture("desk")
    await tap()
    await frames(4)
    check(city.state.has("ANI_01") and printed.is_empty(), "unlocked before the click")
    check(handle.progress > 0.0 and handle.progress < 1.0 and desk.modulate.a == 1.0, "handle still visible in flight")
    await picture("handle")
    # 30 Hz에서는 물리 두 칸마다 필름을 한 번 그린다.
    for i in 12:
        if handle.progress == 1.0:
            break
        await physics_frame
    check(handle.progress == 1.0 and printed.is_empty(), "handle reaches its stop before ink")
    await picture("down")
    await frames(14)
    check(printed == ["ANI_01"] and desk.modulate.a < 0.01, "only one restoration")
    await frames(24)
    check(shop.get_node("Banner/Otto").is_visible_in_tree() and shop.get_node("Banner/Patch").text == city.state.entry("ANI_01").response,
        "the film upgrade stays visible for Otto's reaction")
    await create_timer(shop.reply_time - .37).timeout
    await picture("return")
    await frames(24)
    check(handle.progress == 0.0 and desk.modulate.a == 1.0, "handle returns")
    shop.open(city.state, "ANI_02")
    await tap()
    await tap(KEY_ESCAPE)
    await frames(22)
    check(city.state.has("ANI_02") and printed.size() == 1 and not shop.visible and handle.progress == 0.0, "cancel visual only")
    check(city.record.save_game(), "canceled purchase saves")


func arrive(index: int, id: String) -> void:
    city.record.level = index
    for district in range(1,index):
        for event in city.record.REWARDS:
            city.record.mark("%d:%s" % [district,event])
    for tag in ["npc","a","b","asked"]:
        city.record.mark("%d:%s" % [index,tag])
    city.state.last_badge = ""
    await city.travel(index)
    city._field()
    actor.position = city.points.get_node(id).position - Vector2(95,0)
    actor.velocity = Vector2.ZERO
    actor.get_node("Follow").reset_smoothing()
    actor.get_node("Follow").force_update_scroll()
    await frames(42)


func terrace() -> void:
    await arrive(3,"prism2")
    var glass = city.points.get_node("prism2/Icon")
    var panel = city.machines.terrace
    check(city._prompt(city.points.get_node("Vault")).is_empty(),"no secret room name through wall")
    for i in 3:
        check(city.growth.dossier.registry.device_proof("prism%d"%i)=="wall","all mirrors need the wall proof")
    await tap()
    await tap()
    check(city.mode==city.Mode.FIELD and city.angles[2]==0 and not city.has("prism2"),"confirm alone cannot solve")
    await tap()
    await frames(18)
    await tap(KEY_A)
    await frames(1)
    check(glass.frame in range(1,16) and glass.ray.rotation_degrees > 45.0,"turning prism")
    await picture("glass")
    await tap(KEY_A)
    await tap(KEY_A)
    await frames(28)
    check(glass.frame==48 and is_equal_approx(glass.ray.rotation_degrees,-45.0),"three rapid turns settle")
    await Mouse.hit(panel.get_node("Keys/Back/Caption"))
    await frames(28)
    check(city.mode==city.Mode.FIELD and glass.frame==0 and city.angles[2]==0,"cancel restores physical ray")
    await tap()
    await frames(20)
    var advice := []
    for i in 4:
        await tap(KEY_H)
        advice.append(panel.get_node("Help").text)
        check(panel._rays == (i > 0), "the traced light waits for the second tip")
    check(advice[3].is_empty() and advice[0] != advice[1] and advice[1] != advice[2] and not advice[2].is_empty(), "three mirror tips, then off")
    await Mouse.hit(panel.get_node("Right"))
    check(panel.choice==3,"right arrow wraps to the leftmost stop")
    await Mouse.hit(panel.get_node("Left"))
    check(panel.choice==0,"left arrow wraps back")
    await Mouse.hit(panel.get_node("Keys/Adjust/Caps/Second"))
    await Mouse.hit(panel.get_node("Keys/Accept/Caption"))
    await frames(21)
    check(city.mode==city.Mode.FIELD and city.angles[2]==3 and not city.has("prism2"),"do not latch a single correct mark")
    var copy := preload("res://city/record.gd").new()
    copy.save_path = city.record.save_path
    check(copy.restore() and copy.growth.runs.get("prism2",-1)==3 and not copy.has("3:prism2"),"saved without revealing the answer")
    copy.free()
    # Simulate a legacy save with only one locked mirror. Finish out of order.
    city.mark("prism0")
    city._visuals()
    check(city.angles[0]==1 and city._prompt(city.points.get_node("prism0")).is_empty(),"keep old aligned bases")
    var center = city.points.get_node("prism1")
    actor.position = center.position - Vector2(95,0)
    actor.velocity=Vector2.ZERO
    actor.get_node("Follow").reset_smoothing()
    await frames(24)
    await tap()
    await frames(20)
    await tap(KEY_A)
    await tap()
    await frames(23)
    check(not city._all("prism",3) and not city.points.get_node("Vault/Icon").visible and city.points.get_node("a").visible,"three different bases must agree")
    await tap()
    await frames(25)
    check(panel.choice==1 and panel._slot==1 and panel.Rubbing.PAPER[1]!=1,"adjust a committed setting")
    await Mouse.send(self,panel.get_node("Pivot").get_global_transform_with_canvas().origin + Vector2.UP * panel.dial_radius)
    await frames(22)
    check(panel.choice==2, "physical dial hit")
    await picture("focus")
    await tap()
    await frames(34)
    check(city._all("prism",3) and city.points.get_node("Vault/Icon").visible and not city.points.get_node("a").visible, "opening follows the last beam")
    var focus := city.street.get_node("Focus") as Marker2D
    for i in 3:
        var ray := city.points.get_node("prism%d/Ray"%i) as Line2D
        check(ray.texture==null and ray.to_global(ray.points[1]).distance_to(focus.global_position)<1.0,"three solid beams converge")
    check(focus.get_node("Beam").visible,"return beam points to the entrance")
    var lens: Camera2D = actor.get_node("Follow")
    var door: Sprite2D = city.points.get_node("Vault/Icon")
    await frames(28)
    check(absf(lens.get_screen_center_position().x-door.global_position.x)<10.0, "spotlight the door even when the middle stand opens it")
    await picture("vault")
    await frames(119)
    check(lens.offset==Vector2.ZERO and lens.zoom==Vector2.ONE and door.frame==23, "camera returns to Nora and the door stays open")
    city.film_focus.reveal(door)
    await frames(15)
    await tap(KEY_A)
    check(lens.offset==Vector2.ZERO and lens.zoom==Vector2.ONE and door.frame==23, "first step interrupts door pan")


func district() -> void:
    city.state.research.inherit_until(7)
    city.record.mark("1:board")
    await arrive(1,"rail")
    var lead=city.growth.dossier.registry
    city.state.research.sealed &= ~(1<<1)
    check(lead.blocked_device("rail") and city._next_device()=="rail","old board-first checkpoint still needs a memo")
    city.state.research.sealed |= 1<<1
    check(not lead.blocked_device("rail"),"old switch reopens after the memo")
    await tap()
    await frames(25)
    var mechanism = city.get_node("Machines")
    var switch = mechanism.get_node("Console/Rail/Switch")
    await tap()
    check(switch.lever.frame in range(1,switch.notches.y), "rail shifts")
    await picture("rail")
    await tap()
    await frames(15)
    check(switch.lever.frame > 4 and switch.lever.frame < switch.notches.y and city.mode==city.Mode.MACHINE, "two pulls leave it short of the notch")
    await tap(KEY_ESCAPE)
    await terrace()
    await arrive(4,"type2")
    var roller = city.street.get_node("Decor/press11")
    check(roller.frame == 0, "street motion not yet restored")
    check(city.state.purchase("ANI_04"), "restore street")
    city.apply_growth()
    await frames(27)
    check(roller.frame != 0, "working press after investment")
    await picture("street")
    await arrive(5,"switch0")
    var terminal = city.points.get_node("switch0/Icon")
    await tap()
    await frames(3)
    check(terminal.frame in range(1,19) and city.pixel, "canal handle moves")
    await picture("toggle")
    await frames(11)
    var grid:ColorRect=city.get_node("Detective/MemoryGrid")
    var effect: ShaderMaterial = grid.material
    check(effect.get_shader_parameter("memory_radius") > 0.0, "wave follows handle")
    await picture("wave")
    await tap()
    await tap()
    await tap()
    await frames(38)
    check(terminal.frame == 0 and not city.pixel and effect.get_shader_parameter("memory_radius") < 0, "reverse without stale filter")
    check(not grid.visible,"no offscreen copy after returning to ink")
    await arrive(6,"Lift")
    await tap()
    await frames(12)
    check(city.zone == 6 and city.mode == city.Mode.BUSY, "unfold before departure")
    await picture("lift")
    await frames(24)
    check(city.zone == 1 and city.points.get_node("Lift/Icon").frame > 0, "gate closes at destination")
    await picture("arrival")
    await frames(46)
    check(city.points.get_node("Lift/Icon").frame == 0, "automatic closure")
    await unload()


func play() -> void:
    file = "user://mechanisms_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
    await pressure()
    await workshop()
    await district()
    await drain_audio()
    check(Slot.clear(file, true), "test slot cleanup")
    print("Mechanisms: ", contact_frames, " contacts, ", rendered, " rendered frames, ", failures, " failures")
    quit(1 if failures else 0)
