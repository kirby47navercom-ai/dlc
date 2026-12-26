extends "res://tests/redaction.gd"
## 최종 수리 직전의 독립 저장에서 시작한다. 실제 키 입력과, 긴 도전 구간의 제어된 시계 입력을 함께 검사한다.
const Editions = preload("res://growth/press/editions.tres")
var device
var phase := ""


func model_check() -> void:
    var sample := Growth.new()
    sample.unlock_old(["ACH_CASE1","ACH_COUNTER1","ACH_COUNTER2","ACH_COUNTER3","SYS_INTER","ANI_06"])
    sample.xp = sample.levels[10]
    var cards := PackedInt32Array([2,3,2])
    check(sample.relay_reward(cards,0).is_empty(), "Not before repair")
    sample.unlock_old(["SYS_OWL"])
    for bad in [PackedInt32Array(),PackedInt32Array([2,4,1]),PackedInt32Array([1,-1,2]),PackedInt32Array([1,2])]:
        check(sample.relay_reward(bad,0).is_empty(), "Invalid selection")
    check(sample.relay_reward(cards,3).is_empty() and sample.stamps == 0, "Third miss pays nothing")
    var ordinary := sample.xp
    sample.tuning_levels.OC_YIELD = 2
    check(sample.restore(sample.snapshot()) and sample.tune("OC_YIELD") == 2, "In-place restore keeps tuning")
    check(not sample.relay_reward(cards,0).is_empty(), "Flawless")
    var source: Vector2i = Editions.base + Editions.flawless
    check(sample.stamps == roundi((source.x + 2)*1.2) + 1 + 2*Editions.express_stamps, "Card postage separate from tuning")
    check(sample.xp-ordinary == roundi(source.y * 1.2*1.2)+Editions.type_xp, "XP card after boosts")
    check(sample.runs.relay_best == 0 and sample.runs.relay_wins == 1 and not sample.runs.has("stage"), "Postgame records")
    check(sample.relay_reward(cards,0).is_empty(), "Cooldown prevents duplicates")
    sample.tick(90.1)
    check(not sample.relay_reward(PackedInt32Array([1,0,0]),1).is_empty(), "Available after cooling")
    check(sample.runs.relay_best == 0 and sample.runs.relay_wins == 2 and sample.current_chain() == 1, "Repeat ceiling")
    var snapshot: Dictionary = JSON.parse_string(JSON.stringify(sample.snapshot()))
    check(Growth.new().restore(snapshot), "Valid result roundtrip")
    snapshot.runs.stage = 2.0
    check(Growth.new().restore(snapshot), "Postgame stage from JSON")
    snapshot.runs.album = 2
    check(not Growth.new().restore(snapshot), "Unfinished album cannot claim 33")
    snapshot.runs.erase("album")
    snapshot.runs.relay_best = 3
    check(not Growth.new().restore(snapshot), "Invalid best")


