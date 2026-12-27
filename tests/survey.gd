extends "res://tests/city_play.gd"
## 실제 키를 눌렀다가 놓고, 조사 중간에 임시 저장에서 불러오고, 다시 거리로 돌아온다.
const B=preload("res://reconstruction/log.gd")
const Route=preload("res://tests/reconstruction_inputs.gd")
var pictures:=0


func hold(code:Key,down:bool) -> void:
    var event:=InputEventKey.new()
    event.keycode=code
    event.physical_keycode=code
    event.pressed=down
    Input.parse_input_event(event)
    Input.flush_buffered_events()


func see(what:String) -> void:
    await frames(24)
    await snap("survey_"+what)
    pictures+=1


func _resume() -> void:
    var branch=game.reconstruction
    var cam:Camera2D=game.hero.get_node("Follow")
    branch.begin("pause",game._field)
    await finish_lines()
    check(branch.part==branch.Part.INVEST,"two channels")
    # 대사 직후의 중복 입력은 막되 보호 시간은 처음 진입한 시점부터 잰다.
    var remaining: float = branch._confirm_left
    for code in [KEY_E,KEY_ENTER,KEY_SPACE,KEY_KP_ENTER,KEY_E,KEY_E,KEY_E]:
        hold(code,true)
        hold(code,false)
        check(branch.part==branch.Part.INVEST and branch.journal.path(0)<0,"ignore carried confirmation")
    await tap(KEY_D)
    check(branch.choice==1,"immediate selection during entry")
    branch.bag.get_node("Commands/Submit").activated.emit(KEY_E)
    check(branch.journal.path(0)<0,"same protection on illustrated command")
    check(branch._confirm_left < remaining,"early presses do not restart the guard")
    await tap(KEY_A)
    await frames(ceili(branch.choice_pause*Engine.physics_ticks_per_second))
    await tap()
    await frames(14)
    check(branch.slot==0 and branch.journal.rank(B.SOUND)==1,"first choice is permanent")
    hold(KEY_L,true)
    await frames(24)
    check(game.survey.active and game.survey.opened==[0],"one restored sense")
    await see("first")
    hold(KEY_L,false)
    await frames(20)
    check(not game.survey.active and game.hero.can_move and cam.offset==Vector2.ZERO,"hold release")
    var x:float=branch.goal().position.x
    var forward:=KEY_D if x>game.hero.position.x else KEY_A
    hold(forward,true)
    for i in 980:
        if absf(game.hero.position.x-x)<90:break
        await physics_frame
    hold(forward,false)
    await frames(3)
    await tap()
    check(branch.part==branch.Part.INSTRUMENT,"reach first stop")
    var keys:=Route.route(0,0)
    for i in 3:await tap(keys[i])
    var prior:Dictionary=branch.model.snapshot()
    var at:float=game.hero.position.x
    await tap(KEY_ESCAPE)
    await tap(KEY_ESCAPE)
    check(not branch.active and game.mode==game.Mode.FIELD,"return to main street")
    await reload_case()
    branch=game.reconstruction
    branch.begin("pause",game._field)
    await frames(6)
    check(branch.part==branch.Part.INSTRUMENT and absf(game.hero.position.x-at)<2,"enter last device")
    check(branch.model.snapshot()==prior,"restore all samples")
    for i in range(3,keys.size()):await tap(keys[i])
    check(branch.part==branch.Part.RESULT,"solved chart remains readable")
    await tap(KEY_L)
    check(not game.survey.active and branch.part==branch.Part.RESULT,"no glass over a chart")
    await tap()
    await finish_lines()
    await frames(4)
    check(branch.part==branch.Part.WALK and branch.slot==1 and branch.journal.rank(B.TIME)==1,"connect second sense")
    await tap(KEY_L)
    check(game.survey.active and game.survey.side==B.TIME,"short press stays open")
    await see("second")
    await tap(KEY_ESCAPE)
    await tap(KEY_ESCAPE)
    check(not game.survey.active and not branch.active,"leave inside pan return")
    var logbook=game.state.research.negatives
    for slot in [1,2,3]:check(logbook.step(0,slot),"test setup")
    check(logbook.file(0),"archive setup")


