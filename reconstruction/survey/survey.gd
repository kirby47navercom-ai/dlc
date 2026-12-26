extends Node
const Bindings := preload("res://interface/keys/bindings.gd")
const Pointer := preload("res://interface/keys/pointer.gd")
## L은 조사 필름에서 고친 감각만 부른다. 도시와 재연 모두 같은 카메라와 인물을 쓴다.
const Book=preload("res://reconstruction/log.gd")
const FILES=preload("res://casework/files.tres")
const RECALL:=[-1,0,1,2,5,7,8]
const PROOFS:=["hat","pause","replace","cups","paper","boots","consent"]
const NEEDLES:=["모자","서지 않았어요","어제","벽 뒤","같은 판","혼자","모두"]
@export_group("관측 범위")
@export_range(0,32,1,"suffix:px") var caption_margin:=9.0
@export_range(.06,.8,.01,"suffix:s") var hold_time:=.28
@export_range(80,1200,10,"suffix:px/s") var slide_speed:=800.0
@export_range(.04,.65,.01,"suffix:s") var refocus_time:=.18
@export var distances:=PackedVector2Array([Vector2.ZERO,Vector2(382,436),Vector2(875,930),Vector2(1470,2160)])
@export_group("시간과 배면")
@export_range(1,6,.1,"suffix:s") var seconds:=3.0
@export_range(.06,.5,.01,"suffix:s") var interval:=.125
@export var plates:Array[Texture2D]
@export var event_marks:PackedStringArray
@export var pane_scene:PackedScene
@onready var game=get_parent()
var veil:CanvasLayer
var trace:Control
var card:Panel
var bar:Panel
var caption:Panel
@onready var camera:Camera2D=game.get_node("Detective/Follow")
var active:=false
var side:=0
var rank:=0
var opened:Array[int]=[]
var ranks:=[0,0,0,0,0]
var anchor:Node2D
var base:=Vector2.ZERO
var pan:=Vector2.ZERO
var _nudge := Vector2.ZERO
var _nudge_left := 0.0
@export_range(0.1,0.5,0.01) var pointer_pan_seconds := 0.22
var clock:=0.0
var focused:=false
var elapsed:=0.0
var frames:Array[Dictionary]=[]
var home:Vector2
var _since:=0.0
var _restore:Tween
var _held:=false
var _changed:={}
var _space_id:=0
var _point:Vector2
var _back:=false
var _preferred:=-1
var pin:=-1.
var wave_archive:Array[Dictionary]=[]
var latch:=Vector2.INF
var quiet:=false
var roaming:=false
var suspended:=false
var transparency:=0
var _art_phase:=0.
var _citation:=false
var _line:=0
var _target:Node2D
var _move:Tween


## Keep recording the last few seconds of the street even before opening
## the lens. Only the glass, captions and command strip can wait.
func _ensure_pane() -> void:
    if veil:return
    veil=pane_scene.instantiate()
    veil.hide()
    add_child(veil)
    trace=$Pane/Traces
    card=$Pane/Ticket
    bar=$Pane/Bar
    caption=$Pane/Words
    for command in bar.get_node("Line").get_children():
        command.clickable = true
        command.activated.connect(_click_command)
    _point=card.position
    trace.view=self
    trace.mouse_filter=Control.MOUSE_FILTER_IGNORE
    $Pane/Glass.material=$Pane/Glass.material.duplicate()
    $Pane/Proof.material=$Pane/Proof.material.duplicate()


func _notification(what:int) -> void:
    if what==NOTIFICATION_APPLICATION_FOCUS_OUT and active:
        cancel()


func _walking() -> bool:
    var investigation=game.reconstruction
    return (investigation.active and investigation.part==investigation.Part.WALK
        and game.mode==game.Mode.INQUIRY) or (not investigation.active and game.mode==game.Mode.FIELD
        and game.growth._mail<=0.0 and not game.film_paused)


func _click_command(code: int) -> void:
    if not active or not can_process():
        return
    if code in [KEY_A, KEY_D, KEY_W, KEY_S]:
        if not roaming:
            _nudge = {KEY_A: Vector2.LEFT, KEY_D: Vector2.RIGHT, KEY_W: Vector2.UP, KEY_S: Vector2.DOWN}[code]
            _nudge_left = pointer_pan_seconds
        return
    handle(Bindings.shortcut(code))


