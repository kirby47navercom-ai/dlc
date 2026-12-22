extends RefCounted
const Routes=preload("res://tests/crossing_model.gd")
const Mouse=preload("res://tests/pointer_input.gd")
var test_direct:=false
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


func _paper(x:int,y:int) -> Vector2:
    var p:=Vector2.ZERO
    match view.index:
        0:p=Vector2(121+x*94,277) if dir==0 else Vector2(206+x*84,94)
        1:p=Vector2(252+x*102,94+y*80)
        2:p=Vector2(239+x*211,170) if dir==0 else Vector2(355+x*51,69+y*48)
        3:p=Vector2(164+x*286,161)
        4:p=Vector2(150+x*201,168)
    return view.chart.get_global_transform_with_canvas()*(p*view.chart.size/Vector2(900,350))


func _try_drag() -> void:
    var before:Array=view.model.snapshot()
    var depth:int=view.model.undo.size()
    var a:=_paper(0,0)
    var b:=_paper(1,0)
    var c:=_paper(2,0)
    var axle:bool=view.index==3 or (view.index in [2,4] and dir==0)
    if axle:
        var step:=Vector2(23,0) if view.index==3 and dir==0 else Vector2(0,23)
        b=a+step
        c=b+step
    await Mouse.drag(host,[a,b,c])
    var after:Array=view.model.snapshot()
    reader.expect(after!=before and view.model.undo.size()==depth+1,"one edit per gesture")
    if axle:reader.expect(after.slice(5)!=before.slice(5),"drag changes the reading")
    else:reader.expect(after[1]==2 and after[2]==0,"drag selects the indicated cell")
    reader.expect(after[0]==before[0] and not view.model.won,"only pin submits")
    await Mouse.hit(view.keys.get_node("Undo/Caption"))
    reader.expect(view.model.snapshot()==before,"undo entire drag")
    var down:=InputEventMouseButton.new()
    down.button_index=MOUSE_BUTTON_LEFT
    down.position=b
    down.pressed=true
    down.button_mask=MOUSE_BUTTON_MASK_LEFT
    for destination in [c, Vector2(22,24)]:
        host.root.push_input(down,true)
        await host.process_frame
        reader.expect(view.chart.dragging(),"gesture captured")
        var motion:=InputEventMouseMotion.new()
        motion.position=c
        motion.relative=c-b
        motion.button_mask=MOUSE_BUTTON_MASK_LEFT
        host.root.push_input(motion,true)
        await host.process_frame
        reader.expect(view.chart.dragging(),"a held drag continues")
        # The left button was released outside the window. The first motion
        # back on the page must leave no pending edit, even outside the chart.
        motion.button_mask=0
        motion.position=destination
        motion.relative=Vector2(3,2)
        host.root.push_input(motion,true)
        await host.process_frame
        reader.expect(not view.chart.dragging() and view.model.snapshot()==before and view.model.undo.size()==depth,
                "lost release restores the reading without changing undo")
        var late:InputEventMouseButton=down.duplicate()
        late.pressed=false
        late.button_mask=0
        late.position=destination
        host.root.push_input(late,true)
        await host.process_frame
        reader.expect(view.model.snapshot()==before and view.model.undo.size()==depth,"a late release cannot commit")
    host.root.push_input(down,true)
    await host.process_frame
    reader.expect(view.chart.dragging(),"gesture recaptured")
    for pressed in [true,false]:
        var right:=InputEventMouseButton.new()
        right.position=c
        right.button_index=MOUSE_BUTTON_RIGHT
        right.button_mask=MOUSE_BUTTON_MASK_LEFT
        if pressed:right.button_mask|=MOUSE_BUTTON_MASK_RIGHT
        right.pressed=pressed
        host.root.push_input(right,true)
        await host.process_frame
    down.pressed=false
    down.button_mask=0
    host.root.push_input(down,true)
    await host.process_frame
    reader.expect(view.phase==view.Phase.FOCUS and not view.chart.dragging(),"back cancels only the gesture")
    reader.expect(view.model.snapshot()==before and view.model.undo.size()==depth,"cancel restores readings and history")


func _point_key(k:Key) -> void:
    if k==KEY_E:
        await Mouse.hit(view.keys.get_node("Pin/Caption"))
        return
    var expected=Routes.Test.new()
    expected.open(view.index,dir,view.model.snapshot())
    expected.input(k)
    var p:=_paper(expected.x,expected.y)
    if expected.values!=view.model.values:
        await Mouse.send(host,p,MOUSE_BUTTON_WHEEL_UP if k in [KEY_A,KEY_W] else MOUSE_BUTTON_WHEEL_DOWN)
    else:await Mouse.send(host,p)
    reader.expect(view.model.snapshot()==expected.snapshot(),"pointer matches key %s on %s/%s"%[k,view.index,dir])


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
            reader.expect(is_equal_approx(to-game.hero.position.x,gap),"the direction hint is read-only")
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
        if test_direct:await _try_drag()
    var route:String=Routes.INPUT[view.index][which]
    for j in range(1 if reenter else 0,route.length()):
        var key:Key=Routes.KEYS[route[j]]
        if test_direct and pointer:await _point_key(key)
        else:await _press(key)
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
