extends Node2D
const Bindings := preload("res://interface/keys/bindings.gd")
## 기록에 찍힌 거리 한 구간. 도시의 같은 지형·물건을 꺼내고, 값과 시간은 필름 안에서만 다룬다.
const Test=preload("res://reconstruction/crossings/proof.gd")
const Ledger=preload("res://reconstruction/crossings/ledger.gd")
const Logbook=preload("res://reconstruction/log.gd")
enum Phase { READING, STREET, FOCUS, RESULT }
@export var accounts:Array[Resource]
@export_range(60,225,5,"suffix:px") var reach:=165.
@export_range(0.0,4,.05,"suffix:s") var dwell:=1.4
@export_range(.1,.6,.01,"suffix:s") var unfold:=.23
@export_range(.0,1,.01,"suffix:s") var shutter:=.32
@export var bystanders:=PackedFloat32Array([160,578,0,-164,608])
@export var marker_height:=358.
## 위층 표식을 가리지 않도록 안내지 아래에 화살표가 움직일 자리를 둔다.
@export_range(44.0, 88.0, 1.0, "suffix:px") var marker_gap := 60.0
@onready var trails:=[$Catch/Left,$Catch/Right]
@onready var paper=$Stage/Case
@onready var chart=$Stage/Case/Plate/Reader
@onready var keys=$Stage/Case/Actions/Line
@onready var tint:ColorRect=$Evidence/Light
var game
var director
var cast
var district
var witness:Node2D
var record
var chapter:int
var index:int
var text:Resource
var origin:=Vector2.ZERO
var spots:Array[Vector2]=[]
var station:Array[Node2D]=[]
var started:={}
var clock:=0.
var phase:=Phase.READING
var side:=-1
var nearest:=-1
var model
var _delay:=-1.0
var _busy:=0.0
var _motion:Tween
var _glow:Tween
var _former:=""
var _replay:=false
var _completion:=Callable()
var _open_point:Vector2
var _presenting:=false


func _ready() -> void:
    _open_point=paper.position
    $Catch.hide()
    $Stage.hide()
    $Evidence.hide()
    tint.material=tint.material.duplicate()
    chart.adjusted.connect(_chart_adjusted)
    for key in keys.get_children():key.activated.connect(action)
    for command in [$Catch/Guide/Cancel, $Catch/Guide/Back]:
        command.clickable = true
        command.activated.connect(_guide)
    for i in 2:
        trails[i].get_node("Button").activated.connect(_select.bind(i))


func project(owner_,ch:int,back:Callable) -> void:
    director=owner_
    game=director.game
    chapter=ch
    index=Ledger.CHAPTERS.find(chapter)
    text=accounts[index]
    record=game.state.research.crossings
    started=record.progress(ch)
    _completion=back
    _replay=not record.needed(ch)
    _place()
    game.music.cue(&"travel")
    if int(started.get("pin",0)) in [1,2]:
        side=int(started.pin)-1
        _conversation()
    elif int(started.get("side",2))<2:
        look(int(started.side))
    elif not started.is_empty() or _replay:
        walk()
    else:
        _say(text.start,walk)