func handle(event:InputEvent) -> bool:
    if active:
        if event is InputEventMouseButton and event.pressed:
            if event.button_index==MOUSE_BUTTON_WHEEL_UP:cycle(-1)
            elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:cycle(1)
            elif event.button_index==MOUSE_BUTTON_RIGHT:stop()
            elif event.button_index==MOUSE_BUTTON_LEFT and not Pointer.contains(bar,event.position):
                listen()
        if event is InputEventKey:
            var k:int=Bindings.code(event)
            if not event.pressed:
                if k==KEY_L and _held:
                    if elapsed>=hold_time:stop()
                    _held=false
            elif not event.echo:
                match k:
                    KEY_TAB:cycle(-1 if Input.is_action_pressed(&"sprint") else 1)
                    KEY_ESCAPE,KEY_L:stop()
                    KEY_F:apply_perk()
                    KEY_R:
                        if can_freeze():
                            suspended=not suspended
                            _actions()
                            $Note.play_sample("mute")
                    KEY_SPACE when roaming:pass  # 걷는 중에는 점프만 한다.
                    KEY_ENTER,KEY_E,KEY_SPACE,KEY_KP_ENTER:listen()
        return true
    if not event is InputEventKey or not event.pressed or event.echo:return false
    var key:int=Bindings.code(event)
    if key!=KEY_L or not _walking() or not game.hero.can_move:return false
    if game.state.research.negatives.entries.is_empty():return false
    if not game.hero.is_on_floor():
        game.hud.explain("땅에 서서 관측한다.")
        return true
    start()
    return active


func start() -> void:
    opened.clear()
    var data=game.state.research.negatives
    for i in ranks.size():
        ranks[i]=data.rank(i)
        if ranks[i]>0:opened.append(i)
    if opened.is_empty():return
    _ensure_pane()
    _cancel_pan()
    base=camera.offset
    home=camera.get_screen_center_position()
    pan=Vector2.ZERO
    clock=0
    elapsed=0
    _held=true
    active=true
    _back=game.reconstruction.active
    game.hero.can_move=false
    game.hud.prompt.hide()
    game.hud.notice.hide()
    for item in [game.growth.get_node("Overlay"),game.growth.get_node("Pulse"),game.reconstruction.get_node("Field")]:
        _veil(item,0.0)
    if not _back:game.growth.get_node("Guide").cancel()
    veil.show()
    if heard():
        _line=mini(_phrases().size()-1,[0,1,0,1,1,1,1][game.zone])
    if _back:
        var slot:int=game.reconstruction.slot
        if slot<2:_preferred=Book.BRANCHES[game.reconstruction.episode][slot]
    elif game._nearest() and game._nearest().name==&"NPC" and heard():
        _preferred=Book.VOICE
    if _preferred not in opened:_preferred=opened[0]
    _pick(_preferred)
    $Note.play_sample("blink")


func _veil(item,alpha:float) -> void:
    if not item or _changed.has(item):return
    if item is CanvasLayer:
        _changed[item]=item.visible
        item.hide()
        return
    _changed[item]=item.modulate.a
    item.modulate.a*=alpha


func _clear() -> void:
    for item in _changed:
        if not is_instance_valid(item):continue
        if item is CanvasLayer:item.visible=_changed[item]
        else:item.modulate.a=_changed[item]
    _changed.clear()


