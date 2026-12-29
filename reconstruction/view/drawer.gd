@tool
extends Control
## 손잡이와 황동 클립은 지면에 고정한다. 도구가 바뀔 때는 장치와 잉크만 교체한다.
signal command(code:int)
signal picked(index:int)
signal revise(index:int)
const Typeset=preload("res://interface/language/typeset.gd")
const Paragraph=preload("res://interface/press/paragraph.gd")
const Kit=preload("res://reconstruction/devices/kit.gd")
const Logbook=preload("res://reconstruction/log.gd")
const A_RANK:=["소리","시간","시점","증언","배경"]
const NAMES:=["가설","첫째 근거","둘째 근거","최종 대조"]
const LABELS:=["첫 기록","둘째 기록","교차 검증"]
@export_range(0.04,0.8,.01) var appear_seconds:=.23
@export_range(0.04,0.8,.01) var leave_seconds:=.14
@export_range(0,8) var preview_episode:=0:
    set(value):
        preview_episode=value
        if Engine.is_editor_hint() and is_node_ready():_preview()
@export_range(0,2) var preview_station:=0:
    set(value):
        preview_station=value
        if Engine.is_editor_hint() and is_node_ready():_preview()
var origin:=Vector2.ZERO
var _motion:Tween
var _flap:Tween
var _print:Tween
var _texture:AtlasTexture
var _art:Texture2D
var _frames:=0.0
var _active:=false
var _page:Resource
var _current:=-1
var _type:=""
var _size:=0
var _fresh:=false
var _target:=0


func _ready() -> void:
    origin=position
    if Engine.is_editor_hint():
        _preview()
        return
    for button in $Commands.get_children():
        button.activated.connect(_command)
    for button in $Choices.get_children():
        button.touched.connect(_hit)
        button.pointed.connect(_point)
    hide()


func _preview() -> void:
    var thing=Kit.instrument(preview_episode,preview_station)
    measure(thing,false)


func _command(code:int) -> void:
    if _active:command.emit(code)


var _confirm_word := ""
var _guarded := false


func show_confirm_ready(progress:float) -> void:
    if _guarded != (progress<1.0):
        _guarded=progress<1.0
        $Commands/Submit.caption="잠시 대기" if _guarded else _confirm_word
    $Commands/Submit.modulate.a=lerpf(.42,1.0,smoothstep(.55,1.0,progress))


func _point(index:int) -> void:
    if _active and index!=_target:picked.emit(index)


func _hit(index:int,side:int) -> void:
    if not _active:return
    if _type=="proof" and _target<0:
        revise.emit(index)
        return
    _point(index)
    _command(KEY_E if side==0 else (KEY_A if side<0 else KEY_D))


func _process(delta:float) -> void:
    if not is_visible_in_tree() or _texture==null:
        return
    _frames=fmod(_frames+delta*12,20.0)
    var idx:=int(_frames)
    _texture.region=Rect2((idx%5)*288,(idx/5)*288,288,288)


func _calm() -> bool:
    var preferences:=get_tree().get_first_node_in_group(&"player_preferences")
    return preferences!=null and preferences.values.motion!=0


func appear(immediate:=false) -> void:
    if _motion:_motion.kill()
    _active=true
    _fresh=true
    show()
    if immediate or _calm():
        position=origin
        scale=Vector2.ONE
        modulate.a=1
        rotation=0
        return
    scale=Vector2(.97,.96)
    modulate.a=0.0
    position=origin+Vector2(0,54)
    rotation=-.019
    _motion=create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    _motion.tween_property(self,"modulate:a",1.0,appear_seconds*.7)
    _motion.tween_property(self,"position",origin,appear_seconds)
    _motion.tween_property(self,"rotation",0.0,appear_seconds)
    _motion.tween_property(self,"scale",Vector2.ONE,appear_seconds)


func dismiss(immediate:=false) -> void:
    _active=false
    if _print:_print.kill()
    $Expose.hide()
    if _motion:_motion.kill()
    if immediate or not visible or _calm():
        hide()
        _release()
        return
    _motion=create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    _motion.tween_property(self,"modulate:a",0.0,leave_seconds)
    _motion.tween_property(self,"position",origin+Vector2(0,52),leave_seconds)
    _motion.tween_property(self,"scale",Vector2(.98,.98),leave_seconds)
    _motion.chain().tween_callback(hide)
    _motion.tween_callback(_release)