func origin() -> void:
    phase = "final"
    await station()
    var record = city.record
    record.level = 6
    city.state.research.inherit_until(7)
    for district in range(1,6):
        for event in record.REWARDS:
            record.mark("%d:%s" % [district,event])
    city.state.migrate_city(6,record.flags,0,0,1380)
    city.state.earn(450,0)
    for i in 3:
        check(not city.state.claim_case(i).is_empty(), "Recovered letter %d" % i)
    for event in record.REWARDS:
        record.mark("6:%s" % event)
    record.mark("square")
    for item in city.state.upgrades:
        if item.id != "SYS_OWL" and not city.state.has(item.id):
            check(city.state.purchase(item.id), "Precondition " + item.id)
    check(city.state.count_branch("") == 32 and city.state.resonance() == 2, "32 upgrades")
    await city.travel(0)
    await conversation()
    city.hero.position = city.points.get_node("Desk").position
    await frames(9)
    await tap()
    check(city.growth.shop.visible and city.state.can_fix_owl, "Workshop")
    city.growth._buy("SYS_OWL")
    check(city.state.runs.get("album",0) == Growth.Album.WAITING, "Pending while owl is being repaired")
    await tap(KEY_ESCAPE)
    await preload("res://tests/last_proof_input.gd").run(self,city)
    check(city.mode == city.Mode.TALK and city.hud._spoken == city.story.repair.get_slice("\n",0).get_slice("|",1), "Repair first")
    await conversation()
    check(city.mode == city.Mode.CREDITS, "Credits before album")
    await tap(KEY_ESCAPE)
    await frames(10)
    check(city.mode == city.Mode.FIELD and city.hero.can_move, "Free street after credits")
    await tap(KEY_M)
    check(city.mode == city.Mode.BOOK and city.notebook._map, "The map opens without a stamp")
    await tap(KEY_TAB)
    check(city.mode == city.Mode.TALK and city.hud._spoken == Editions.finish.get_slice("\n",0).get_slice("|",1), "Album after turning from map to notebook")
    await unload()
    city = City.instantiate()
    city.save_path = file + ".city"
    root.add_child(city)
    await frames(6)
    check(city.mode == city.Mode.FIELD and not city.state.runs.has("epilogue_pending"), "No credit or stamp loop on resume")
    await tap(KEY_TAB)
    check(city.mode == city.Mode.TALK, "Resume 33rd album in the notebook")
    await conversation()
    device = city.growth.press
    check(device.visible and device.is_album and not city.hero.can_move, "Album owns input")
    if not device.visible: return
    var original := Vector2i(city.state.stamps,city.state.xp)
    device.track.tick(device.track.left + maxf(0.0,device.track.wait) - 0.19)
    await tap(KEY_X)
    check(device.phase == device.Phase.END and city.state.runs.album == Growth.Album.CENTER, "Stamp on beat")
    await tap()
    await conversation()
    no_credit(original)
    check(city.mode == city.Mode.BOOK and city.notebook.visible, "The album returns to the notebook")
    await tap(KEY_ESCAPE)
    check(city.mode == city.Mode.FIELD, "Exit album")
    await unload()
    await station()
    device = city.growth.press
    check(not device.visible and city.state.runs.album == Growth.Album.CENTER and city.mode == city.Mode.FIELD, "Once only")
    city.growth._begin_album()
    device.track.tick(5.0)
    check(city.state.runs.album == Growth.Album.ANGLED, "Miss leaves full album")
    await tap()
    await conversation()
    no_credit(original)


func compare() -> void:
    phase = "comparison"
    var proof = city.growth.get_node("Proof")
    var optics = city.get_node("PixelLayer/Optics")
    var lit: bool = optics.visible
    optics.show()
    var raw = city.growth.get_node("Prototype")
    var glass = city.get_node("PixelLayer/Resolution").material
    var block = glass.get_shader_parameter("block_size")
    var base: Vector2 = city.hero.position
    var old: Dictionary = city.state.snapshot().duplicate(true)
    key(KEY_P,true)
    for i in 5: await process_frame
    check(paused and proof.visible and raw.visible and not city.owl.visible, "First day")
    check(not optics.visible, "The first day has no restored camera or weather")
    check(glass.get_shader_parameter("block_size") == 11, "First screen sample rate")
    key(KEY_G,true)
    key(KEY_G,false)
    for i in 25: await process_frame
    check(city.hero.position == base and old == city.state.snapshot(), "Field and timers remain unchanged")
    key(KEY_P,false)
    for i in 4: await process_frame
    check(not paused and not proof.visible and not raw.visible and city.owl.visible, "Key release restores world")
    check(glass.get_shader_parameter("block_size") == block, "Filter restored")
    check(optics.visible, "Restored camera comes back on release")
    await pointer_comparison(proof)
    optics.hide()
    proof.begin(city)
    root.focus_exited.emit()
    root.focus_entered.emit()
    check(not paused and not proof.visible, "Tabbing out releases preview")
    check(not optics.visible, "Preview preserves an already hidden camera")
    optics.visible = lit
    if paused:
        proof.restore()
        paused = false