func stop() -> void:
    if not active:return
    _close()
    _restore=create_tween()
    _restore.tween_method(_return_offset,camera.offset,base,refocus_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    _restore.tween_callback(_settled)


func _return_offset(value:Vector2) -> void:
    var half:=get_viewport().get_visible_rect().size*.5/camera.zoom
    var origin:=camera.get_screen_center_position()-camera.offset
    var corner:=Vector2(camera.limit_left,camera.limit_top)+half
    var far:=Vector2(camera.limit_right,camera.limit_bottom)-half
    camera.offset=(origin+value).clamp(corner,far.max(corner))-origin


func _settled() -> void:
    camera.offset=base
    _restore=null


func _cancel_pan() -> void:
    if not _restore:return
    _restore.kill()
    _restore=null
    camera.offset=base
    camera.force_update_scroll()


func cancel() -> void:
    if active:
        _close()
        camera.offset=base
        camera.force_update_scroll()
    _cancel_pan()


func _leave_pan() -> void:
    # A camera pan ending with L, Esc or a click must stop at the lens.
    # Roaming already moves the actor and should keep its stride.
    if not roaming:
        for direction: StringName in [&"left", &"right", &"up", &"crouch"]:
            if Input.is_action_pressed(direction):
                Input.action_release(direction)


func _close() -> void:
    _leave_pan()
    _nudge = Vector2.ZERO
    active=false
    veil.hide()
    _held=false
    if quiet:game.music.listen(false)
    quiet=false
    roaming=false
    _clear()
    if _move:_move.kill()
    _target=null
    anchor=null
    game.hero.can_move=_walking()
    if not _back and game.street and game.mode==game.Mode.FIELD:game.growth.dossier.registry.point_out()


func _pick(which:int) -> void:
    _nudge = Vector2.ZERO
    side=which
    _preferred=side
    rank=ranks[side]
    clock=0.0
    focused=false
    roaming=false
    game.hero.can_move=false
    if side==Book.LENS and latch.is_finite() and achieved(2,0):pan=latch
    _citation=achieved(6,1)
    _art_phase=0.
    transparency=0
    suspended=false
    _target=null
    caption.hide()
    $Pane/Glass.material.set_shader_parameter("hue",trace.inks[side])
    $Pane/Proof.hide()
    if not _back:
        var decor:=game.street.get_node_or_null("Decor") as CanvasItem
        if decor:
            if side==Book.LAYER and rank>=2:
                _veil(decor,.32)
            elif _changed.has(decor):
                decor.modulate.a=_changed[decor]
                _changed.erase(decor)
        if side==Book.LAYER and rank>=3 and game.zone<plates.size():
            var episode:int=RECALL[game.zone]
            if episode<0 or game.state.research.negatives.closed(episode):
                $Pane/Proof.texture=plates[game.zone]
                $Pane/Proof.show()
    card.get_node("Title").text=Book.CHANNELS[side]
    card.get_node("Effect").text=trace.names[side][rank-1]
    card.get_node("Level").text="Ⅰ Ⅱ Ⅲ Ⅳ".split(" ")[rank-1]
    card.get_node("Medal").texture=trace.medals[which]
    if _move:_move.kill()
    card.position=_point-Vector2(13,0)
    card.modulate.a=.35
    _move=create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
    _move.tween_property(card,"position",_point,.22)
    _move.tween_property(card,"modulate:a",1.0,.16)
    bar.get_node("Line/Next").visible=opened.size()>1
    _actions()
    _track()


func achieved(ch:int,path:int) -> bool:
    var ledger=game.state.research.crossings
    return ledger.restored(ch,path)


func can_freeze() -> bool:
    return side in [Book.TIME,Book.LAYER] and achieved(4,1)


func _perk_title() -> String:
    match side:
        Book.SOUND:
            if achieved(2,1):return "잡음 복귀" if quiet else "잡음 낮추기"
        Book.TIME:
            if achieved(1,0):return "핀 풀기" if pin>=0 else "시각 고정"
        Book.LENS:
            if achieved(2,0):return "걸쇠 풀기" if latch.is_finite() else "시점 고정"
        Book.VOICE:
            if achieved(6,1) and heard():return "원문 접기" if _citation else "원문 병기"
        Book.LAYER:
            if not _back and achieved(6,0):return "시점 이동" if roaming else "보며 걷기"
    return ""


func apply_perk() -> void:
    if _perk_title().is_empty():return
    match side:
        Book.SOUND:
            quiet=not quiet
            game.music.listen(quiet)
            if quiet:_veil(game.get_node("Effects/Rays"),.06)
            else:_replace_light()
        Book.TIME:pin=-1.0 if pin>=0 else fposmod(clock*.43,1.0)
        Book.LENS:latch=Vector2.INF if latch.is_finite() else pan
        Book.VOICE:
            _citation=not _citation
            _track()
        Book.LAYER:
            if not game.hero.is_on_floor():return
            _leave_pan()
            roaming=not roaming
            pan=Vector2.ZERO
            _target=null
            game.hero.can_move=roaming
    $Note.play_sample("glass")
    _actions()


func _replace_light() -> void:
    var rays=game.get_node("Effects/Rays")
    if _changed.has(rays):
        rays.modulate.a=_changed[rays]
        _changed.erase(rays)


func _actions() -> void:
    var name_:=_perk_title()
    bar.get_node("Line/Use").visible=not name_.is_empty()
    bar.get_node("Line/Use").caption=name_
    bar.get_node("Line/Pause").visible=can_freeze()
    bar.get_node("Line/Pause").caption="시차 재생" if suspended else "시차 정지"
    bar.get_node("Line/Pan").visible=ranks[Book.LENS]>0
    bar.get_node("Line/Pan").caption="걷기" if roaming else "시점"
    bar.get_node("Line/Pan").clickable=not roaming
    bar.get_node("Line/Height").visible=ranks[Book.LENS]>0 and not roaming
    var do_it=["다시 듣기","재생" if focused else "멈추기","다음 발판","다음 증언","겹쳐 보기" if not focused else "한 겹 걷기"]
    if achieved(3,1):do_it[Book.LAYER]=["반겹 고정","걷어 내기","겹쳐 보기"][transparency]
    if achieved(1,1):do_it[Book.SOUND]="파문 기록"
    bar.get_node("Line/Sample").assign("E",do_it[side])
    bar.get_node("Line/Sample").visible=side!=Book.LENS or not _back
    var width:float=bar.get_node("Line").get_combined_minimum_size().x+52.0
    bar.size.x=width
    bar.position.x=800-width*.5


func cycle(by:int) -> void:
    if opened.size()<2:return
    _pick(opened[posmod(opened.find(side)+by,opened.size())])
    game.music.cue(&"select")


func listen() -> void:
    match side:
        Book.SOUND:
            clock=0.0
            $Note.play_sample("weight"+str(load_index(anchor)))
            if achieved(1,1) and anchor:
                wave_archive.append({"world":anchor.global_position,"value":load_index(anchor)})
                if wave_archive.size()>2:wave_archive.pop_front()
        Book.TIME:
            focused=not focused
            _actions()
            $Note.play_sample("mute" if focused else "spool")
        Book.LENS:
            if _back:return
            var target:=next_waypoint()
            if target:
                _target=target
                game.music.cue(&"select")
        Book.VOICE:
            _line=(_line+1)%maxi(1,_phrases().size())
            _track()
            $Note.play_sample("phase")
        Book.LAYER:
            if achieved(3,1):
                transparency=posmod(transparency+1,3)
                focused=transparency==2
            else:focused=not focused
            _actions()
            $Note.play_sample("glass")


func next_waypoint() -> Node2D:
    var nearest:Node2D
    var best:=INF
    for record in game.roofs.get_node("Records").get_children():
        if not record.available:continue
        var d:float=record.global_position.distance_to(game.hero.position)
        if game.growth.dossier.registry.tracking==record.id:d=0.0
        if d<best:
            best=d
            nearest=game.roofs.toward(record.id,game.hero)
    if nearest:return nearest
    for deck in game.roofs.get_node("Decks").get_children():
        var d:float=deck.global_position.distance_to(game.hero.position)
        if d<best and d>80.0:
            best=d
            nearest=deck
    return nearest


func load_index(item:Node2D) -> int:
    if rank<2 or not item:return 1
    if _back:
        return 8 if item.get_index()==2 else 0
    if str(item.name) in ["rail","scale","reverse","Archive","Lift","chest"]:return 8
    if item.name==&"a" and game.zone in [2,6]:return 0 if game.zone==2 else 8
    return 0 if item.name==&"b" else 3


func candidates() -> Array:
    if _back:
        return game.reconstruction.room.station.get_children()
    return game.points.get_children()


func allowed(item:Node2D) -> bool:
    if not item.visible:return false
    if _back:return true
    return item.destination<0 and item.name!=&"Seat" and (game._needs(str(item.name)).is_empty()
            or game.has(str(item.name).to_lower()))


func heard() -> bool:
    return not _back and game.has("npc") and game.zone>0


func _phrases() -> PackedStringArray:
    if _back or not heard():return []
    var lines:=PackedStringArray()
    var source:String=game.chapter.talk
    for line in source.split("\n",false):
        var who:=line.get_slice("|",0).trim_prefix("!").get_slice("@",0)
        if who==game.chapter.speaker:lines.append(line.get_slice("|",1))
    return lines


func _track() -> void:
    var best:=INF
    anchor=null
    var center:=camera.get_screen_center_position()
    for item:Node2D in candidates():
        if not allowed(item):continue
        var d:=item.global_position.distance_to(center+Vector2(0,225))
        if side==Book.VOICE and item.name==&"NPC" and d<880.0:d-=900.0
        if d<best:
            best=d
            anchor=item
    if side==Book.VOICE:
        var speeches:=_phrases()
        caption.visible=not speeches.is_empty() and anchor!=null and anchor.name==&"NPC"
        if caption.visible:
            var line:=speeches[posmod(_line,speeches.size())]
            caption.get_node("Speaker").text=game.chapter.speaker
            caption.get_node("Claim").text=line
            if rank>=2:
                var phrase:String=NEEDLES[game.zone]
                caption.get_node("Claim").text=line.replace(phrase,"[color=#a3301a][b]"+phrase+"[/b][/color]")
            var united:bool=rank>=3 and game.state.research.proved(PROOFS[game.zone])
            var evidence:Label=caption.get_node("Evidence")
            evidence.visible=united
            if united:evidence.text=FILES.page(PROOFS[game.zone]).finding
            var quoted:bool=united and _citation and game.has("a")
            var original:Label=caption.get_node("Original")
            original.visible=quoted
            if quoted:
                var note:String=game.chapter.clues[0].get_slice("\n",0).get_slice("|",1)
                if game.zone==4 and game.state.research.proved("paper"):
                    var report:Resource=preload("res://reconstruction/files/paper.tres")
                    note="    ·    ".join([report.original[0],report.original[2],report.original[4]])
                original.text="원문    "+note
            var last:Control=original if quoted else (evidence if united else caption.get_node("Claim"))
            caption.size.y=last.get_rect().end.y+caption_margin


func _record(dt:float) -> void:
    _since+=dt
    if _since<interval:return
    _since=fmod(_since,interval)
    var sprite:AnimatedSprite2D=game.hero.clip
    var owl:Sprite2D=game.owl
    var art:=sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame)
    var rect:=Rect2(sprite.offset-art.get_size()*.5 if sprite.centered else sprite.offset,art.get_size())
    if sprite.flip_h:rect.size.x*=-1
    frames.append({"pos":game.hero.global_position,"texture":art,
        "xf":sprite.global_transform,"rect":rect,"owl":owl.global_position,"eye":owl.texture,
        "bird":owl.global_transform,"shape":owl.get_rect(),"flick":owl.flip_h})
    while frames.size()>ceili(seconds/interval):frames.pop_front()