func _place() -> void:
    var picture:PackedScene=game.districts[text.district]
    district=picture.instantiate()
    $Street.add_child(district)
    var points:Node=district.get_node("Points")
    var floor_y:float=district.get_node("Street/Ground").position.y
    # 필름은 한 화면 폭으로 고정한다. 하늘은 도시의 원래 폭을 써서 장면 밖이 비지 않게 한다.
    var vista:Sprite2D=district.get_node("Vista")
    var total:float=district.get_node("Street/East").position.x+district.get_node("Street/West").position.x
    var margin:=maxf(0.0,vista.texture.get_width()*vista.scale.x+vista.position.x-1612.0)
    vista.depth=minf(vista.depth,margin/maxf(total-1600.,1.))
    var uses_gallery := false
    for i in 2:
        var target:Node2D=points.get_node(text.spot if i==0 else text.other)
        station.append(target)
        # 필름에서는 노라만 아래쪽 통로로 걷는다. 위층 봉인은 본래의 발판에 둔다.
        uses_gallery = uses_gallery or target.position.y < floor_y
        spots.append(Vector2(target.position.x + text.offsets[i], floor_y))
    origin=spots[0].lerp(spots[1],.5)
    for group in ["Paths","Upper","Square","RedLetter"]:
        var node=district.get_node_or_null(group)
        if node:
            node.visible = group == "Paths" and uses_gallery
            node.process_mode=Node.PROCESS_MODE_DISABLED
    witness=points.get_node("NPC")
    # The projection already stages the speaker separately from both stops.
    var stance: Vector2 = witness.get_node("Icon").position
    witness.position = origin + Vector2(bystanders[index], 0) - stance
    witness.z_index=1
    if not text.witness.is_empty():
        witness.show()
        cast=witness.get_node("Icon")
        cast.visible=true
        witness.get_node("Gesture").hide()
        witness.get_node("Glint").hide()
    for item in points.get_children():
        if item==witness:
            item.visible=cast!=null
        elif item not in station:
            item.hide()
        else:
            item.get_node("Glint").hide()
    # 경계면도 필름에 보이는 거리 길이로 옮긴다. 도시 원본의 충돌·진행은 손대지 않는다.
    district.get_node("Street/West").position.x=origin.x-719
    district.get_node("Street/East").position.x=origin.x+719
    district.get_node("Daylight").modulate.a=.46
    var cam:Camera2D=game.hero.get_node("Follow")
    cam.limit_top=0
    cam.limit_bottom=900
    cam.limit_left=roundi(origin.x)-800
    cam.limit_right=cam.limit_left+1600
    cam.offset=Vector2.ZERO
    cam.zoom=Vector2.ONE
    game.hero.position=origin
    game.hero.position.x=clampf(float(started.get("x",origin.x)),origin.x-654,origin.x+654)
    game.hero.velocity=Vector2.ZERO
    game.hero.wind=0.
    game.hero.facing=1.0 if index!=3 else -1.0
    game.hero.arrive()
    game.hero.get_node("Gazette").emitting=false
    game.owl.position=game.hero.position+Vector2(-127,-184)
    game.owl.reset_flight()
    cam.reset_smoothing()
    cam.force_update_scroll()
    for i in 2:
        var tag=trails[i]
        var pos:=spots[i]-origin+Vector2(800,floor_y)
        var rise := maxf(marker_height, station[i].height + 132 if index == 0 else marker_height)
        var top := minf(pos.y - rise, station[i].position.y - tag.size.y - marker_gap)
        tag.position = Vector2(pos.x - tag.size.x * 0.5, top)
        tag.get_node("Name").text=text.markings[i]
        tag.get_node("Skill").text=Logbook.CHANNELS[text.senses[i]]+"    ·    "+text.benefits[i]
        tag.get_node("Button").caption="다시 보기" if record.won(chapter,i) else "관측"
    $Catch/Guide/Label.text=text.title


func _select(_key:int,which:int) -> void:
    if phase==Phase.STREET and nearest==which:look(which)


func _say(words:String,then:Callable) -> void:
    phase=Phase.READING
    $Catch.hide()
    $Stage.hide()
    chart.set_process(false)
    game._say(words,then,null,false,&"backstage" if index==4 else &"")


func walk() -> void:
    phase=Phase.STREET
    model=null
    side=-1
    nearest=-1
    $Stage.hide()
    chart.set_process(false)
    game._mode(game.Mode.INQUIRY)
    game.hero.can_move=true
    game.hud.prompt.hide()
    $Catch.show()
    _hints()
    for i in 2:
        var tag=trails[i]
        tag.pivot_offset=tag.size*.5
        tag.modulate.a=.18
        tag.scale=Vector2(.94,.94)
        var t:=create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
        t.tween_property(tag,"scale",Vector2.ONE,unfold)
        t.tween_property(tag,"modulate:a",1.,unfold)
        if _calm():t.custom_step(unfold)
    _save(false)


func _calm() -> bool:
    return game.hud.preferences!=null and game.hud.preferences.values.motion!=0


func _hints() -> void:
    nearest=-1
    for i in 2:
        var d:Vector2=game.hero.global_position-spots[i]
        var hit:=absf(d.x)<=reach and absf(d.y)<136
        if hit:nearest=i
        trails[i].get_node("Button").visible=hit
        trails[i].get_node("Tip").modulate=Color("fff1a8") if hit else Color("d09e61")
        trails[i].get_node("Tip").position.y=trails[i].size.y+8+(0. if _calm() else sin(clock*3.7+i)*6.)
    $Catch/Guide/Walk.visible=nearest<0
    $Catch/Guide/Cancel.visible=nearest>=0