func _pan() -> void:
    var watch=game.survey
    var cam:Camera2D=watch.camera
    var hero:Vector2=game.hero.position
    hold(KEY_W,true)
    hold(KEY_D,true)
    await frames(157)
    hold(KEY_D,false)
    hold(KEY_W,false)
    await frames(3)
    check(watch.pan.y<-300 and watch.pan.x>580,"pan high")
    check(cam.get_screen_center_position().y>=cam.limit_top+449.5,"sky limit")
    check(game.hero.position.distance_to(hero)<1.5,"feet fixed")
    await see("pan")
    await tap(KEY_ESCAPE)
    await frames(24)
    check(cam.offset.is_zero_approx() and game.hero.can_move,"camera back")
    await tap(KEY_L)
    watch.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
    await frames(5)
    check(not watch.active and game.hero.can_move,"loss of focus")
    await tap(KEY_L)
    game.travel(0)
    await frames(10)
    await finish_lines()
    check(not watch.active and cam.offset.is_zero_approx() and game.hero.can_move,"safe transfer")


func play() -> void:
    await spawn()
    await tap(KEY_L)
    check(not game.survey.active,"no observing before restoration")
    await _resume()
    for part in game.state.upgrades:
        if part.id!="SYS_OWL":game.state.unlock_old([part.id])
    game.state.research.inherit_until(7)
    game.mark("npc")
    game.mark("a")
    game.apply_growth()
    game.growth.refresh()
    await approach("NPC")
    await frames(97)
    hold(KEY_D,true)
    await frames(84)
    hold(KEY_D,false)
    await frames(12)
    await tap(KEY_L)
    var watch=game.survey
    check(watch.active and watch.opened.size()==5 and watch.ranks==[4,4,3,3,4],"five branches")
    var start:int=watch.side
    var pictures_by_side:={}
    for i in 5:
        check(watch.side==(start+i)%5,"cycle")
        check(not game.hero.can_move and watch.veil.visible,"screen belongs to glass")
        if watch.side==B.LAYER:check(game.street.get_node("Decor").modulate.a<.5,"draw through")
        if watch.side==B.TIME:check(watch.frames.size()>=20,"walking record")
        await tap()
        match watch.side:
            B.SOUND:
                await tap()
                await tap()
                await tap(KEY_F)
                check(watch.quiet and watch.wave_archive.size()==2,"two resonances and mute")
            B.TIME:
                await tap(KEY_F)
                await tap(KEY_R)
                check(watch.pin>=0. and watch.suspended,"pin and double exposure")
            B.LENS:
                await tap(KEY_F)
                check(watch.latch.is_finite(),"retain camera direction")
            B.LAYER:
                check(watch.transparency==1,"half exposure")
                await tap(KEY_F)
                var before:float=game.hero.position.x
                var pan=watch.bar.get_node("Line/Pan")
                check(pan.visible and not pan.clickable, "roaming directions are instructions")
                await preload("res://tests/pointer_input.gd").hit(pan.get_node("Caps/Second"))
                check(is_equal_approx(game.hero.position.x,before), "no roaming by pointer")
                hold(KEY_D,true)
                await frames(11)
                hold(KEY_D,false)
                check(watch.roaming and game.hero.position.x>before+10.,"see and walk")
                var shown:int=watch.transparency
                await tap(KEY_SPACE)
                check(watch.transparency==shown,"jump without changing the layer")
                await frames(60)
        check(watch.bar.size.x<1580,"keycap width")
        await see(["sound","time","lens","speech","layer"][watch.side])
        pictures_by_side[watch.side]=true
        await tap(KEY_TAB)
    check(pictures_by_side.size()==5,"all views")
    await tap(KEY_L)
    await frames(23)
    check(is_equal_approx(game.street.get_node("Decor").modulate.a,1.0),"restore opacity")
    await approach("NPC")
    await frames(36)
    await tap(KEY_L)
    check(watch.caption.visible and watch.caption.get_node("Original").visible,"known statement with original")
    await tap(KEY_F)
    check(not watch.caption.get_node("Original").visible,"hide original")
    await tap(KEY_F)
    await see("witness")
    await tap(KEY_TAB)
    await tap(KEY_TAB)
    await tap(KEY_TAB)
    await tap(KEY_TAB)
    check(watch.side==B.LENS,"camera branch")
    await tap(KEY_L)
    await frames(15)
    await approach("b")
    await frames(35)
    await tap(KEY_L)
    await _pan()
    game.queue_free()
    await frames(6)
    var until:=Time.get_ticks_msec()+320
    while Time.get_ticks_msec()<until:
        OS.delay_msec(3)
        await process_frame
    preload("res://case/save_slot.gd").clear(file)
    print("Survey · 18 ranks, %d compositions, interruption, focus, field and recall · 0 failures"%pictures)
    quit()
