extends "res://tests/city_play.gd"
## Keyboard travel and in-range mouse interactions in every reconstruction room.
const Mouse = preload("res://tests/pointer_input.gd")
const Logbook = preload("res://reconstruction/log.gd")
var film
var stops := 0
var used_way := 0
var used_arrow := 0
var used_ring := 0


func play() -> void:
    await spawn()
    game.record.level=6
    for i in 7:
        for mark in ["visited","npc","a","b","asked"]:
            game.record.mark("%d:%s"%[i,mark])
        if i>0 and i<6:game.record.mark("%d:won"%i)
    for item in game.state.upgrades:
        game.state.unlock_old([item.id])
    game.state.badge("ACH_FORGE")
    game.state.badge("ACH_DEEP")
    for proof in ["weight","rails","cool","glass","roller","bridge"]:
        game.state.research.prove(proof)
    game.apply_growth()
    film=game.reconstruction
    var logbook=game.state.research.negatives
    for i in Logbook.PAGES.size():
        await enter(Logbook.DISTRICTS[i])
        check(logbook.choose(i,0), "choose track")
        for slot in 3:
            checkpoint="%s/%d" % [Logbook.PAGES[i], slot]
            film.begin(Logbook.PAGES[i],game._field)
            await frames(24)
            check(film.active and film.part==film.Part.WALK and film.slot==slot, "expected walk")
            if i==0 and slot==0:
                await inspect_survey()
            if slot==2:
                for step in film.room.stages.get_child_count():
                    await walk_to_marker(false)
                    check(film.step==step+1 and not game.hero.crouched, "complete one step")
            await walk_to_marker(true)
            if i==0 and slot==2:
                check(film.part==film.Part.CLAIM and not film.targets.visible, "compare the two recordings directly")
                await tap(KEY_ESCAPE)
                await frames(12)
                check(not film.active and logbook.next_slot(0)==3, "pause after comparison")
                film.begin("pause",game._field)
                await frames(18)
                check(film.part==film.Part.CLAIM, "resume without another turnout puzzle")
                await tap(KEY_ESCAPE)
                await frames(12)
                continue
            check(film.part==film.Part.INSTRUMENT and not film.targets.visible, "open the instrument")
            await tap(KEY_ESCAPE)
            await frames(18)
            check(film.part==film.Part.WALK and film.targets.visible, "back out")
            await tap(KEY_ESCAPE)
            await frames(8)
            check(not film.active and not film.targets.visible and not film.way.visible, "remove click areas")
            # Device solving is covered in reconstruction_play. Restore the next walk.
            check(logbook.step(i,slot), "prepare next instrument")
    check(stops==56 and used_way>0 and used_arrow>0 and used_ring>0, "cover all rooms")
    print("PASS ",stops," stops, ",used_way," guides, ",used_arrow," markers, ",used_ring," floor rings")
    game.music.stop_all()
    game.queue_free()
    await frames(5)
    var until:=Time.get_ticks_msec()+250
    while Time.get_ticks_msec()<until:
        OS.delay_msec(2)
        await process_frame
    preload("res://case/save_slot.gd").clear(file)
    quit()


func inspect_survey() -> void:
    var action:Control=game.hud.notice.get_node("Input/Second")
    check(action.is_visible_in_tree() and action.keys=="L", "observation command")
    await Mouse.hit(action)
    check(game.survey.active and not film.targets.is_visible_in_tree() and not film.way.is_visible_in_tree(),"hide field targets")
    await Mouse.send(self,Vector2(600,300),MOUSE_BUTTON_RIGHT)
    await frames(28)
    check(not game.survey.active and film.targets.is_visible_in_tree(),"targets restored")


func walk_to_marker(tool:bool) -> void:
    await frames(8)
    var node:Node2D=film.goal()
    var how:int=1 if tool else node.action
    var first:float=game.hero.position.x
    if not film._near(node):
        check(not film.ground.visible and not film.object_hit.visible,"remote objects have no active hit area")
        if film.way.visible:
            check(film.way.mouse_filter==Control.MOUSE_FILTER_IGNORE, "direction label is not a button")
            await Mouse.hit(film.way)
            used_way+=1
        elif not film.marks.reached and stops%2==0:
            await Mouse.send(self,film.marks.get_global_transform_with_canvas()*film.marks.marker_center())
            used_arrow+=1
        else:
            await Mouse.send(self, node.get_global_transform_with_canvas().origin)
            used_ring+=1
        await frames(12)
        check(is_equal_approx(game.hero.position.x,first) and film.goal()==node,"no walk to distant mark "+str(node.name))
        var d:=signf(node.global_position.x-first)
        var toward:=KEY_D if d>0 else KEY_A
        key(toward,true)
        for f in 780:
            if film.goal()!=node or (node.global_position.x-game.hero.position.x)*d<=6:break
            await physics_frame
        key(toward,false)
        check(absf(game.hero.position.x-first)>0, "walk to "+str(node.name))
    await frames(19)
    if how==0:
        check(node!=film.goal(),"walk through automatic marker")
    else:
        check(film.goal()==node and film._near(node) and game.hud.prompt.visible, "stop before acting "+str(node.name))
        var prompt=game.hud.prompt.get_node("Input/First")
        if how==2:
            check(prompt.keys=="S" and not prompt.clickable, "duck prompt")
            await Mouse.hit(prompt)
            check(not game.hero.crouched and film.goal()==node, "prompt cannot duck on behalf of the player")
            key(KEY_S,true)
            await frames(6)
            key(KEY_S,false)
        elif tool:
            var item:Control=film.object_hit
            var art:Sprite2D=node.get_node("Icon")
            var ink:Rect2=art.get_global_transform_with_canvas()*art.get_rect()
            check(item.size.x>=112 and item.size.y>=86 and item.get_rect().get_center().distance_to(ink.get_center())<1.0,
                "small clues keep their centred click area")
            check(item.visible and absf(Mouse.center(item).x-Mouse.center(game.hud.prompt).x)<=5, "item under prompt")
            await frames(42)
            var owl_x:float=game.owl.get_global_transform_with_canvas().origin.x
            check(absf(owl_x-Mouse.center(item).x)>110, "Otto clear of the instrument")
            await Mouse.hit(item)
        else:
            check(film.ground.visible and prompt.clickable, "in-range inspect target")
            await Mouse.hit(film.ground)
    await frames(3)
    stops+=1
