extends Node2D
const Bindings := preload("res://interface/keys/bindings.gd")
const Pointer := preload("res://interface/keys/pointer.gd")
## 수첩에서 원래 현장으로. 현재 거리와 노라의 실제 이동 노드를 보존하고 재연이 끝나면 돌려준다.
const Logbook=preload("res://reconstruction/log.gd")
const Markings=preload("res://reconstruction/rooms/marks.gd")
const Kit=preload("res://reconstruction/devices/kit.gd")
const Debate=preload("res://reconstruction/argument.gd")
enum Part { WALK, INVEST, INSTRUMENT, CLAIM, READING, FILM, GLIMPSE, RESULT }
@export var projection:PackedScene
@export var drawer_scene:PackedScene
@export_range(.1,3,.05) var autosave_delay:=.42
@export_range(.15,4.0,.05,"suffix:s") var result_hold:=1.25
@export_range(.1,.6,.01,"suffix:s") var choice_pause:=.35
## 옥상 대화를 마치고 수첩을 바로 여는 동안에만 촬영지를 더 보관한다.
@export_range(.2,4,.1,"suffix:s") var clipping_grace:=1.5
@onready var game=get_parent()
var bag:Control:
    get:
        if not bag:
            bag=drawer_scene.instantiate()
            bag.hide()
            $Tools.add_child(bag)
            bag.command.connect(key)
            bag.picked.connect(_point)
            bag.revise.connect(_revise)
        return bag
@onready var loader=$FilmLoader
@onready var still=$Field/Still
@onready var way=$Field/Way
@onready var targets:Control=$Field/Targets
@onready var ground:Control=$Field/Targets/Ground
@onready var object_hit:Control=$Field/Targets/Object
var active:=false
var replaying:=false
var part:=Part.WALK
var episode:=-1
var account:Resource
var room
var marks:Markings
var _clip_left:=0.0
var journal
var choice:=0
var step:=0
var slot:=-1
var model
var debate
var _return:=Callable()
var _where:={}
var _former:={}
var _delay:=0.0
var _cut:=0
var _result_left:=0.
var _report:=-1
var _refresh_witness:=false
var _confirm_left:=0.0


func _ready() -> void:
    set_process(false)
    for hit in [ground,object_hit]:
        Pointer.bind_action(hit,_inspect_here)


func prepare_clipping(page:String) -> void:
    if active or page not in Logbook.PAGES:return
    var dossier=game.growth.dossier
    if not dossier.registry.can_open(dossier.FILES.page(page)):return
    prepare_page(page)
    _clip_left=clipping_grace
    set_process(true)


func _process(delta:float) -> void:
    if game.mode==game.Mode.TALK:return
    _clip_left-=delta
    if _clip_left<=0.0:prepare_page("")


func prepare_page(page:String) -> void:
    if active:return
    # A street camera or notebook selection takes over the same one-page cache.
    set_process(false)
    var index:=Logbook.PAGES.find(page)
    if index<0:
        loader.prepare()
        return
    var entry:=Kit.file(index)
    var finished:bool=game.state.research.negatives.closed(index)
    loader.prepare(entry.street,entry.film if finished else "")


func begin(page:String,back:Callable) -> void:
    if active:return
    episode=Logbook.PAGES.find(page)
    if episode<0 or game.state.research.negatives.closed(episode):
        back.call()
        return
    account=Kit.file(episode)
    journal=game.state.research.negatives
    _return=back
    active=true
    _delay=0
    _install()
    var saved:Dictionary=journal.recalled(episode)
    var route:Array=saved.get("notes",[])
    slot=journal.next_slot(episode)
    var visits:=int(saved.get("stops",route[0] if not route.is_empty() else 0))
    step=clampi(visits,0,room.stages.get_child_count()) if slot==2 else 0
    if slot==3 or journal.flags(episode)>=Logbook.TESTED:step=room.stages.get_child_count()
    for i in mini(step,room.stages.get_child_count()):
        var lever=room.stages.get_child(i).get_node_or_null("Mover")
        if lever:lever.finish()
    _report=int(saved.get("report",-1))
    # 예전 분기선 풀이 직후에 저장한 기록에도 새 선로 문제를 요구하지 않는다.
    if episode==0 and _report==2:_report=-1
    _project(true)
    if _report>=0:
        _observation()
    elif journal.path(episode)<0:
        choice=0
        _read(_testimony(account.start,account.admitted,2),_choose)
    elif journal.flags(episode)==Logbook.DECIDED:
        _closing()
    elif slot==3:
        _argue()
    elif int(saved.get("page",-1))==slot and _ready_for_kit():
        _open()
    else:
        _walk()


