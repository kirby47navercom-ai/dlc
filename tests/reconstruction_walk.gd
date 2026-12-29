extends RefCounted
## 이동·재연·근거·반대신문까지 실제 키 입력만 보낸다. 정답은 수사 파일에 쓰지 않는다.
const Routes=preload("res://tests/reconstruction_inputs.gd")
var keys
var game
var host
var director
var render:=false
var slow:=false
var progress:=0
var extended:=false


func _tap(code:Key=KEY_E) -> void:
    await keys.key(code)
    if slow:await host.frames(9)


func _hold(code:Key,down:bool) -> void:
    host.key(code,down)
    Input.flush_buffered_events()


func _shot(tag:String,delay:=22) -> void:
    if not render:return
    await host.frames(delay)
    await host.snap("interior_%02d_%s"%[director.episode,tag])


func _speak() -> void:
    var observed:=0
    for n in 24:
        if game.mode!=game.Mode.TALK:
            if director.active and director.part in [director.Part.INVEST,director.Part.CLAIM]:
                if director.part==director.Part.CLAIM and not slow:
                    var unanswered:Dictionary=director.debate.snapshot().duplicate(true)
                    await _tap()
                    keys.expect(director.part==director.Part.CLAIM and director.debate.snapshot()==unanswered,
                            "last line cannot pick an answer")
                await host.frames(ceili(director.choice_pause*Engine.physics_ticks_per_second)+3)
            return
        if director.part==director.Part.FILM and director.episode==6:
            var pair=director.room.exchange
            var line:int=game.hud._line_number
            keys.expect(pair and pair.visible and not director.still.visible,"punch stays in the flooded chamber")
            keys.expect(not game.hero.art.visible and not director.room.resident.visible,"single pair of actors")
            keys.expect(pair.beat==maxi(0,line-2),"punch follows dialogue "+str(line))
            if render and line!=observed:
                observed=line
                match line:
                    1:await _shot("guard",32)
                    3:await _shot("draw",104)
                    4:
                        await _shot("extend",49)
                        keys.expect(pair.frame>40 and pair.frame<59,"Toby extends his hand")
                        await _shot("film",56)
                        keys.expect(pair.frame==59,"both hands hold the punch")
                    5:
                        await _shot("received",104)
                        keys.expect(pair.frame==79,"Nora takes the punch")
        elif render and director.part==director.Part.FILM and director.still.visible and observed==0:
            observed=1
            await _shot("film",76)
            var art:Sprite2D=director.still.get_node("Art")
            keys.expect(art.texture.resource_path.begins_with("res://art/inquiry/evidence/"),"evidence on the paper")
            keys.expect((art.frame>0)==(game.state.motion_stage()>0),"film follows motion restoration")
        if slow:await host.frames(76)
        await _tap()
    keys.expect(false,"too many statements")


func _reach_target() -> void:
    var goal:Node2D=director.goal()
    var action:int=1 if director._ready_for_kit() else goal.action
    var to:float=goal.position.x
    var gap:float=to-game.hero.position.x
    var k:=KEY_D if gap>0 else KEY_A
    var side:=signf(gap)
    var how_far:=92.0 if action==1 else 21.0
    if absf(gap)>how_far:
        _hold(k,true)
        for f in 1250:
            if not director.active or director.part!=director.Part.WALK or goal!=director.goal():break
            if (to-game.hero.position.x)*side<=how_far:break
            await host.physics_frame
        _hold(k,false)
    await host.frames(4)
    if director.part==director.Part.WALK and goal==director.goal():
        keys.expect(absf(to-game.hero.position.x)<164,"walk "+str(goal.name))
        if action==1:
            if render and director.slot==director.journal.path(director.episode):
                await _shot("arrival",20)
            if slow:await host.frames(30)
            await _tap()
        elif action==2:
            _hold(KEY_S,true)
            await host.frames(8)
            _hold(KEY_S,false)
        else:
            await host.frames(4)
    if director.part==director.Part.WALK:
        keys.expect(goal!=director.goal(),"stage "+str(goal.name))
        if director.step==2:await _shot("route")
        if extended and director.slot==2:
            var step:int=director.step
            await _shot("step%d"%step,17)
            if step==1 and director.episode==8:
                await _shot("half",15)
                await _shot("complete1",44)
            elif step==1 or step==director.room.stages.get_child_count():
                await _shot("complete%d"%step,59)
    if render and director.episode==0 and director.part==director.Part.CLAIM:
        await _shot("comparison",22)
    progress+=1


func _instrument() -> void:
    var k:int=director.slot
    var route:=Routes.route(director.episode,k)
    for code:Key in route:
        keys.expect(director.part==director.Part.INSTRUMENT,"device active "+str(k))
        await _tap(code)
    keys.expect(director.part==director.Part.RESULT,"solved chart "+str(k))
    var check=director.journal.recalled(director.episode)
    keys.expect(check.get("report")==k,"preserve unread observation")
    if render and k==2:await _shot("result",14)
    if slow or (render and k==0):
        await host.frames(ceili(director.result_hold*Engine.physics_ticks_per_second)+6)
    elif director.part==director.Part.RESULT:
        await _tap()
    keys.expect(director.part==director.Part.READING,"measured "+str(k))


func _match(ordinal:int) -> void:
    var answer=director.debate
    var count:=0
    while answer.choices()[answer.cursor]!=ordinal and count<5:
        await _tap(KEY_S)
        count+=1
    keys.expect(answer.choices()[answer.cursor]==ordinal,"found alternative")
    await _tap()


func _argue() -> void:
    var test=director.debate
    if test.cross:
        await _match(2)
        keys.expect(test.cross and not test.message.is_empty(),"reply plausibility")
        await _match(0)
        return
    if director._confirm_left>0:
        # A second press of the key that opened the claims must not answer one.
        await _tap()
        keys.expect(test.question==0 and test.picks[0]<0,"unread claim stays open")
        while director._confirm_left>0:await host.frames(1)
    await _match(1)
    await _match(0)
    await _tap()
    if test.picks[2]<0 and test.choices()[test.cursor]==0:
        keys.expect(not test.message.is_empty(),"duplicate")
    else:await _tap(KEY_X)
    await _match(1)
    await _tap()
    keys.expect(test.question==0 and not test.message.is_empty(),"weak theory")
    await _match(0)
    await _match(0)
    await _match(1)
    keys.expect(test.question==3,"ready")
    await _tap()


func run(reader,with_render:=false,with_pauses:=false) -> void:
    keys=reader
    host=keys.host
    game=keys.game
    director=game.reconstruction
    render=with_render
    slow=with_pauses
    extended="--extended" in OS.get_cmdline_user_args()
    var index:int=director.episode
    for i in 37:
        if not director.active:break
        match director.part:
            director.Part.READING,director.Part.FILM:
                if i==0:await _shot("talk",25)
                await _speak()
            director.Part.INVEST:
                if index%2:await _tap(KEY_D)
                if slow:await host.frames(49)
                await _tap()
                await _shot("street",23)
            director.Part.WALK:await _reach_target()
            director.Part.INSTRUMENT:await _instrument()
            director.Part.CLAIM:await _argue()
    keys.expect(not director.active and game.state.research.negatives.closed(index),"file "+str(index))
