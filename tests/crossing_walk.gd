extends RefCounted
const Routes=preload("res://tests/crossing_model.gd")
var view
var reader
var host
var game
var render:=false
var pause:=false
var count:=0
var dir:=0


func _press(k:Key=KEY_E) -> void:
    await reader.key(k)
    if pause:await host.frames(10)


func _hold(k:Key,down:bool) -> void:
    host.key(k,down)
    Input.flush_buffered_events()


func _shot(tag:String,delay:=24) -> void:
    if not render:return
    await host.frames(delay)
    await host.snap("cross_%d%d_%s"%[view.index,dir,tag])
    count+=1


func _talk() -> void:
    for j in 48:
        if game.mode!=game.Mode.TALK:return
        if pause:await host.frames(90)
        await _press()
    reader.expect(false,"finish memory")


func run(keys,which:int,cap:=false,wait:=false,reenter:=false,pointer:=false) -> void:
    reader=keys
    host=reader.host
    game=reader.game
    view=game.reconstruction.room
    render=cap
    pause=wait
    dir=which
    var chapter:int=view.chapter
    if not reenter:
        await _talk()
        reader.expect(view.phase==view.Phase.STREET,"return to original street")
        await _shot("route",25)
        if pause:await host.frames(54)
        if view.nearest<0:
            await _press(KEY_L)
            reader.expect(not game.hud.notice.visible and view.get_node("Catch/Guide/Walk").visible,"far look keeps the guide uncovered")
        var to:float=view.spots[which].x
        var gap:float=to-game.hero.position.x
        var k:=KEY_D if gap>0 else KEY_A
        if pointer and view.nearest<0 and absf(gap)>200:
            var cap_name:="Second" if gap>0 else "First"
            await preload("res://tests/pointer_input.gd").hit(view.get_node("Catch/Guide/Walk/Caps/"+cap_name))
            await host.frames(18)
            reader.expect(absf(to-game.hero.position.x)<absf(gap)-1,"click walks toward observation")
        if absf(gap)>108:
            _hold(k,true)
            for step in 222:
                if (to-game.hero.position.x)*signf(gap)<=102:break
                await host.physics_frame
            _hold(k,false)
        await host.frames(5)
        reader.expect(view.nearest==which,"reach observation "+str(which)+" "+str(view.nearest))
        if pointer:
            await preload("res://tests/pointer_input.gd").hit(view.get_node("Catch/Guide/Cancel/Caption"))
        else:
            await _press(KEY_L)
        reader.expect(view.phase==view.Phase.FOCUS and view.side==which,"look through sense")
        await _press()
        reader.expect(not view.model.won,"early evidence")
        await _press(KEY_R)
        await _press(KEY_H)
        await _shot("hint")
        await _press(KEY_H)
    var route:String=Routes.INPUT[view.index][which]
    for j in range(1 if reenter else 0,route.length()):
        var key:Key=Routes.KEYS[route[j]]
        await _press(key)
        if j==floori(route.length()*.53):
            await _shot("operate")
    reader.expect(view.phase==view.Phase.RESULT and view.model.won,"exposure")
    await _shot("print",35)
    if pause:await host.frames(55)
    if view.phase==view.Phase.RESULT:await _press()
    reader.expect(game.mode==game.Mode.TALK,"followup")
    await _shot("answer",32)
    await _talk()
    await host.frames(3)
    reader.expect(not game.reconstruction.active and game.state.research.crossings.route(chapter)==dir,"kept proof")
