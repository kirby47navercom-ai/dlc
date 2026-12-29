extends "res://tests/echo_decks.gd"
## Use the same seam at the station before and after both restorations.

func land(dive := true) -> void:
    await pause(10)
    await tap(KEY_SPACE)
    await pause(10)
    check(not hero.is_on_floor(),"take off")
    if dive:
        await tap(KEY_S)
        check(hero.traversal.plunging,"explicit plunge")
    for i in 110:
        if hero.is_on_floor():
            break
        await physics_frame
    check(hero.is_on_floor(),"touch down")
    await pause(3)


func run() -> void:
    begin_route(6)
    var state=game.state
    var scan=game.growth.get_node("Footfall")
    state.unlock_old(["MOV_BASE","ANI_01","ANI_02","ANI_03","GFX_01","GFX_02","GFX_03","GFX_04","GFX_05","UI_GUIDE"])
    state.research.prove("trail")
    await enter(1)
    for ability in ["hat","iron","lead"]:
        state.research.facts.erase(ability)
    game.apply_growth()
    var field=game.growth
    var site: Node2D = field._rifts[0]
    await pilot.walk_to(site.global_position.x+283)
    check(field.nearest()<0 and site.visible,"seam is out of reach")
    await land()
    check(not scan.visible and site.visible,"no magnetic retrieval before the cap")
    state.research.prove("hat")
    game.apply_growth()
    await land(false)
    check(not scan.visible and site.visible,"a normal jump cannot spend the seam")
    var purse := Vector2i(state.stamps,state.xp)
    await land()
    check(scan.visible and scan._contact<0,"wave travels to the seam")
    await pause(9)
    await photo("magnet")
    await pause(35)
    check(not scan.visible and not site.visible and field.area.mask & 1,"collect the existing seam")
    var after := Vector2i(state.stamps,state.xp)
    check(after!=purse, "normal payout")
    await land()
    await pause(46)
    check(after==Vector2i(state.stamps,state.xp),"no second payout")
    site=field._rifts[1]
    await pilot.walk_to(site.global_position.x-456)
    await land()
    await pause(40)
    check(site.visible, "out of reach before investigating the brake")
    state.research.prove("iron")
    game.apply_growth()
    await land()
    await pause(16)
    check(not site.visible and field.area.mask & 2,"ground traces extend the strike")
    await photo("rail")
    await enter(2)
    check(not scan.visible,"no traveling wave")
    await pilot.walk_to(game.points.get_node("a").position.x+224)
    await land()
    check(not is_finite(scan._return),"unlearned sound")
    state.research.prove("lead")
    game.apply_growth()
    await land()
    check(is_finite(scan._return) and scan._ring==&"shell","hollow response")
    await pause(17)
    await photo("shell")
    state.unlock_old(["SYS_REVERT"])
    await enter(6)
    await pilot.walk_to(game.points.get_node("a").position.x-241)
    await land()
    check(is_finite(scan._return) and scan._ring==&"ingot","solid response")
    await pause(18)
    await photo("ingot")
    check(not state.research.proved("double"),"an observation cannot submit a proof")
    print("PASS Magnetic dive · %d captures" % images)
    await finish_route()