func look(which:int) -> void:
    side=which
    phase=Phase.FOCUS
    game._mode(game.Mode.INQUIRY)
    model=Test.new()
    model.open(index,side,started.get("ab"[side],[]))
    $Catch.hide()
    $Stage.show()
    chart.sky=tint.material.get_shader_parameter("dawn") if index==2 else district.get_node("Vista").texture
    chart.assign(model)
    if _motion:_motion.kill()
    paper.pivot_offset=Vector2(800,308)
    paper.position=_open_point+Vector2(0,-22)
    paper.modulate.a=.1
    paper.scale=Vector2(.97,.97)
    _motion=create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    _motion.tween_property(paper,"scale",Vector2.ONE,unfold)
    _motion.tween_property(paper,"position",_open_point,unfold)
    _motion.tween_property(paper,"modulate:a",1.0,unfold)
    if _calm():_motion.custom_step(unfold)
    paper.get_node("Title/Heading").write(text.title)
    paper.get_node("Title/Path").write(Logbook.CHANNELS[text.senses[which]]+"    ·    "+text.markings[which])
    var move_names:=[["시각","박자"],["좌우","좌우"],["천 선택","좌우"],["기울이기","필름 밀기"],["틈 선택","서명 고르기"]]
    keys.get_node("X").caption=move_names[index][side]
    keys.get_node("Y").visible=index in [1,2,3]
    keys.get_node("Y").caption=["","높이","천 밀기" if side==0 else "높이","필름 선택","회전"][index]
    keys.get_node("Turn").visible=index==2 and side==1
    keys.get_node("Reset").visible=not keys.get_node("Turn").visible
    _refresh()
    _save(false)
    $Bell.play_sample("blink")


func _refresh() -> void:
    var panel=paper.get_node("Title")
    var note:String=text.assistance[side] if model.hint else text.controls[side]
    if not model.warning.is_empty():note=model.warning
    if model.won:note=text.recalls[side]
    panel.get_node("Hint").text=note
    panel.get_node("Hint").add_theme_color_override("font_color",Color("912e17") if not model.warning.is_empty() else Color("163741"))
    panel.get_node("Path").write(Logbook.CHANNELS[text.senses[side]]+"    ·    "+text.markings[side])
    panel.get_node("Measure").text=model.clue() if not model.won else text.benefits[side]+" 복원"
    paper.get_node("Actions").visible=not model.won
    keys.get_node("Pin").caption=model.action()
    var can_undo: bool = not model.undo.is_empty()
    keys.get_node("Undo").clickable=can_undo
    keys.get_node("Undo").modulate.a=1.0 if can_undo else 0.55
    keys.get_node("Help").caption="설명" if model.hint else "도움"


func _save(fast:bool) -> void:
    if phase==Phase.READING:return
    started.x=roundi(game.hero.position.x)
    started.side=side if side>=0 else 2
    if model and not model.won:
        started["ab"[side]]=model.snapshot()
    if phase==Phase.RESULT:
        started.pin=side+1
    record.remember(chapter,started)
    _delay=-1. if fast else .42
    if fast:game.save_now()


func _guide(code: int) -> void:
    if phase != Phase.STREET or not can_process():
        return
    action(code)


func action(code:int) -> void:
    if phase==Phase.READING:return
    if phase==Phase.FOCUS and chart.dragging():
        if code==KEY_ESCAPE:chart.cancel_drag()
        return
    var ok:=code in [KEY_ENTER,KEY_E,KEY_KP_ENTER,KEY_SPACE]
    if phase==Phase.RESULT:
        if ok or code==KEY_ESCAPE:_conversation()
        return
    if code in [KEY_ESCAPE,KEY_N]:
        if phase==Phase.FOCUS and code!=KEY_N:
            _save(false)
            walk()
            _save(true)
        else:
            _save(true)
            director.release_glimpse(Callable())
        return
    if phase==Phase.STREET:
        if code in [KEY_L,KEY_ENTER,KEY_KP_ENTER,KEY_E]:
            if nearest<0:_hints()
            if nearest>=0:look(nearest)
            else:
                # The guide already names the walk keys; flash it instead of covering it with a notice.
                var key:Control=$Catch/Guide/Walk
                create_tween().tween_property(key,"modulate",Color.WHITE,.35).from(Color(1.6,1.35,.8))
        return
    if code==KEY_L:
        _save(false)
        walk()
        return
    chart.before()
    model.input(code)
    if not model.moved:return
    chart.advance()
    if model.impact:
        var actor=station[side].get_node("Icon")
        if actor.has_method("play_once"):actor.play_once(.62)
        elif actor.has_method("set_track"):actor.set_track(1,true)
    $Bell.play_sample(model.sound)
    _refresh()
    if model.won:
        phase=Phase.RESULT
        _busy=dwell
        _effect()
        _save(true)
    else:_save(false)


