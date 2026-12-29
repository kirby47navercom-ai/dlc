extends "res://tests/field_tuning.gd"
## New evidence changes an old place. Inspect with the original keys; the
## original R pickup and ordinary projection remain available off site.


func stop_echo() -> void:
    await tap(KEY_Q)
    check(not game.projection.visible and not game.get_node("Echo").visible and game.thermal, "clear both layers")
    await tap(KEY_Q)


func show_site(site: Node2D, extra: bool) -> void:
    var proof=game.state.research
    if extra:
        for id in site.second_read:
            proof.prove(id)
    var before: int=proof.facts.size()
    await tap(KEY_R)
    await pause(116 if extra or game.zone==5 else 62)
    check(site.is_visible_in_tree() and site.second==extra and not game.get_node("Echo").visible,"unveil at site "+str(game.zone))
    await tap(KEY_R)
    await pause(2)
    var time: float=site._phase
    var list: Array = []
    for prop in site.get_node("Props").get_children():
        list.append([prop.visible,prop.frame,prop.position])
        if prop.visible:
            for id in prop.requires:
                check(proof.proved(id),"no unknown object")
    await pause(9)
    check(game.film_paused and time==site._phase, "frozen scene")
    check(not game.growth.get_node("Visuals/Voices").visible,"reading the moment has priority over passing remarks")
    await photo("site%d_%d" % [game.zone,int(extra)])
    await tap(KEY_A)
    check(site._phase<time,"rewind")
    await tap(KEY_D)
    check(is_equal_approx(site._phase,time),"step forward")
    var i:=0
    for prop in site.get_node("Props").get_children():
        var item: Array=list[i]
        check(prop.visible==item[0] and prop.frame==item[1] and prop.position.is_equal_approx(item[2]),"reproducible props")
        i+=1
    check(proof.facts.size()==before,"viewing a projection does not grant a fact")
    await tap(KEY_R)
    await stop_echo()


func run() -> void:
    var prefs=preload("res://interface/front/preferences.gd").new()
    prefs.storage=file+".prefs"
    prefs.use_window=false
    root.add_child(prefs)
    begin_route(6)
    var state=game.state
    for upgrade in state.upgrades:
        state.unlock_old([upgrade.id])
    state.research.prove("time")
    for z in 7:
        if z==3:
            for k in 3:
                game.record.mark("3:prism%d"%k)
        await enter(z)
        var site: Node2D=game.projection
        check(is_instance_valid(site) and site.scene==z and not site.visible,"one projector bound to this site")
        await pilot.walk_to(site.global_position.x-64)
        await pause(8)
        if z==0:
            tune("OC_WORLD",2)
        if z in [1,2]:
            await tap(KEY_R)
            check(game.has("echo") and game.get_node("Echo").visible,"keep the courier")
            for k in 80:
                if game.mode==game.Mode.FIELD:
                    break
                await tap(KEY_E)
            await stop_echo()
        if z!=5:
            await tap(KEY_R)
            check(not site.visible and game.get_node("Echo").visible,"no unproved projection")
            await stop_echo()
        for id in site.required:
            state.research.prove(id)
        if z==1:
            await pilot.walk_to(site.global_position.x-225)
            await pause(15)
            check(game.hud.prompt.visible and game.hud._prompt_value=="R   현장 재연","discover from the street")
            var command = game.hud.prompt.get_node("Input/First")
            check(command.visible and command.clickable and command.get_node("Caps/First").keycode()==KEY_R,"real replay keycap")
            await preload("res://tests/pointer_input.gd").hit(command.get_node("Caption"))
            await pause(7)
            check(site.visible and not game.hud.prompt.visible,"click the UI to project once")
            await stop_echo()
            await pilot.walk_to(site.global_position.x-64)
        if z==0:
            await tap(KEY_R)
            check(not site.visible and game.get_node("Echo").visible,"rank two")
            await stop_echo()
            tune("OC_WORLD",1)
        if z==6:
            prefs.change("motion",true,false)
        await show_site(site,false)
        if not site.second_read.is_empty():
            await show_site(site,true)
        await pilot.walk_to(site.global_position.x - site.reach - 101)
        await tap(KEY_R)
        check(not site.visible and game.get_node("Echo").visible,"only at the site")
        await stop_echo()
    print("PASS Street projections · 7 sites, %d captures" % rendered)
    await finish_route()