func _release() -> void:
    _texture=null
    _art=null
    $Page/Illustration.texture=null
    $Chart.set_state({})
    _page=null
    _current=-1


func _picture(art:Texture2D,device:String) -> void:
    if _art==art and _texture!=null:return
    _art=art
    _frames=0
    _texture=null
    var reel:="res://art/inquiry/reels/"+device+".webp"
    if ResourceLoader.exists(reel):
        _texture=AtlasTexture.new()
        _texture.atlas=load(reel)
        _texture.region=Rect2(0,0,288,288)
        $Page/Illustration.texture=_texture
    else:
        $Page/Illustration.texture=art
    if Engine.is_editor_hint():return
    if _flap:_flap.kill()
    $Page/Illustration.rotation=-.096
    $Page/Illustration.scale=Vector2(.86,.86)
    _flap=create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    _flap.tween_property($Page/Illustration,"scale",Vector2.ONE,.32)
    _flap.tween_property($Page/Illustration,"rotation",.01,.31)


func _show_paper(archive:bool) -> void:
    $Page/Archive.visible=archive
    $Page/Caution.visible=archive
    for part in [$Page/Illustration,$Page/Line,$Page/Caption,$Page/Observation,$Page/Note,$Page/Message]:
        part.visible=not archive


func _lines(label:Label,words:String,maximum:int,height:int) -> void:
    label.size.y=height
    label.set_meta(&"paragraph_point_size",maximum)
    label.text=Paragraph.balance(label,words,0,true)


func _heading(left:String,right:String,top:String,title:String) -> void:
    $Expose.hide()
    $Commands/Close.show()
    $Title.text=left
    $Counter.text=right
    $Page/Place.text=top
    $Page/Subject.text=title
    for label in [$Title,$Counter,$Page/Place,$Page/Subject]:
        Typeset.line(label)


func _list(rows:Array,selected:int,shifts:bool,check:Array=[]) -> void:
    _target=selected
    _size=rows.size()
    var area:Control=$Choices
    var h:=minf(area.size.y/rows.size(),76.0)
    var top:float=(area.size.y-rows.size()*h)*.5
    for i in area.get_child_count():
        var button=area.get_child(i)
        button.visible=i<rows.size()
        if button.visible:
            button.position=Vector2(0,top+i*h)
            button.size=Vector2(area.size.x,h-1.5)
            button.fill(rows[i][0],rows[i][1] if rows[i].size()>1 else "",i==selected,
                    shifts,i,0 if check.is_empty() else check[i])


func row_at(at: Vector2) -> int:
    for option in $Choices.get_children():
        if option.is_visible_in_tree() and option.sided and Rect2(Vector2.ZERO,option.size).has_point(
                option.get_global_transform_with_canvas().affine_inverse() * at):
            return option.get_index()
    return -1


func _commands(adj:String,verb:String,hint:=false,reset:=false,back:=false) -> void:
    $Commands/Move.visible=_size>1 and _target>=0
    $Commands/Move.assign("W/S","선택")
    $Commands/Turn.visible=not adj.is_empty()
    if not adj.is_empty():$Commands/Turn.assign("A/D",adj)
    $Commands/Help.visible=hint or back
    $Commands/Help.assign("X" if back else "H","고치기" if back else "도움")
    _confirm_word=verb
    $Commands/Submit.assign("E","잠시 대기" if _guarded else verb)
    $Commands/Reset.visible=reset
    $Commands.columns=3 if reset else 2+int($Commands/Move.visible)+int($Commands/Help.visible)


func _pick_illustration(book:Resource,slot:int) -> void:
    var art:Texture2D=book.exhibits[slot]
    if _page==book and _current==slot and _art==art:return
    _page=book
    _current=slot
    var device:=art.resource_path.get_file().get_basename()
    _picture(art,device)


