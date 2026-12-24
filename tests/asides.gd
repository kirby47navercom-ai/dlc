extends "res://tests/automation.gd"
## A quiet profile for the optional lines, all motions through input and real collisions.
var show
var stage_game


func watch(id: String,wait: int) -> void:
    for i in wait:
        if show._pending==id:
            break
        await physics_frame
    await frames(16)
    check(show._pending==id and show.slip.visible,"no aside "+id+" at "+str(actor.position))
    check(actor.can_move and not stage_game.hud.talk.visible,"input never locked "+id)
    if show._pending!=id:
        return
    var copy := Growth.new()
    check(copy.restore(JSON.parse_string(JSON.stringify(show._state.snapshot()))) and copy.runs.has("aside_"+id),"save "+id)
    await snap("aside_"+id)
    for i in 640:
        if i==182:
            check(show._line>=2 and show.words.text.length()>0,"retort "+id)
            if id=="crate":
                await snap("aside_otto")
        if show._pending.is_empty():
            break
        await physics_frame
    check(not show.slip.visible,"automatic close "+id)
    check(show._rest>25.0 and not show.available("next"),"another joke must wait "+id)
    if id!="drop":
        show._rest=0.0
        check(not show.available(id),"once "+id)


func board_after_miss() -> void:
    # The first train falls inside the real interval. Keep the notebook open for a while.
    city._leave_book(2)
    await frames(110)
    check(city.zone==2 and not show.slip.visible and not city.state.runs.has("aside_rail"),"no double aside during travel")
    await tap(KEY_N)
    await frames(16)
    var left: float=show._rest
    await frames(195)
    check(city.growth.dossier.visible and is_equal_approx(left,show._rest),"read without spending field time")
    await tap(KEY_N)
    await frames(16)
    await frames(maxi(0,ceili(show._rest * Engine.physics_ticks_per_second)-5))
    check(not show.available("rail"),"remain quiet until the interval expires")
    await frames(12)
    check(show.available("rail") and not show.available("drop"),"only unseen asides return")
    city._leave_book(1)
    await watch("rail",140)


func position_on(x: float) -> void:
    actor.position=Vector2(x,768)
    actor.velocity=Vector2.ZERO
    actor.arrive()
    actor.get_node("Follow").reset_smoothing()
    await frames(24)


func visit(to: int) -> void:
    city.record.flags[str(to)+":visited"]=true
    city.travel(to)
    await frames(24)
    check(city.mode==city.Mode.FIELD,"no story interrupt")


func leap(glide: bool) -> void:
    key(KEY_S,true)
    await frames(25)
    key(KEY_SPACE,true)
    # Two physics ticks may share a render frame. Wait for real take-off.
    for i in 12:
        await physics_frame
        if not actor.is_on_floor():
            break
    check(not actor.is_on_floor() and actor.velocity.y < -actor.jump_speed, "charged take-off")
    key(KEY_S,false)
    if not glide:
        key(KEY_SPACE,false)
    for i in 460:
        if actor.is_on_floor():
            break
        await physics_frame
    key(KEY_SPACE,false)
    check(actor.is_on_floor(), "landed before checking the reaction")


func hide_in_alley(features: Array) -> void:
    spawn()
    await frames(9)
    stage_game=game
    book.stage=Stage.MOBILITY
    book.evidence=3
    book.growth.xp=490 if "GFX_03" in features else 45
    book.growth.stamps=42 if "GFX_03" in features else 6
    for feature in features:
        check(book.growth.purchase(feature),"initial investment "+feature)
    game.growth.bind(book.growth,-1)
    game.growth.show()
    game.apply_growth()
    game._field()
    show=game.growth.asides
    actor.position=Vector2(1006,769)
    await frames(20)
    await tap()
    check(show._pending.is_empty(),"ordinary inspect is quiet")
    key(KEY_S,true)
    await frames(5)
    await tap()
    key(KEY_S,false)
    await frames(16)
    check(show._pending=="crate" and show.slip.visible,"box aside")


func print_stage(draw: bool) -> void:
    await hide_in_alley(["MOV_BASE","UI_GUIDE"] if draw else ["MOV_BASE"])
    check(show.face.visible==draw,"portrait follows paper")
    check(show.slip.material==game.hud.graphite,"monochrome paper")
    check(show.words.text.begins_with("노라")==(not draw),"typed speaker before portrait")
    check(show.slip.position.x+show.slip.size.x<1580,"right margin")
    if draw:
        await frames(185)
        check(show._line==2 and not show.face.material.get_shader_parameter("painted"),"Otto has no paint")
    await snap("quiet_ink" if draw else "quiet_draft")
    await tap(KEY_N)
    check(game.growth.dossier.visible and not show.slip.visible,"the case takes priority")
    game.queue_free()
    await frames(6)
    check(Slot.clear(file,true),"clear isolated print stage")


func play() -> void:
    file="user://asides_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
    await print_stage(false)
    await print_stage(true)
    await hide_in_alley(["MOV_BASE","GFX_01","GFX_02","GFX_03","ANI_01","UI_GUIDE","ANI_04"])
    check(show.face.visible and show.slip.material==null,"watercolour returns")
    await watch("crate",12)
    await tap()
    game.queue_free()
    await frames(6)
    await station()
    stage_game=city
    show=city.growth.asides
    city.state.xp=825
    city.state.unlock_old(["UI_MAP","ANI_01","ANI_02","ANI_03","ANI_04","GFX_03","GFX_04","GFX_05","MOV_AGILE","MOV_DASH","MOV_WIRE","SYS_INTER","SYS_THERM","SYS_ECHO"])
    city.record.level=4
    for i in range(1,4):
        for flag in ["npc","a","b","won","visited"]:
            city.record.flags["%d:%s" % [i,flag]]=true
    city.apply_growth()
    city.growth.refresh()
    check(city.street.get_node("Vista").visible,"restored station backdrop")
    await position_on(3220)
    await leap(false)
    await watch("drop",90)
    await board_after_miss()
    city.state.research.inherit_until(4)
    await visit(3)
    await position_on(city.street.get_node("Decor/flowers7").position.x)
    await leap(true)
    await watch("garden",100)
    await visit(4)
    await position_on(2770)
    await tap(KEY_F)
    await watch("wire",115)
    show._rest=0
    city.record.flags["6:won"]=true
    check(not show.available("garden_test"), "Otto is asleep")
    city.record.flags.erase("6:won")
    await unload()
    await station()
    for id in ["drop","rail","garden","wire"]:
        check(city.state.runs.has("aside_"+id) and not city.growth.asides.available(id),"not repeated on reload "+id)
    await unload()
    await drain_audio()
    print("Asides · 5 optional interruptions avoided, fall, tram, gliding, wire, crate · %d failures" % failures)
    quit(int(failures>0))