func replay(page:String,back:Callable) -> void:
    if active:return
    var index:=Logbook.PAGES.find(page)
    if index<0 or not game.state.research.proved(page) or not game.state.research.negatives.closed(index):
        if back.is_valid():back.call()
        return
    episode=index
    account=Kit.file(episode)
    journal=game.state.research.negatives
    _return=back
    active=true
    replaying=true
    _delay=0.0
    _report=-1
    slot=3
    _install()
    step=room.stages.get_child_count()
    _project(true)
    _closing()


func glimpse(chapter:int,back:Callable) -> void:
    if active:return
    var data=game.state.research
    if not data.crossings.ready(chapter,data.negatives):return
    active=true
    part=Part.GLIMPSE
    episode=-1
    _delay=0.
    _suspend()
    room=projection.instantiate()
    $Set.add_child(room)
    room.project(self,chapter,back)


func release_glimpse(after:Callable) -> void:
    _uninstall()
    if after.is_valid():after.call()
    else:game._field(game.goal())


func _suspend() -> void:
    set_process(false)
    game.survey.cancel()
    game._resolution(null)
    var hero=game.hero
    var camera:Camera2D=hero.get_node("Follow")
    _where={"point":hero.position,"facing":hero.facing,"owl":game.owl.position,"wind":hero.wind,
        "velocity":hero.velocity,"emitting":hero.get_node("Gazette").emitting,"pause":game.street.process_mode,
        "right":camera.limit_right,"left":camera.limit_left,"top":camera.limit_top,"bottom":camera.limit_bottom,
        "offset":camera.offset,"zoom":camera.zoom}
    _former.clear()
    # 거리의 양쪽 경계는 무한 평면이다. 숨기는 동안 동시에 충돌을 멈춘다.
    game.street.process_mode=Node.PROCESS_MODE_DISABLED
    for node in [game.street,game.get_node("Echo"),game.get_node("Cable"),
            game.get_node("Effects/Rays"),game.get_node("Effects/Light"),hero.get_node("Trail"),hero.get_node("Air"),
            game.growth.get_node("Overlay"),game.growth.get_node("Rifts"),game.growth.get_node("Salvage"),
            game.growth.get_node("Postbox"),game.growth.get_node("Pulse"),
            game.growth.get_node("Visuals/Crowd"),game.growth.get_node("Visuals/Weather"),
            game.growth.get_node("Visuals/Lectern"),game.growth.get_node("Visuals/Cloudbank"),
            game.growth.get_node("Visuals/Viaduct")]:
        _former[node]=node.visible
        node.hide()
    game._mode(game.Mode.INQUIRY)


func _install() -> void:
    _suspend()
    var hero=game.hero
    var camera:Camera2D=hero.get_node("Follow")
    var scene:PackedScene=loader.take(account.street)
    room=scene.instantiate()
    $Set.add_child(room)
    marks=room.get_node("Marks")
    camera.limit_left=0
    camera.limit_right=roundi(room.stage_width)
    camera.limit_top=0
    camera.limit_bottom=900
    camera.offset=Vector2.ZERO
    camera.zoom=Vector2.ONE
    var from:Vector2=room.get_node("Start").position
    var saved:Dictionary=journal.recalled(episode)
    from.x=clampf(float(saved.get("x",from.x)),140.0,room.stage_width-140.0)
    hero.position=from
    hero.wind=0
    hero.get_node("Gazette").emitting=false
    hero.velocity=Vector2.ZERO
    hero.arrive()
    hero.facing=-1.0 if room.get_node("Visitor").position.x<from.x else 1.0
    game.owl.position=hero.position+Vector2(129,-182)
    game.owl.reset_flight()
    camera.reset_smoothing()
    camera.force_update_scroll()
    room.eye(clampf(camera.get_screen_center_position().x-800,0,room.stage_width-1600))
    room.get_node("Dust").visible=game.state.has("GFX_02")
    game.music.cue(&"travel")


