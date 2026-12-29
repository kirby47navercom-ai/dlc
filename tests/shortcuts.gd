extends "res://tests/echo_decks.gd"
## Walk to each outlet. W is the original steam control. Releasing W must
## still leave an ordinary, controllable jump before the next platform.


func climb(name_: String) -> void:
    var outlet = game.roofs.get_node("Steam/" + name_)
    var target: Node2D = outlet.get_node(outlet.landing)
    if name_ == "Drum":
        await pilot.wire("Winch")
    else:
        await pilot.walk_to(outlet.global_position.x)
    await pause(12)
    check(outlet.ready_path and game.roofs.outlet(hero) == outlet,"within reach " + name_)
    if not outlet.active:
        check(outlet.hint().begins_with("T") and not outlet.contains(hero.global_position),"inactive ledge")
        await tap(KEY_T)
        await pause(18)
    check(outlet.active and outlet.contains(hero.global_position),"earned current " + name_)
    check(outlet.approach == outlet.hint(),"correct approach")
    check(game.hud.prompt.visible and game.hud._prompt_value.begins_with("W"),"visible approach " + name_)
    await photo(name_ + "_before")
    var before := hero.global_position
    key(KEY_W,true)
    var count := 0
    var recorded := false
    for i in 260:
        await physics_frame
        if hero.traversal.riding:
            count += 1
        if not recorded and (before.y-hero.global_position.y) > (before.y-target.global_position.y)*.5:
            recorded = true
            await photo(name_ + "_ride")
        if count>0 and not hero.traversal.riding:
            break
    if name_ == "Drum":
        await tap(KEY_F)
        check(hero.traversal.assisted,"launch from the current with Otto")
    key(KEY_W,false)
    check(count>50 and recorded, "travel the diagonal " + name_)
    for i in 130:
        await physics_frame
        if hero.is_on_floor():
            break
    check(hero.is_on_floor() and absf(hero.global_position.y-target.global_position.y)<2.0 and \
        absf(hero.global_position.x-target.global_position.x)<74.0, "supported at " + name_)
    print("Arrived ",name_," in ",count," ticks ",hero.global_position)


func run() -> void:
    begin_route(6)
    var state = game.state
    for upgrade in state.upgrades:
        state.unlock_old([upgrade.id])
    var proof = state.research
    proof.inherit_until(3)
    proof.prove("glass")
    await enter(3)
    var terrace = game.roofs.get_node("Steam/Sunshaft")
    check(not terrace.visible, "a mirror alone does not open the tea loft")
    proof.prove("wall")
    game.apply_growth()
    check(game.roofs.shortcut("cups",hero) == terrace, "remember the changed route")
    await climb("Sunshaft")
    check(not proof.proved("cups"),"the lift cannot submit the tea evidence")
    await enter(4)
    var exhaust = game.roofs.get_node("Steam/Exhaust")
    for id in ["draft","roller"]:
        proof.prove(id)
        game.apply_growth()
        check(not exhaust.visible, "one proof cannot vent the press " + id)
        proof.facts.erase(id)
    proof.prove("roller")
    proof.prove("draft")
    game.apply_growth()
    await climb("Exhaust")
    check(not proof.proved("edit") and not game._old_wind,"press at rest")
    await enter(3)
    check(game.roofs.get_node("Steam/Sunshaft").active, "route persists on return")
    proof.prove("boots")
    proof.prove("bridge")
    await enter(5)
    var lock = game.roofs.get_node("Steam/Lock")
    check(not lock.visible, "no tuned route before purchase")
    var purse: int = state.stamps
    check(state.purchase("OC_SPEED"),"tune motor")
    game.apply_growth()
    check(lock.visible and state.stamps < purse, "paid for one level")
    await climb("Lock")
    check(not proof.proved("diary") and not game.pixel, "switches still matter at the canal")
    proof.prove("wing")
    await enter(6)
    await climb("Reflector")
    check(game.pixel and not proof.proved("sun"),"last switch still needed")
    await enter(5)
    await enter(6)
    await climb("Drum")
    check(not proof.proved("spare"), "do the final jump yourself")
    print("PASS Street currents · 5 rides, %d captures" % images)
    await finish_route()