func invest(book:Resource,index:int,logbook,choice:int,challenge:=false) -> void:
    _type="choose"
    _show_paper(false)
    _heading(book.headline,"검증 인장   1",book.place,book.channels[choice])
    var labels:=[]
    var rows:=[]
    for k in 2:
        var channel:int=Logbook.BRANCHES[index][k]
        var tier:=int(logbook.rank(channel))+1
        labels.append("%s   %s"%[A_RANK[channel],"ⅠⅡⅢⅣ"[tier-1]])
        rows.append([book.channels[k],book.stations[k]])
    $Chart.set_state({"kind":"arms","items":book.exhibits,"names":labels,"footer":"먼저 돌려놓을 기능을 고른다. 첫 관측을 마치면 다른 쪽도 열린다."},choice)
    _list(rows,choice,false)
    _commands("","먼저 복원",challenge)
    if challenge:
        $Commands/Help.assign("F","증언 반박")
    _pick_illustration(book,choice)
    $Page/Caption.text="복원 효과"
    _lines($Page/Observation,book.effects[choice],23,134)
    $Page/Note.text="복원하면 반박 기회가 끝난다." if challenge else "현장에 남은 의문"
    _lines($Page/Message,book.question,23,125)


func develop(item,ordinal:String,seconds:float) -> void:
    measure(item,true)
    $Counter.text=ordinal
    Typeset.line($Counter)
    _list(item.rows(),-1,false)
    _commands("","계속")
    $Commands/Close.hide()
    $Commands.columns=1
    $Page/Note.text="수첩에 남길 관측"
    _lines($Page/Message,item.manual.findings[item.slot],23,130)
    if _print:_print.kill()
    $Expose.show()
    $Expose.position=$Chart.position
    $Expose.modulate.a=0.
    var length:=minf(seconds,.87)
    _print=create_tween().set_parallel()
    _print.tween_property($Expose,"position:y",$Chart.position.y+$Chart.size.y-$Expose.size.y,length).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _print.tween_property($Expose,"modulate:a",1.,.16*length)
    _print.tween_property($Expose,"modulate:a",0.,.29*length).set_delay(length*.71)
    _print.chain().tween_callback($Expose.hide)


func measure(item,strike:=false) -> void:
    _type="device"
    _show_paper(false)
    var book:Resource=item.manual
    var slot:int=item.slot
    _heading(book.stations[slot],LABELS[slot],book.place,book.headline)
    $Chart.set_state(item.chart(),item.cursor,strike)
    _list(item.rows(),item.cursor,true)
    _commands(item.adjustment(),item.verb(),true,true)
    $Commands/Reset.caption = "초기화 취소" if item.can_restore() else "초기화"
    _pick_illustration(book,slot)
    $Page/Caption.text="관찰 방법" if item.hint==0 else "조사 요령   %d / 3"%item.hint
    _lines($Page/Observation,item.instruction() if item.hint==0 else item.clue(),23,137)
    var indication:String=item.indication()
    $Page/Note.text="다시 살필 점" if item.fault else ("관측 기록" if indication else "남은 의문")
    _lines($Page/Message,indication if indication else book.question,22,130)


func debate(model) -> void:
    _type="proof"
    var book:Resource=model.account
    var question:int=model.question
    var review:bool=question==3 and not model.cross
    var focus:int=model.cursor if not review else 0
    _show_paper(true)
    _heading(book.headline,"반대신문" if model.cross else NAMES[question],book.place,"현장 기록")
    var entries:=[]
    var pins:=[]
    var question_line:String=book.question
    if review:
        for i in 3:entries.append([model.current_text(i)])
        question_line="가설과 두 근거가 서로 맞는지 확인한 뒤 입증한다."
        focus=-1
    elif model.cross:
        for id in model.responses:entries.append([model.excuse().options[id]])
        question_line=model.excuse().challenge.get_slice("|",1)
    elif question==0:
        for id in model.claims:entries.append([book.claims[id]])
    else:
        for id in model.cards:
            entries.append([book.cards[id]])
            pins.append(1 if id==model.picks[1] else (2 if id==model.picks[2] else 0))
        question_line=book.asks[question-1]
    $Chart.set_state({"kind":"pinned","items":book.exhibits,"names":book.stations,
        "active":[model.picks[0]>=0,model.picks[1]>=0,model.picks[2]>=0],"footer":question_line},-1)
    _list(entries,focus,false,pins)
    for i in 3:
        $Page/Archive.get_node("Tag"+str(i)).text=book.stations[i]
        _lines($Page/Archive.get_node("Note"+str(i)),book.findings[i],21,105)
    var alert: String=model.message
    if not alert and question>0 and not review and not model.cross:
        alert=tr("가설")+": "+tr(model.current_text(0))
    _lines($Page/Caution,alert,21,103)
    _commands("","입증" if review else ("답하기" if model.cross else "고르기"),false,false,question>0)