func pointer_comparison(proof: CanvasLayer) -> void:
    var mouse = preload("res://tests/pointer_input.gd")
    city._field("P   누르는 동안 검열 첫날과 비교")
    await frames(22)
    var keycap = city.hud.notice.get_node("Input/First/Caps/First")
    await mouse.hit(keycap)
    check(not paused and not proof.visible, "release the field keycap without a keyboard")
    if paused: proof.restore()
    await tap(KEY_TAB)
    await frames(25)
    await tap(KEY_F1)
    await frames(24)
    var notebook = city.notebook
    var page: int = notebook._at
    var caption: Control = notebook.get_node("Notes/Insert/Details/Compare/Caption")
    var button := InputEventMouseButton.new()
    button.button_index = MOUSE_BUTTON_LEFT
    button.button_mask = MOUSE_BUTTON_MASK_LEFT
    button.pressed = true
    button.position = mouse.center(caption)
    root.push_input(button, true)
    await process_frame
    check(paused and proof.visible and not notebook.visible, "inspect Day One from the open insert")
    check(proof.get_node("Clipping/Sub").text == proof.mouse_hint, "show the correct release gesture")
    key(KEY_P, false)
    await process_frame
    check(paused, "an unrelated key release does not end a pointer hold")
    button.position = Vector2(18,18)
    button.button_mask = 0
    button.pressed = false
    root.push_input(button, true)
    await process_frame
    check(not paused and not proof.visible and caption.is_visible_in_tree() and notebook._at == page,
            "release off the insert returns to the same spread")
    if paused: proof.restore()
    key(KEY_P,true)
    await process_frame
    check(paused and proof.visible and proof.get_node("Clipping/Sub").text != proof.mouse_hint, "keyboard hold from the insert")
    key(KEY_P,false)
    await process_frame
    check(not paused and caption.is_visible_in_tree(), "keyboard release also restores the insert")
    if paused: proof.restore()
    await tap(KEY_ESCAPE)
    await tap(KEY_ESCAPE)
    check(city.mode == city.Mode.FIELD, "back from details and book")


func _catch_stamp(rail: Control, target: String) -> void:
    rail.tick(maxf(0,rail.wait)+rail.left-0.022)
    check(rail.get_node("Hit/Guide").caption == "반사하기", "Active prompt requests a strike before success")
    var click := InputEventMouseButton.new()
    click.position = preload("res://tests/pointer_input.gd").center(rail.get_node(target))
    click.button_index = MOUSE_BUTTON_LEFT
    click.button_mask = MOUSE_BUTTON_MASK_LEFT
    click.pressed = true
    root.push_input(click, true)
    check(not rail.flying, target + " catches the stamp on mouse down")
    rail.tick(0.09)
    click.pressed = false
    click.button_mask = 0
    root.push_input(click, true)


func relay() -> void:
    phase = "relay"
    await city.travel(6)
    await conversation()
    await frames(6)
    # 찾을 단서도, 모자란 우표도 없으면 균열로 이끌지 않는다.
    check(not city.growth.get_node("Guide").visible, "no paper trail once nothing is needed")
    city.hero.position = city.points.get_node("reverse").position
    await frames(7)
    check("연쇄 역전" in city.hud.prompt.get_node("Line").text, "Controls visible in tower")
    var previous := Vector2i(city.state.stamps,city.state.xp)
    await tap(KEY_G)
    check(city.mode == city.Mode.TALK, "First attempt explains relay")
    await conversation()
    check(device.phase == device.Phase.PICK, "Choose a type")
    if device.phase != device.Phase.PICK: return
    await frames(20)
    var mouse = preload("res://tests/pointer_input.gd")
    for side in [0, 1, 1]:
        await mouse.hit(device.picks.get_node("Side%d/Pick" % side))
        check(device.phase == device.Phase.PICK and device.side == side, "Inspect a type without starting the timer")
    await mouse.hit(device.get_node("Controls/Row/Go"))
    check(device.cards.size() == 1, "Stack one")
    var rail = device.track
    rail.tick(maxf(0,rail.wait)+0.05)
    await tap(KEY_X)
    check(rail._penalty > 0 and rail.flying, "Early press")
    await tap(KEY_ESCAPE)
    no_credit(previous)
    check(city.mode == city.Mode.FIELD and city.state.runs.get("oc_cd",0) <= 0, "No cooldown on cancel")
    await tap(KEY_G)
    for i in 3:
        if device.phase != device.Phase.PICK: break
        if device.offers[0] == 0: await tap(KEY_D)
        await tap()
        for j in Editions.counts[i]:
            rail.tick(4.0)
            device._process(0.76)
            if device.phase == device.Phase.END: break
    check(device.phase == device.Phase.END and not device._success, "Third fault ends relay")
    await tap()
    no_credit(previous)
    await tap(KEY_G)
    var old_pair := []
    var protected := false
    for i in 3:
        check(device.phase == device.Phase.PICK, "Next page")
        var sorted: Array = device.offers.duplicate()
        sorted.sort()
        check(sorted.size() == 2 and sorted[0] != sorted[1] and sorted != old_pair, "Different card pairs")
        old_pair = sorted
        if 0 in device.offers and device.offers[1] == 0: await tap(KEY_D)
        await tap()
        check(device.cards.size() == i+1, "Stack through floor %d" % i)
        var rest: float = rail.left
        device._focus(false)
        device._process(8)
        check(rail.left == rest, "Window focus holds relay")
        device._focus(true)
        for j in Editions.counts[i]:
            if not protected and device.spares > 0:
                rail.tick(3.0)
                protected = true
                check(device.errors == 0, "Protected miss")
            elif j < 3:
                _catch_stamp(rail, ["Hit", "Gold", "Fly"][j])
            else:
                rail.tick(maxf(0,rail.wait)+rail.left-0.1)
                await tap(KEY_X)
            device._process(0.72)
    check(device.phase == device.Phase.END and device._success and device.errors == 0, "Complete three floors")
    check(city.state.runs.get("relay_wins",0) == 1 and city.state.runs.get("relay_best",9) == 0, "Exactly one reward")
    check(city.state.stamps > previous.x and city.state.xp > previous.y, "Paid once")
    var paid := Vector2i(city.state.stamps,city.state.xp)
    await tap()
    await conversation()
    await tap(KEY_G)
    await tap()
    check(city.mode == city.Mode.FIELD and not device.visible and not city.growth.games.visible, "Shared cooldown")
    no_credit(paid)
    await unload()
    await station()
    check(city.state.runs.get("relay_wins",0) == 1 and city.state.runs.get("oc_cd",0) > 0, "Record and cooldown survive restart")
    city.state.tick(91.0)
    city.hero.position = city.points.get_node("reverse").position
    await frames(8)
    await tap()
    check(city.growth.games.visible and not city.growth.press.visible, "Ordinary overclock retained")
    await tap(KEY_ESCAPE)