func _uninstall() -> void:
    if part==Part.FILM:
        $Note.stop()
        game.get_node("PixelLayer/Optics").handoff(Vector2.ZERO,0.,0.)
    active=false
    replaying=false
    game.hud.picture_open=false
    part=Part.WALK
    _confirm_left=0.0
    bag.show_confirm_ready(1.0)
    _delay=0
    way.hide()
    targets.hide()
    still.clear()
    loader.prepare()
    bag.dismiss(true)
    game.hud.clear()
    var hero=game.hero
    var camera:Camera2D=hero.get_node("Follow")
    $Set.remove_child(room)
    room.queue_free()
    room=null
    marks=null
    game.street.process_mode=_where.pause
    game._resolution(null)
    for item in _former:
        if is_instance_valid(item):item.visible=_former[item]
    _former.clear()
    camera.limit_left=_where.left
    camera.limit_right=_where.right
    camera.limit_top=_where.top
    camera.limit_bottom=_where.bottom
    camera.offset=_where.offset
    camera.zoom=_where.zoom
    hero.position=_where.point
    hero.velocity=_where.velocity
    hero.wind=_where.wind
    hero.facing=_where.facing
    hero.get_node("Gazette").emitting=_where.emitting
    hero.arrive()
    if episode==7:game.owl.perch_time=0.0
    game.owl.position=_where.owl
    game.owl.reset_flight()
    camera.reset_smoothing()
    camera.force_update_scroll()
    game._mode(game.Mode.INQUIRY)
    if _refresh_witness:
        _refresh_witness=false
        game._visuals()
    account=null
    model=null
    debate=null


func _leave() -> void:
    _remember(true)
    _return=Callable()
    _uninstall()
    game._field(game.goal())


func _remember(now:=false) -> void:
    if not active:return
    if slot>=0 and journal.available(episode,slot):
        var prior:Dictionary=journal.recalled(episode)
        if part==Part.INSTRUMENT and model:prior=model.snapshot()
        if part==Part.CLAIM and debate:prior=debate.snapshot()
        prior.x=clampi(roundi(game.hero.position.x),0,65535)
        prior.stops=step
        if _report>=0:prior.report=_report
        else:prior.erase("report")
        journal.remember(episode,slot,prior)
    if now:
        _delay=0.0
        game.save_now()
    else:
        _delay=autosave_delay


func _read(lines:String,after:Callable) -> void:
    part=Part.READING
    way.hide()
    targets.hide()
    if bag.visible:bag.dismiss()
    game._say(lines,after,null,false,&"dome" if episode==8 else &"")


func _choose() -> void:
    _protect_choice()
    part=Part.INVEST
    game._mode(game.Mode.INQUIRY)
    bag.invest(account,episode,journal,choice,_can_challenge())
    bag.appear()


func _can_challenge() -> bool:
    return game.challenge_open() and game.chapter.challenge_until==Logbook.PAGES[episode]


func resume_channels() -> void:
    if game.has("challenged"):
        _refresh_witness=true
    _choose()


func _protect_choice() -> void:
    # 대사를 넘긴 키는 버리되 진입 시점부터 한 번만 보호한다.
    _confirm_left=choice_pause
    bag.show_confirm_ready(0.0)


func _invest() -> void:
    if not journal.choose(episode,choice):return
    slot=choice
    game.music.cue(&"restore")
    bag.dismiss()
    _walk()
    _remember(true)


func _walk() -> void:
    part=Part.WALK
    slot=journal.next_slot(episode)
    game._mode(game.Mode.INQUIRY)
    game.hero.can_move=true
    _project()
    marks.visible=true
    _show_guide(0)
    if slot<2 and not journal.recalled(episode).has("page"):
        game.hud.hint("%s    ·    %s     L   관측 열기"%[Logbook.CHANNELS[Logbook.BRANCHES[episode][slot]],account.channels[slot]],3.4)
    elif slot==2 and step==0:
        game.hud.hint(marks.intent,2.4)