func _chart_adjusted(finished:bool) -> void:
    if phase!=Phase.FOCUS:return
    if finished:_save(false)
    else:$Bell.play_sample(model.sound)
    _refresh()


func handle(event:InputEvent) -> void:
    # A release outside the window can be missed. Catch the first unheld
    # motion even off the paper so the unfinished reading cannot block keys.
    if phase==Phase.FOCUS and event is InputEventMouseMotion and not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
        chart.cancel_drag()
    if event is InputEventKey and event.pressed and not event.echo:
        action(Bindings.code(event))
    if phase==Phase.FOCUS and event is InputEventMouseButton and event.pressed:
        if chart.dragging() or chart.on_paper(event.position):return
        if event.button_index==MOUSE_BUTTON_WHEEL_UP:action(KEY_W)
        if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:action(KEY_S)


func _effect() -> void:
    $Evidence.show()
    if _glow:_glow.kill()
    var sheet:ShaderMaterial=tint.material
    sheet.set_shader_parameter("strength",0.)
    sheet.set_shader_parameter("origin",Vector2((spots[side].x-origin.x+800.)/1600.,.64))
    sheet.set_shader_parameter("sky",index==2 or index==4)
    if index==2:sheet.set_shader_parameter("dawn",chart.negative)
    sheet.set_shader_parameter("overcast",float(index==4))
    $Evidence/Memories.visible=index==4 and side==0
    _glow=create_tween()
    _glow.tween_method(_uncover,0.,1.,shutter+dwell).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _glow.tween_interval(1.6)
    _glow.tween_method(_uncover,1.,0.,.6)
    _glow.tween_callback($Evidence.hide)


func _uncover(a:float) -> void:
    tint.material.set_shader_parameter("strength",a)
    # 네 주민의 물건은 갈라진 틈을 따라 하나씩 떠오른다.
    var memories:=$Evidence/Memories.get_children()
    for i in memories.size():memories[i].modulate.a=smoothstep(.45+i*.1,.6+i*.1,a)


func _conversation() -> void:
    var words: String = text.conversation(side, not _replay or not record.won(chapter,side))
    _say(words,_finalize)
    if not $Evidence.visible:_effect()
    _presenting=true


func _finalize() -> void:
    record.file(chapter,side)
    game.save_now()
    game.music.cue(&"restore")
    director.release_glimpse(_completion)


func tick(delta:float) -> void:
    clock+=delta
    if _delay>=0.0:
        _delay-=delta
        if _delay<0.0:game.save_now()
    if phase==Phase.RESULT:
        _busy-=delta
        if _busy<=0.0:_conversation()
    elif phase==Phase.STREET:
        _hints()
    if cast:
        var talk:Control=game.hud.talk
        var is_speaker:bool=talk.visible and talk.get_node("Speaker").text==text.witness
        var words:String=talk.get_node("Body").text if is_speaker else ""
        if game.state.people_restored() or game.state.has("ANI_04"):
            cast.play_resident(delta,is_speaker,words!=_former,not game.state.people_restored())
        cast.flip_h = game.hero.global_position.x > cast.global_position.x
        _former=words
    var lean:Vector2=game.owl_distance
    if index==4 and game.mode==game.Mode.TALK:
        var duration:float=minf(clock/1.7,1.)
        if _presenting:duration=clampf((game.hud._line_number-2.)*.5,0.,1.)
        lean=lean.lerp(Vector2(66,-142),smoothstep(0.,1.,duration))
    game.owl.follow(delta,game.hero,lean,Vector2(origin.x-710,origin.x+710),game.state.owl_moving(),game.hud.talk,false)
