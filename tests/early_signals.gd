extends "res://tests/automation.gd"
## Glimpses invite experimentation but never reveal conclusions or award
## currency. Testing the long routes elsewhere deliberately skips them.


func witness(field: Node, tool: String) -> void:
    var clue=field.suspect
    check(clue!=null and clue.noticed and clue.is_visible_in_tree() and clue.tool==tool,"glimpse "+tool)
    await snap("spark_"+tool)
    var paid:=Vector2i(field.state.stamps,field.state.xp)
    await frames(106)
    check(not clue.visible and clue.noticed,"avoid nagging "+tool)
    check(Vector2i(field.state.stamps,field.state.xp)==paid and not field.state.has(tool),"no grant "+tool)
    field.open()
    var shop=field.shop
    shop._jump_to(shop._locations[tool])
    await frames(34)
    check(shop.observed==clue and shop._choice.get_node("Lead").visible,"pin "+tool)
    check(shop._choice.get_node("Lead").texture==clue.picture,"the actual clue takes precedence over a generic suggestion "+tool)
    check(shop._choice.get_node("Promise").visible,"what the tool would let me do "+tool)
    await snap("spark_card_"+tool)
    await tap(KEY_ESCAPE)
    await frames(18)


func play() -> void:
    file = "user://restore_spark_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
    spawn()
    await frames(15)
    await finish_lines()
    await go(930,false)
    await tap(KEY_SPACE)
    await go(alley_x("Capsule")-30)
    await frames(36)
    await tap()
    await frames(66)
    await finish_lines()
    for x in [1222,alley_x("Hat")-3]:
        await go(x)
        await tap()
        await finish_lines()
    check(not game.growth.suspect.noticed,"no early observation")
    await frames(42)
    await tap()
    var desk=game.growth.shop
    check(desk.visible and not game.growth.near_offer(),"consume the field offer")
    desk._jump_to(desk._locations["UI_LENS"])
    await frames(48)
    await tap()
    await frames(182)
    check(book.growth.has("UI_LENS") and book.stamps==4,"buy lens with two of six stamps")
    await tap(KEY_ESCAPE)
    await finish_lines()
    await frames(22)
    await witness(game.growth,"UI_RING")
    game.queue_free()
    await frames(6)

    await station()
    var state=city.state
    state.earn(300,1250)
    state.unlock_old(["GFX_01","GFX_02","GFX_03","GFX_04","GFX_05","GFX_06","MOV_BASE","ANI_01","ANI_02","UI_GUIDE","ECO_CALL"])
    city.apply_growth()
    var rail=city.points.get_node("b")
    await go(rail.position.x-115)
    check(not city.growth.suspect.noticed,"must first see the tracks")
    city.record.mark("1:b")
    state.research.prove("iron")
    city.apply_growth()
    await frames(26)
    await witness(city.growth,"SYS_THERM")
    for flag in ["a","npc","asked","won"]:
        city.record.mark("1:"+flag)
    city.record.level=2
    state.research.inherit_until(2)
    check(state.purchase("SYS_THERM"),"buy thermal lens")
    await city.travel(2)
    city._field()
    await frames(14)
    await go(city.points.get_node("scale").position.x - 110)
    check(not city.growth.suspect.noticed,"no shadow before switching on heat")
    await tap(KEY_Q)
    await frames(23)
    await witness(city.growth,"SYS_ECHO")
    await unload()
    await drain_audio()
    print("Street glints · 3 tools · %d failures" % failures)
    quit(1 if failures else 0)
