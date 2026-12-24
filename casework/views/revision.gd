extends Control
## 실의 양끝은 인스펙터에서 옮긴 실제 압정 좌표를 따른다.
const Paragraph=preload("res://interface/press/paragraph.gd")
const FILES=preload("res://casework/files.tres")
const Revision=preload("res://casework/models/revision.gd")
const RED:=Color("a43726")
const TEAL:=Color("145958")
const INK:=Color("382919")
@export_range(.1,.6,.01,"suffix:s") var snap_time:=.32
@export_range(.1,.65,.01,"suffix:s") var knot_time:=.31
@export_range(0,65,1,"suffix:px") var loose:=24.0
@export_range(2,8,.25,"suffix:px") var thickness:=4.0
@onready var papers:=[$Past,$Present]
var proof: Revision
var _motion: Tween
var _tear:=1.0
var _bind:=1.0
var _previous:=-1
var _last_a:=Vector2.ZERO
var _last_b:=Vector2.ZERO
var _a:=Vector2.ZERO
var _b:=Vector2.ZERO


func _pin(pin: Control) -> Vector2:
    return get_global_transform().affine_inverse()*(pin.get_global_transform()*(pin.size*Vector2(.5,.36)))


func _notice(label: Label, text: String, tint: Color) -> void:
    label.text=Paragraph.balance(label,text,0,label == $Assumption)
    label.add_theme_color_override("font_color",tint)


func _cards(side: int) -> void:
    var ids:=proof.left if side==0 else proof.right
    var face:=proof.first if side==0 else proof.second
    for i in 3:
        var paper: Control=papers[side].get_child(i)
        var selected:=face==i and proof.stage!=Revision.Stage.OLD
        var focus:=selected and (side==proof.side or proof.stage==Revision.Stage.PAIRED)
        var page: Resource=FILES.page(ids[i])
        paper.get_node("Image").texture=page.art
        _notice(paper.get_node("Finding"),page.finding,INK)
        _notice(paper.get_node("Title"),page.title,TEAL if selected else INK)
        paper.get_node("Highlighter").modulate=Color("ffd175db") if focus else Color("94d7c79a") if selected else Color("eddcb952")
        paper.get_node("Pin").modulate.a=1.0 if selected else .28
        paper.modulate=Color.WHITE if selected else Color(.83,.8,.74) if proof.stage==Revision.Stage.OLD else Color(.94,.93,.90)
        paper.position.x=(-1 if side else 1)*(15.0 if focus else 0.0)


func display(value: Revision, complete: bool) -> String:
    if proof!=value:
        _previous=-1
        proof=value
    var old:=proof.stage==Revision.Stage.OLD
    var done:=proof.stage==Revision.Stage.PAIRED
    $Before.text="골목에 돈 소문" if proof.folder.rumor else "처음 쓴 메모"
    $After.text="바로잡은 기록" if done else "풀리지 않은 의문"
    _notice($Assumption,proof.folder.assumption,RED if old else Color("735845"))
    _notice($Observation,proof.folder.revision if done else proof.folder.contrast,TEAL if done else INK)
    $Strike.visible=not old
    $Strike.size.x=clampf($Assumption.get_theme_font("font").get_string_size(tr($Assumption.text),HORIZONTAL_ALIGNMENT_LEFT,-1,$Assumption.get_theme_font_size("font_size")).x+28.0,180.0,535.0)
    $OldPin.visible=old
    $QuestionPin.visible=old
    _cards(0)
    _cards(1)
    if _motion:
        _motion.kill()
    _tear=1.0
    _bind=1.0
    $Strike.scale.x=1.0
    $Observation.modulate.a=1.0
    var a:=_pin($Past.get_child(proof.first).get_node("Pin"))
    var b:=_pin($Present.get_child(proof.second).get_node("Pin"))
    _last_a=_a
    _last_b=_b
    _a=a
    _b=b
    _motion=create_tween()
    if _previous==Revision.Stage.OLD and not old:
        _tear=0.0
        _motion.tween_method(_separate,.0,1.0,snap_time)
        _motion.parallel().tween_property($Strike,"scale:x",1.0,snap_time).from(.05)
    elif _previous==Revision.Stage.CUT:
        _bind=0.0
        _motion.tween_method(_loop,.0,1.0,knot_time if done else knot_time*.47)
        if done:
            _motion.parallel().tween_property($Observation,"modulate:a",1.0,knot_time).from(.0)
    else:
        _motion.tween_interval(.01)
    _previous=proof.stage
    queue_redraw()
    if old:
        _notice($Caption,"소문과 맞지 않는 증거가 있다." if proof.folder.rumor else "처음 쓴 메모에 맞지 않는 증거가 있다.",INK)
        _notice($Finding,"두 압정을 이은 붉은 실을 끊는다.",RED)
        return "E / X  실 끊기    Esc  보관"
    if done:
        _notice($Caption,proof.folder.contrast,INK)
        _notice($Finding,proof.folder.restored+"    ·    "+("기록 보관" if complete else "사건 정리"),TEAL)
        return "E  목록    V  대화 다시 듣기    Esc  보관" if complete else "E  수첩에 기록    Esc  보관"
    _notice($Caption,"왼쪽에서 처음 본 기록을 고른다." if proof.side==0 else "오른쪽에서 이어질 물증을 고른다.",INK)
    _notice($Finding,proof.note if proof.note else "한 쌍의 기록으로 의문을 푼다.",RED if proof.note else TEAL)
    return "A / D  지면    W / S  기록    E  "+("다음 압정" if proof.side==0 else "잇기")+"    H  도움    Esc  보관"


func _separate(fraction: float) -> void:
    _tear=fraction
    queue_redraw()


func _loop(fraction: float) -> void:
    _bind=1.0-pow(1.0-fraction,3)
    queue_redraw()


func _strand(a: Vector2, b: Vector2, dip: float, thread: Color) -> void:
    if a.distance_squared_to(b)<.5:
        return
    var path:=PackedVector2Array()
    for i in 31:
        var t:=i/30.0
        path.append(a.lerp(b,t)+Vector2(0,sin(t*PI)*dip))
    draw_polyline(path,Color("4e241b70"),thickness+2.0,true)
    draw_polyline(path,thread,thickness,true)
    draw_circle(a,5.0,thread,true,-1,true)
    draw_circle(b,5.0,thread,true,-1,true)


func _draw() -> void:
    if not proof:
        return
    var start:=_pin($OldPin)
    var end:=_pin($QuestionPin)
    if proof.stage==Revision.Stage.OLD:
        _strand(start,end,loose,RED)
        return
    if _tear<1.0:
        var mid:=start.lerp(end,.5)+Vector2.DOWN*(loose+55.0*sin(PI*_tear))
        for tip: Vector2 in [start,end]:
            _strand(tip,mid.lerp(tip,_tear),-12.0*sin(PI*_tear),RED)
    var a:=_last_a.lerp(_a,_bind)
    var b:=_last_b.lerp(_b,_bind)
    var sealed:=proof.stage==Revision.Stage.PAIRED
    var slack:=loose*(1.0-.8*_bind) if sealed else loose
    _strand(a,a.lerp(b,_tear),slack,TEAL if sealed else RED)