func _project(fast:=false) -> void:
    room.arrange(slot==2,step,fast)
    if journal.flags(episode)>=Logbook.BOTH and room.resident:
        room.get_node("Visitor").position=room.get_node("WitnessPlace").position
    if episode==7:
        room.reveal(_report==0 or step>0,fast)
        room.get_node("Reflections").mark(step,fast)
    if episode==8:
        room.get_node("Horizon").material.set_shader_parameter("raised",float(step)/room.stages.get_child_count())


func _ready_for_kit() -> bool:
    return slot!=2 or step>=room.stages.get_child_count()


func goal() -> Node2D:
    if slot==2 and not _ready_for_kit():
        return room.stages.get_child(step)
    return room.station.get_child(slot)


func _show_guide(delta:float) -> void:
    var target:=goal()
    var tool:=_ready_for_kit()
    var caption:String=account.stations[slot] if tool else target.caption
    var anchor:=target.get_global_transform_with_canvas().origin
    var close:=_near(target)
    marks.refresh(target,slot,step,game.hero,delta)
    if not tool and close and (target.action==0 or target.action==2 and (game.hero.crouched or not game.hero.mobility)):
        _cross()
        return
    targets.show()
    ground.position=anchor-ground.size*.5
    # Direction markers guide the approach. Only a reachable item takes a click.
    ground.visible=close and (tool or target.action==1)
    object_hit.visible=close and tool
    var hint:=anchor+Vector2(0,-289)
    if tool:
        var icon:Sprite2D=target.get_node("Icon")
        var ink:Rect2=icon.get_global_transform_with_canvas()*icon.get_rect()
        # Small traces keep a comfortable hit area centred on the evidence.
        object_hit.size=ink.size.max(object_hit.custom_minimum_size)
        object_hit.position=ink.get_center()-object_hit.size*.5
        # The brass circle is where Nora stands. Point the prompt at the
        # actual instrument, which is on the table beside her and Otto.
        hint.x=ink.get_center().x
        hint.y=minf(hint.y,ink.position.y-8)
    marks.hovered=ground.visible and get_viewport().gui_get_hovered_control() in [ground,object_hit]
    if close:
        way.hide()
        game.hud.nearby(("S   " if not tool and target.action==2 else "E   ")+caption,hint)
    else:
        game.hud.prompt.hide()
        if anchor.x<117 or anchor.x>1483:
            way.point(anchor,caption,_approach(target),game.hud.motion.enabled)
        else:
            way.hide()


func _inspect_here() -> void:
    if not active or part!=Part.WALK or game.survey.active or not can_process() or not game.hero.can_move:
        return
    var node:=goal()
    if _near(node) and (_ready_for_kit() or node.action==1):
        _inspect()


func _approach(node:Node2D) -> float:
    var margin:float=room.reach if _ready_for_kit() or node.action!=0 else room.pass_range
    return absf(game.hero.position.x-node.position.x)-margin


func _near(node:Node2D) -> bool:
    return _approach(node)<=0 and absf(game.hero.position.y-node.position.y)<155


func _inspect() -> void:
    var node:=goal()
    if not _near(node):
        var focus:=node.get_global_transform_with_canvas().origin
        way.point(focus,account.stations[slot] if _ready_for_kit() else node.caption,_approach(node),game.hud.motion.enabled)
        return
    if _ready_for_kit():
        node.wind()
        _open()
    elif node.action!=2 or game.hero.crouched or not game.hero.mobility:
        _cross()


func _cross() -> void:
    var node:=goal()
    var mover=node.get_node_or_null("Mover")
    if mover:mover.wind()
    marks.punch(node.position)
    way.hide()
    targets.hide()
    game.hud.prompt.hide()
    step+=1
    _project()
    var sound:String=["roll","water","glass","phase","pressure","wire","wake","rain","press"][episode]
    if episode==3 and step==room.stages.get_child_count():
        game.music.cue(&"secret")
    $Note.play_sample(sound)
    _remember(true)


func _open() -> void:
    if episode==0 and slot==2:
        # 두 기록을 모은 뒤에는 작업대에서 곧바로 증거를 대조한다.
        if not journal.step(episode,slot):return
        way.hide()
        targets.hide()
        _argue()
        _remember(true)
        return
    part=Part.INSTRUMENT
    way.hide()
    targets.hide()
    game._mode(game.Mode.INQUIRY)
    model=Kit.instrument(episode,slot,journal.recalled(episode))
    if episode==0 and slot==1:
        $Note.prepare_sample("wet_boots")
    bag.measure(model)
    bag.get_node("Counter").text=_ordinal()
    bag.appear()
    _remember()
    game.music.cue(&"fit")

