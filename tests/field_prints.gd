extends "res://tests/field_tuning.gd"
## One button on a real object, two objects on one ruler. No free proof.


func inspect(id: String) -> void:
    await pilot.walk_to(game.points.get_node(id).global_position.x)
    await pause(5)
    check(game._nearest()==game.points.get_node(id),"standing at "+id)
    await tap(KEY_E)
    for i in 120:
        if game.mode == game.Mode.FIELD:
            break
        await tap(KEY_E)
    check(game.mode==game.Mode.FIELD,"back in the field")
    await pause(32)


func run() -> void:
    begin_route(3)
    var state=game.state
    for upgrade in state.upgrades:
        state.unlock_old([upgrade.id])
    var ruler=game.growth.get_node("PrintLine")
    state.research.inherit_until(3)
    game.record.flags.erase("3:a")
    game.record.flags.erase("3:b")
    await enter(3)
    await inspect("a")
    check(ruler.sites.is_empty() and not game.has("a"),"no hidden site when the lens is off")
    tune("OC_YIELD",1)
    await inspect("a")
    check(ruler.sites.is_empty(),"paying does not reveal the site")
    await tap(KEY_Q)
    await inspect("a")
    check(ruler.sites==["a"] and ruler.visible,"one impression")
    await photo("single")
    await inspect("b")
    check(ruler.sites==["a","b"] and ruler.visible,"compare the two sites")
    var first: Vector2=ruler.get_node("Earlier").position
    var second: Vector2=ruler.get_node("Recent").position
    check(first.distance_to(second)>450,"actual street distance")
    await photo("line")
    await inspect("b")
    check(ruler.sites==["a","b"] and ruler.get_node("Earlier").position==first,"rereading one item does not replace its partner")
    await pause(250)
    check(not ruler.visible and not ruler.is_processing(),"fades, retains both impressions")
    await tap(KEY_R)
    await pause(35)
    await tap(KEY_R)
    check(game.film_paused and ruler.visible,"reprint and freeze")
    await photo("copy")
    var time:float=ruler._left
    await pause(39)
    check(time==ruler._left and not state.research.proved("wall"),"no time penalty or answer")
    await tap(KEY_ESCAPE)
    await enter(2)
    check(not ruler.visible and ruler.sites.is_empty(),"do not connect separate streets")
    print("PASS Ink ruler · %d captures" % rendered)
    await finish_route()
