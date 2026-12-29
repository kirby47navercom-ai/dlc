extends "res://tests/echo_decks.gd"
## Cross using only a normal jump, one direction and the four recovered rules.
## Also check the old route and release controls with the lens switched off.

func glide_to(target_id: String, scan: bool, stop_midway := false) -> float:
    var target: Node2D = game.roofs.get_node("Decks/"+target_id)
    var dx := signf(target.position.x-hero.position.x)
    var keycode := KEY_A if dx < 0 else KEY_D
    var origin := hero.position
    var height := INF
    var lit := 0
    if game.thermal != scan:
        await tap(KEY_Q)
    check(game.thermal==scan,"thermal lens")
    await pause(8)
    key(keycode,true)
    key(KEY_SPACE,true)
    for i in 430:
        await physics_frame
        if hero.traversal.sailing:
            lit += 1
            check(game.thermal and hero.traversal.floating,"air current needs a deployed cape")
            check(hero.velocity.y <= hero.traversal.thermal_sink+1.0,"carry without a second jump")
        if not is_finite(height) and (hero.position.x-origin.x)*dx >= 1230:
            height = hero.position.y
            if stop_midway:
                await tap(KEY_Q)
                check(not hero.traversal.sailing and not hero.traversal.thermals,"leaving the lens ends support")
            else:
                await photo(target_id + ("_sail" if scan else "_glide"))
        if (target.position.x-hero.position.x)*dx<40:
            break
        if i > 6 and hero.is_on_floor():
            break
    key(keycode,false)
    key(KEY_SPACE,false)
    await pause(4)
    check(not hero.traversal.floating and not hero.traversal.sailing,"release to land")
    for i in 130:
        if hero.is_on_floor():
            break
        await physics_frame
    print("%s lens=%s, y at 1230px %.1f, carried %d ticks, landed %s"%[target_id,scan,height,lit,hero.position])
    check(is_finite(height),"travel through the middle")
    check(lit > 25 if scan else lit == 0, "wind only on warmed scene")
    if scan and not stop_midway:
        check(hero.is_on_floor() and absf(hero.position.y-target.position.y)<2.0,"arrive on deck: "+target_id)
    return height


func run() -> void:
    begin_route(4)
    var state=game.state
    state.unlock_old(["MOV_BASE","MOV_DASH","MOV_WIRE","SYS_THERM","GFX_01","GFX_02","GFX_03","GFX_04","GFX_05","GFX_06","GFX_07","ANI_01","ANI_02","ANI_03","ANI_04"])
    state.research.inherit_until(3)
    state.research.facts.erase("glass")
    await enter(3)
    await tap(KEY_Q)
    check(not state.thermal_glide() and not game.roofs.get_node("Thermals/Tea").visible, "heat alone cannot open the currents")
    state.research.prove("glass")
    game.apply_growth()
    check(game.roofs.get_node("Thermals/Tea").visible, "the new rule reveals an existing air route")
    await tap(KEY_Q)
    await pilot.current("Lantern")
    var plain := await glide_to("Loft",false)
    await enter(3)
    await pilot.current("Lantern")
    var high := await glide_to("Loft",true)
    check(high+90<plain,"cross the same space without losing the same height")
    await enter(3)
    await pilot.current("Lantern")
    await glide_to("Mirror",true,true)
    await enter(4)
    check(not hero.traversal.thermals and not game.thermal,"leave the old steam behind")
    await pilot.wire("Hanger")
    await glide_to("Manuscript",true)
    await enter(2)
    await tap(KEY_Q)
    var current: Node2D=game.roofs.get_node("Thermals/Kiln")
    check(current.visible and current.carry(current.global_position),"kiln outlet")
    check(not current.carry(current.global_position+Vector2(0,400)), "cold gap")
    state.research.facts.erase("cool")
    game.apply_growth()
    check(not current.visible and not hero.traversal.thermals,"cape and heat without the foundry current")
    print("PASS Warm air · %d captures" % images)
    await finish_route()