func _ordinal() -> String:
    if slot==2:return "교차 검증"
    return "첫 기록" if journal.path(episode)==slot else "둘째 기록"


func _measure(code:int) -> void:
    var tested:bool=model.input(code)
    if not model.changed:return
    if not $Note.play_sample(model.sound):
        game.music.cue(&"error" if model.fault else &"select")
    if tested:
        if not journal.step(episode,slot):return
        _report=slot
        part=Part.RESULT
        _result_left=result_hold
        bag.develop(model,_ordinal(),result_hold)
        model=null
        slot=journal.next_slot(episode)
        _remember(true)
        # 성공음이 10시 21분의 첫 바퀴를 덮지 않게 한다.
        if _report!=1 or episode!=0:
            game.music.cue(&"restore" if journal.flags(episode) in [1,2] else &"fit")
        _project()
        return
    bag.measure(model,code in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE])
    bag.get_node("Counter").text=_ordinal()
    _remember()


func _observation() -> void:
    marks.punch(room.station.get_child(_report).position)
    _read(account.get(["a","b","c"][_report]),_after_measure)


func _after_measure() -> void:
    _report=-1
    _remember()
    if slot==3:_argue()
    else:_walk()


func _argue() -> void:
    if part in [Part.READING,Part.WALK]:_protect_choice()
    part=Part.CLAIM
    loader.prepare("",account.film)
    slot=3
    game._mode(game.Mode.INQUIRY)
    debate=Debate.new()
    debate.open(account,episode,journal.recalled(episode))
    bag.debate(debate)
    bag.appear()


func _answer(code:int) -> void:
    match code:
        KEY_LEFT,KEY_A,KEY_W,KEY_UP:debate.move(-1)
        KEY_RIGHT,KEY_D,KEY_S,KEY_DOWN:debate.move(1)
        KEY_X,KEY_BACKSPACE:debate.back()
        KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE:
            if debate.submit():
                if debate.challenge():
                    _remember(true)
                    _read(debate.objection(),_argue)
                elif journal.step(episode,3):
                    game.save_now()
                    _closing()
                return
        _:return
    game.music.cue(&"select" if debate.message.is_empty() else &"error")
    bag.debate(debate)
    _remember()


func _testimony(lines: String, reply: String, at: int) -> String:
    if reply.is_empty() or not game.record.has("%d:challenged"%Logbook.DISTRICTS[episode]):
        return lines
    var script_lines := lines.split("\n")
    script_lines[at] = reply
    return "\n".join(script_lines)


func _closing() -> void:
    if bag.visible:bag.dismiss()
    part=Part.FILM
    way.hide()
    marks.hide()
    var lines:=_testimony(account.finish,account.admitted_end,account.admitted_line)
    _cut=account.focus_line+1
    if not replaying and account.deep and not account.reply.is_empty():
        var last: Resource=account.further[-1] if account.further else account
        lines=last.reply+"\n"+lines
        _cut+=last.reply.count("\n")+1
    if not replaying:
        game.music.cue(&"success")
    if room.exchange:
        _former[game.hero.art]=game.hero.art.visible
        game.hero.art.hide()
        room.resident.hide()
        if game.state.rank()>=3:
            # 손이 닿는 한 프레임에서 합성을 기다리지 않도록 준비된 음을 재생한다.
            room.exchange.contact.connect(room.exchange.get_node("Brass").play)
        room.exchange.stage(game,loader.take(account.film))
        game._say(lines,_file,null,false,&"exchange")
    else:
        if replaying:_cut=1
        game._say(lines,_file,null,false,&"dome" if episode==8 else &"")
    _perform(0.0)


func _perform(delta:float) -> void:
    if room.exchange:
        if room.exchange.follow_line(game.hud._line_number-_cut,delta):
            game.music.cue(&"reveal")
    elif not still.visible and game.hud._line_number>=_cut:
        game.music.cue(&"reveal")
        game.hud.picture_open=true
        still.roll(loader.take(account.film),game.state.motion_stage(),Logbook.PAGES[episode])