func tick(dt:float) -> void:
    var source:Node=game.reconstruction.room if game.reconstruction.active else game.street
    if not source:return
    if source.get_instance_id()!=_space_id:
        _space_id=source.get_instance_id()
        frames.clear()
        pin=-1.
        wave_archive.clear()
        latch=Vector2.INF
        _since=0.0
        _line=0
    if not active:
        if _walking() and game.state.research.negatives.entries.size()>0:_record(dt)
        return
    elapsed+=dt
    if not _walking():
        cancel()
        return
    var axis:=Input.get_vector("left","right","up","crouch")
    if not _nudge.is_zero_approx():
        _nudge_left = maxf(0, _nudge_left - dt)
        if not axis.is_zero_approx() or roaming or (_nudge_left <= 0 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
            _nudge = Vector2.ZERO
        else:
            axis = _nudge
    if roaming:axis=Vector2.ZERO
    if not suspended and (not focused or side!=Book.TIME):clock+=dt
    if not suspended:_art_phase+=dt
    var shift:Vector2=distances[ranks[Book.LENS]]
    if not axis.is_zero_approx():
        pan+=axis*slide_speed*dt
        _target=null
    if _target:
        pan=pan.move_toward(_target.global_position-home,dt*slide_speed*1.3)
    var still:=camera.get_screen_center_position()-camera.offset+base
    var half:=get_viewport().get_visible_rect().size*.5/camera.zoom
    var corner:=Vector2(camera.limit_left,camera.limit_top)+half
    var far:=Vector2(camera.limit_right,camera.limit_bottom)-half
    pan=pan.clamp(-shift,shift)
    pan=(still+pan).clamp(corner,far.max(corner))-still
    camera.offset=base+pan
    camera.force_update_scroll()
    _track()
    var spot:=focus()
    var shade:ShaderMaterial=$Pane/Glass.material
    shade.set_shader_parameter("at",spot)
    shade.set_shader_parameter("weight",smoothstep(0.0,.25,elapsed))
    if $Pane/Proof.visible:
        var mask:ShaderMaterial=$Pane/Proof.material
        mask.set_shader_parameter("at",spot)
        var blend:float=.85 if focused else (.5 if transparency==1 else .36)
        mask.set_shader_parameter("weight",smoothstep(0.0,.26,elapsed)*blend)
        mask.set_shader_parameter("phase",_art_phase)
        mask.set_shader_parameter("through",roaming)
        mask.set_shader_parameter("sun",rank>=4)
    trace.queue_redraw()


func focus() -> Vector2:
    var at:=anchor.get_global_transform_with_canvas().origin+Vector2.UP*130 if anchor else Vector2(800,430)
    if not Rect2(-30,-20,1660,940).has_point(at):at=Vector2(800,440)
    if side==Book.LENS:at=Vector2(800,440)
    return at.clamp(Vector2(182,155),Vector2(1418,663))