func mail() -> void:
    phase = "mail"
    await city.travel(1)
    await conversation()
    var growth = city.growth
    var receipt = growth.get_node("Overlay/Receipt")
    for grade in [true,false]:
        city.state.tick(62.0)
        if city.zone != 1: await city.travel(1)
        await conversation()
        city.hero.position = growth.get_node("Postbox").position + Vector2(0,103)
        await frames(3)
        await tap()
        check(city.zone == 0 and growth._mail > 0, "Begin parcel")
        if not grade:
            growth._mail = 0.98
        city.hero.position = growth.get_node("Postbox").position + Vector2(0,103)
        await frames(4)
        var before: int = city.state.stamps
        await tap()
        await frames(59)
        check(receipt.visible and not growth.get_node("Overlay/Clock").visible, "Only receipt")
        var pride: String = receipt.get_node("Pride").text
        check(("100 / 100" if grade else "97 / 100") in pride, "Pride is cosmetic")
        check(city.state.stamps > before and "@" not in receipt.get_node("Detective").text, "Payment and banter")
        await tap(KEY_TAB)
        check(not receipt.visible, "Reading hides receipt")
        await tap(KEY_TAB)


# Case 1 needs the press, so a new player can post a parcel before ever seeing district 0.
func first_parcel() -> void:
    phase = "first parcel"
    await station()
    check(city.zone == 1 and city.record.level == 1 and not city.record.has("0:visited"), "Unvisited plaza")
    city.state.earn(10, 0)
    city.state.unlock_old(["SYS_PRESS"])
    city.growth.refresh()
    var growth = city.growth
    city.hero.position = growth.get_node("Postbox").position + Vector2(0,103)
    await frames(3)
    await tap()
    check(city.zone == 0 and growth._mail == 25.0, "Parcel starts in the plaza")
    check(city.mode == city.Mode.TALK and city.hud.talk.visible, "Plaza intro plays on the first parcel")
    check("25.0" in growth.get_node("Overlay/Clock/Route").text, "Route shows the full time during the intro")
    await conversation()
    check(city.mode == city.Mode.FIELD and growth._mail > 24.0, "Clock waits for the intro")
    await unload()
    Slot.clear(file + ".city")


func play() -> void:
    seed(462)
    file = "user://press_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
    model_check()
    await first_parcel()
    await origin()
    if is_instance_valid(device) and city.record.level == 7:
        await compare()
        await relay()
        await mail()
    await unload()
    await drain_audio()
    print("Press, album, comparison, tower, delivery, %d failures" % failures)
    quit(1 if failures else 0)
