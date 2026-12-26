extends "res://tests/playthrough.gd"
## godot --headless --fixed-fps 60 --script res://tests/automation.gd
## First investment via keys. Later tests use isolated profiles and accelerated field clocks.
const Growth = preload("res://growth/state.gd")
const City = preload("res://city/campaign.tscn")
const Slot = preload("res://case/save_slot.gd")
var city
var failures := 0


func check(ok: bool, note: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL ", note)


func rules() -> void:
    var model := Growth.new()
    model.earn(55, 569)
    check(not model.tuning_open() and not model.purchase("OC_AUTO"), "rank boundary")
    model.earn(0,1)
    check(model.tuning_open() and not model.purchase("OC_WORLD"), "early tuning only")
    for stage in 5:
        var old := model.stamps
        check(model.purchase("OC_AUTO") and old - model.stamps == 5+3*stage, "price %d" % stage)
        check(model.sweep_yield(stage+1) == Vector2i(1+int(stage>=3),10+stage*2), "tier %d" % stage)
        check(model.runs.sweep_cd == 45-5*stage, "shorter timer on upgrade")
    check(model.stamps == 0, "55 total")
    model.earn(100,500)
    check(not model.purchase("OC_AUTO") and model.stamps == 100, "hard cap")
    check(model.purchase("OC_YIELD") and model.sweep_yield(5) == Vector2i(2,20), "single yield scaling")
    var snapshot: Dictionary = JSON.parse_string(JSON.stringify(model.snapshot()))
    check(Growth.new().restore(snapshot), "roundtrip")
    snapshot.tuning.OC_AUTO = 6
    check(not Growth.new().restore(snapshot), "reject tier 6")
    snapshot.tuning.OC_AUTO = 4
    snapshot.runs.shard_site = 3
    check(not Growth.new().restore(snapshot), "reject invalid ground marker")
    model = Growth.new()
    model.earn(10,330)
    model.unlock_old(["ECO_CALL"])
    check(not model.tuning_open(), "one prerequisite insufficient")
    model.unlock_old(["UI_MAP"])
    check(model.purchase("OC_AUTO"), "combined route opens earlier")


func alley() -> void:
    spawn()
    await frames(15)
    await finish_lines()
    await go(930,false)
    await tap(KEY_SPACE)
    await go(alley_x("Capsule") - 30)
    await frames(36)
    await tap()
    await frames(66)
    await finish_lines()
    for x in [alley_x("Hat") - 3, 1222]:
        await go(x)
        await tap()
        await finish_lines()
    check(game.growth.near_offer() and book.stamps == 6, "offer follows second clue")
    await tap()
    check(not game.growth.shop.visible, "dialogue spillover ignored")
    await frames(35)
    await snap("owl_desk")
    await tap()
    check(game.growth.shop.visible and actor.position.x < 1300, "no desk walk")
    await tap()
    check(book.stamps == 6, "opening the portable desk cannot buy the highlighted part")
    var desk=game.growth.shop
    check(desk._groups[desk._branch][desk._row].id=="GFX_01","choose color first")
    await ResearchInput.read_offer(desk)
    await tap()
    await frames(33)
    await snap("reveal")
    var skip := InputEventMouseButton.new()
    skip.button_index = MOUSE_BUTTON_LEFT
    skip.position = Vector2(1190,775)
    skip.pressed = true
    root.push_input(skip,true)
    skip = skip.duplicate()
    skip.pressed = false
    root.push_input(skip,true)
    await frames(1)
    check(not desk.get_node("Banner").visible and book.stamps == 4, "skip the ink, not the second purchase guard")
    for i in 150:
        if desk._recommended=="MOV_BASE": break
        await frames(1)
    check(desk._groups[desk._branch][desk._row].id=="MOV_BASE","offer the affordable jump next")
    await tap()
    check(book.stamps==4 and not actor.mobility,"no accidental second purchase")
    await tap(KEY_ESCAPE)
    check(book.growth.has("GFX_01") and not actor.mobility, "graphics first")
    game.queue_free()
    await frames(6)
    spawn()
    await frames(5)
    await tap()
    await tap()
    check(game.mode == Mode.FIELD and not game.growth.near_offer(), "no second offer on reload")
    var field = game.growth
    var shard = field.get_node("Salvage/Shard")
    var first: float = field.routes.get_node("First").position.x
    var second: float = field.routes.get_node("Second").position.x
    for x in [first,second]:
        await go(x,false)
        await tap()
    check(field.area.mask == 3 and not field.emergency, "clear ground")
    field.field_tick(25)
    check(not shard.visible, "no stationary spawn")
    await go(second + 260,false)
    check(not shard.visible, "below 300px")
    await go(second + 340,false)
    check(shard.visible and shard.position.x == first, "farthest site")
    var save: Dictionary = book.growth.snapshot().duplicate(true)
    book.growth.stamps = 0
    field.refresh()
    check(field.emergency and not shard.visible, "rescue takes priority")
    check(book.growth.restore(save), "restore shard")
    field.bind(book.growth,-1)
    check(shard.visible, "shard resumes after rescue")
    await go(shard.position.x,false)
    await snap("micro")
    var before := Vector2i(book.stamps,book.xp)
    await tap()
    await tap()
    check(Vector2i(book.stamps,book.xp) == before + Vector2i(1,8) and not shard.visible, "one shard")
    check(book.growth.runs.shard_cd > 19, "initial delay")
    book.growth.runs.shards = 5
    # 모자 위치가 달라져도 파편 회수에 필요한 실제 보행 거리를 검증한다.
    await go(shard.position.x + book.growth.CATALOG.shard_walk + 40.0,false)
    check(not shard.visible, "cooldown independent of walk")
    field.field_tick(20.1)
    check(shard.visible and not field.salvage.near_shard(), "late shard needs a return trip")
    await go(shard.position.x,false)
    await tap()
    check(book.growth.runs.shards == 6 and book.growth.runs.shard_cd > 29, "late delay")
    game.queue_free()
    await frames(6)


func station() -> void:
    city = City.instantiate()
    city.save_path = file + ".city"
    root.add_child(city)
    actor = city.hero
    await frames(7)
    for i in 8:
        if city.mode == city.Mode.FIELD:
            break
        await tap()


func unload() -> void:
    city.music.stop_all()
    city.queue_free()
    await frames(5)


func sweep(pointer := false) -> void:
    await station()
    var field = city.growth
    var s = city.state
    s.earn(100, 570-s.xp)
    s.unlock_old(["ECO_CALL","GFX_03","GFX_04"])
    city.apply_growth()
    await tap(KEY_C)
    var tuning_tab: int = field.shop.get_node("Desk/Invest/Branches/OC").get_index()
    for i in field.shop.get_node("Desk/Invest/Branches").get_child_count():
        if field.shop._branch == tuning_tab:
            break
        await tap(KEY_A)
    check(field.shop._branch == tuning_tab, "tuning tab")
    await frames(10)
    await snap("spring")
    check(field.shop.get_node("Desk/Invest/Choice/Effect").get_line_count() <= 3, "preview height")
    await tap()
    await frames(45)
    await tap(KEY_ESCAPE)
    check(s.tune("OC_AUTO") == 1 and s.runs.sweep_cd > 44, "tier 1 bought")
    var before := Vector2i(s.stamps,s.xp)
    field.field_tick(120)
    check(field.salvage.catch_left == 0 and s.stamps == before.x, "no idle income")
    actor.position.x = 100
    await frames(6)
    check(s.runs.get("sweep_walk",0) == 0, "teleport not counted")
    await go(600,false)
    check(field.salvage.catch_left == 0, "below 600px")
    await go(755,false)
    check(field.salvage.catch_left > 2 and Vector2i(s.stamps,s.xp) == before + Vector2i(1,10), "moving pickup")
    check(field.area.mask == 0, "regular rift still there")
    var pickup := field.get_node("Visuals/Patch/Catch/Text") as HBoxContainer
    check(not city.hud.prompt.visible and pickup.is_visible_in_tree(), "one paired prompt")
    check(pickup.get_node("Caps/First").keycode() == KEY_E and not pickup.get_node("Caps/Second").visible, "one E keycap")
    check(pickup.get_node("Caption").text == "수거 + 급송 ×2", "paired pickup caption")
    await snap("rush")
    # Gold doubles the manual 3 stamps, never the owl's two 1-stamp grants.
    var manual := 6 if int(field.area.gold) & 1 else 3
    if pointer:
        await preload("res://tests/pointer_input.gd").hit(pickup.get_node("Caption"))
    else:
        await tap()
    check(field.area.mask == 1 and s.stamps == before.x + manual + 2 and s.xp == before.y+35,
            "catch and manual on same E (manual %d)" % manual)
    var after: int = s.stamps
    var tube: int = s.runs.get("posted",0)
    await tap()
    check(s.stamps == after, "no second catch")
    field.field_tick(46)
    # Measure both sides of the 500 px boundary even when the marker moves in the editor.
    var edge: float = field.routes.get_node("Second").position.x - 500.0
    await go(edge - 90, false)
    after+=int(s.runs.get("posted",0))-tube
    check(field.salvage.catch_left == 0 and s.stamps == after, "outside radius")
    await go(edge + 100, false)
    check(field.salvage.catch_left > 0, "enter radius")
    # Leave the route board first. A tap there also starts the investigation.
    await go(edge + 250, false)
    check(city._nearest() == null and field.salvage.catch_left > 0, "uncontested E input")
    check(pickup.get_node("Caption").text == "하이파이브 ×2", "return to standalone catch")
    key(KEY_E,true)
    await frames(19)
    key(KEY_E,false)
    await frames(3)
    check(s.stamps == after+1 and field.salvage.catch_left > 0, "long press excluded")
    var time: float = s.runs.chain_time
    if pointer:
        await preload("res://tests/pointer_input.gd").hit(pickup.get_node("Caps/First"))
    else:
        await tap()
    check(s.stamps == after+2 and s.runs.chain_time > time+19 and s.runs.chain_time <= 90.0, "chain extended")
    for i in 4:
        check(s.purchase("OC_AUTO"), "upgrade for remote sweep")
    await city.travel(0)
    city._field()
    field.field_tick(26)
    var prior := Vector2i(s.stamps,s.xp)
    tube=int(s.runs.get("posted",0))
    await go(2480,false)
    var automatic: int=int(s.runs.get("posted",0))-tube
    check(automatic>0 and automatic<=2,"walking powers the restored tube")
    prior+=field.salvage.dispatch_reward*automatic
    check(field.salvage.catch_left > 0 and s.runs.get("dispatch",0) == 1, "visited street only")
    check(Vector2i(s.stamps,s.xp) == prior + Vector2i(2,18), "remote basic income")
    field.field_tick(2.6)
    await tap()
    check(field.salvage.catch_left == 0 and s.stamps == prior.x+2, "expired E")
    field.field_tick(25)
    await go(1680,false)
    check(field.salvage.catch_left > 0, "second sweep")
    var saved := Vector2i(s.stamps,s.xp)
    await unload()
    await station()
    check(city.state.tune("OC_AUTO") == 5 and city.state.runs.sweep_cd > 23, "cooldown persisted")
    check(city.growth.salvage.catch_left == 0 and Vector2i(city.state.stamps,city.state.xp) == saved, "no replay after close")
    # 다방 소식의 황금 균열 하나가 이미 다시 열릴 때가 된 균열을 대신하지 않는다.
    var dest: int = 0 if city.zone == 1 else 1
    city.state.research.prove("flower")
    city.state.archive[str(dest)] = {"mask":city.growth._regular_mask(), "delay":0.0, "away":true, "gold":0}
    await city.travel(dest)
    check(city.growth.area.mask == 0 and not city.state.runs.has("harvest_"+str(dest)), "due rifts all return")
    await unload()


func play() -> void:
    file = "user://automation_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
    rules()
    await alley()
    await sweep()
    await drain_audio()
    print("Automation: portable first choice, shards, 5 tiers, travel and catches, %d failures" % failures)
    quit(1 if failures else 0)


# 고정 FPS로 끝내도 오디오 믹서는 실제 시간에 맞춰 마지막 재생 객체를 내려놓는다.
func drain_audio() -> void:
    var deadline := Time.get_ticks_msec() + 250
    while Time.get_ticks_msec() < deadline:
        OS.delay_msec(2)
        await process_frame


func _finalize() -> void:
    Slot.clear(file)
    Slot.clear(file + ".city")