func _file() -> void:
    if not replaying:
        journal.file(episode)
        game.save_now()
    var callback:=_return
    _return=Callable()
    _uninstall()
    if callback.is_valid():callback.call()
    else:game._field(game.goal())


func tick(delta:float) -> void:
    if part==Part.GLIMPSE:
        room.tick(delta)
        return
    if _confirm_left>0:
        _confirm_left=maxf(0.0,_confirm_left-delta)
        bag.show_confirm_ready(1.0-_confirm_left/choice_pause)
    if _delay>0:
        _delay=maxf(_delay-delta,0.0)
        if _delay==0:game.save_now()
    if part==Part.FILM:_perform(delta)
    var cam:Camera2D=game.hero.get_node("Follow")
    var left:=clampf(cam.get_screen_center_position().x-800.0,0.0,room.stage_width-1600.0)
    room.tick(game,delta,left)
    game.owl.follow(delta,game.hero,room.companion_offset(game),Vector2(100,room.stage_width-100),
            game.state.owl_moving(),game.hud.talk,false)
    if episode==7: room.get_node("Reflections").illuminate(game.owl,game.hero,delta)
    if part==Part.WALK and not game.survey.active:_show_guide(delta)
    elif part==Part.RESULT:
        _result_left-=delta
        if _result_left<=0.0:_observation()


func _point(i:int) -> void:
    match part:
        Part.INVEST:
            choice=i
            bag.invest(account,episode,journal,choice,_can_challenge())
        Part.INSTRUMENT:
            model.cursor=clampi(i,0,model.rows().size()-1)
            bag.measure(model)
            bag.get_node("Counter").text=_ordinal()
        Part.CLAIM:
            if debate.question==3 and not debate.cross:return
            # Moving the mouse over a row must not clear a failed proof's explanation.
            debate.cursor=clampi(i,0,debate.choices().size()-1)
            bag.debate(debate)


func _revise(index:int) -> void:
    if not active or part!=Part.CLAIM or debate.question!=3 or debate.cross:
        return
    debate.select(index)
    bag.debate(debate)
    game.music.cue(&"select")
    _remember()


func key(code:int) -> void:
    if not active or part in [Part.READING,Part.FILM,Part.GLIMPSE]:return
    if part==Part.RESULT:
        if code in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_ESCAPE]:_observation()
        return
    if code==KEY_ESCAPE:
        if part==Part.INSTRUMENT:
            _remember(true)
            model=null
            bag.dismiss()
            _walk()
        else:
            _leave()
        return
    var ok:=code in [KEY_E,KEY_ENTER,KEY_KP_ENTER]
    if _confirm_left>0 and part in [Part.INVEST,Part.CLAIM] and (ok or code==KEY_SPACE):
        return
    match part:
        Part.WALK:
            if ok:_inspect()
            if code==KEY_N:_leave()
        Part.INVEST:
            if code==KEY_F and _can_challenge():
                part=Part.READING
                bag.dismiss(true)
                game.start_challenge()
            elif code in [KEY_A,KEY_D,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_W,KEY_S]:
                _point(1-choice)
                game.music.cue(&"select")
            elif ok or code==KEY_SPACE:_invest()
        Part.INSTRUMENT:_measure(code)
        Part.CLAIM:_answer(code)


func handle(event:InputEvent) -> void:
    if Bindings.back_click(event):
        get_viewport().set_input_as_handled()
        if part == Part.GLIMPSE:
            room.handle(Bindings.shortcut(KEY_ESCAPE))
        else:
            key(KEY_ESCAPE)
        return
    if part==Part.GLIMPSE:
        room.handle(event)
        return
    if event is InputEventKey and event.pressed and not event.echo:
        key(Bindings.code(event))
    if event is InputEventMouseButton and event.pressed and part!=Part.WALK:
        if part == Part.INSTRUMENT and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
            var row: int = bag.row_at(event.position)
            if row >= 0:
                get_viewport().set_input_as_handled()
                model.cursor = row
                key(KEY_A if event.button_index == MOUSE_BUTTON_WHEEL_UP else KEY_D)
                return
        if event.button_index==MOUSE_BUTTON_WHEEL_UP:key(KEY_W)
        if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:key(KEY_S)
