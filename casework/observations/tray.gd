@tool
extends Control
const Rubbing := preload("res://casework/observations/rubbing.gd")
const FILM_WIDTH := 71.0
const Typeset := preload("res://interface/language/typeset.gd")
## 제본된 장치 안의 시료. 눈금판과 같은 잉크와 활자를 쓰고 조작과 그림이 좌표를 공유한다.
const Instrument=preload("res://casework/observations/inspection.gd")
const Sample=preload("res://casework/observations/sample.gd")
@export var paper: Texture2D
@export var pin: Texture2D
@export var wheel: Texture2D
@export var shine: Texture2D
@export var metal:=Color("f8c977")
@export var cold:=Color("92eff2")
@export var wood:=Color("192e3b")
@export var milk:=Color("fff1cf")
@export var vermilion:=Color("a13321")
@export_range(1.0,5.0,.25) var film_rate:=2.0
@export_range(.06,.35,.01) var settle:=.18
@export_group("장치 배치")
@export var sample_origin:=Vector2(120,125)
@export var sample_spacing:=Vector2(175,143)
@export var gate_origin:=Vector2(79,193)
@export var gate_spacing:=54.0
@export var dial_center:=Vector2(155,192)
@export var dial_radius:=111.0
@export var strip_origin:=Vector2(139,87)
@export var strip_spacing:=Vector2(76,95)
@export_range(16.0,20.0,0.5,"suffix:px") var strip_line_pitch:=18.0
@export var frame_origin:=Vector2(98,299)
@export var frame_spacing:=79.0
@export var fulcrum:=Vector2(295,100)
@export var beam:=158.0
var insert
var instrument: Instrument
var sample: Sample
var g
var _seconds:=0.0
var _projector:=0.0
var _stroke:=0.0
var _slide:=Vector2.ZERO
var _angle:=0.0


func display(tool) -> void:
    g=get_parent()
    if not tool or not tool.study or tool.study.sample.kind!="watch":
        $Pocket.clear()
    if insert and (not tool or not tool.study or instrument!=tool.study):
        remove_child(insert)
        insert.queue_free()
        insert=null
    if not tool or not tool.study:
        instrument=null
        sample=null
        hide()
        set_process(false)
        return
    if instrument!=tool.study:
        instrument=tool.study
        sample=instrument.sample
        _seconds=0
        _projector=0
        _angle=0
        _slide=Vector2(instrument.parts[0],instrument.parts[1])
        _stroke=1.0
        if sample.insert:
            insert=sample.insert.instantiate()
            add_child(insert)
    if insert:
        insert.display(instrument,0.0)
    if sample.kind=="watch":
        $Pocket.display(instrument,false)
    show()
    set_process(true)
    queue_redraw()


func tap() -> void:
    if instrument:
        _stroke=1.0
        if insert:
            insert.display(instrument,_stroke)
        if sample.kind=="watch":
            $Pocket.display(instrument,true)
        if sample.kind=="film" and not instrument.running:
            _projector=0.0
        set_process(true)
        queue_redraw()


func _process(delta: float) -> void:
    if not instrument or not is_visible_in_tree(): return
    _seconds=fposmod(_seconds+delta,60.0)
    _stroke=move_toward(_stroke,0.0,delta/settle)
    if insert:
        if instrument.running:
            var speed: float = insert.slow_rate if sample.face=="drum" and instrument.focus else 1.0
            _projector+=delta*film_rate*speed
            if _projector>=1.0:
                instrument.advance(floori(_projector))
                _projector=fposmod(_projector,1.0)
                _stroke=1.0
                insert.display(instrument,_stroke)
        insert.animate(_stroke)
        if _stroke==0 and not instrument.running: set_process(false)
        return
    # 멈춘 필름과 손을 뗀 장치에서는 다음 조작까지 그림을 다시 그리지 않는다.
    if sample.kind=="film":
        if not instrument.running:
            set_process(false)
            return
        _projector+=delta*film_rate
        if _projector<1.0: return
        instrument.advance(floori(_projector)*(-1 if sample.face=="cut" else 1))
        _projector=fposmod(_projector,1.0)
    elif sample.kind=="balance":
        var diff:=instrument.load_on(2)-instrument.load_on(1)
        var target:=clampf(.053*diff,-.14,.14)
        _angle=lerpf(_angle,target,1.0-exp(-delta*3.0/settle))
        if _stroke==0 and absf(_angle-target)<.0003:
            _angle=target
            set_process(false)
    elif sample.kind=="spectrum":
        _slide=_slide.lerp(Vector2(instrument.parts[0],instrument.parts[1]),1.0-exp(-delta*4.0/settle))
    elif _stroke==0:
        set_process(false)
    queue_redraw()


func _draw() -> void:
    if not instrument or not paper: return
    draw_rect(Rect2(16,15,size.x-32,size.y-30),Color(metal,.42),false,1.0,true)
    if insert: return
    match sample.kind:
        "stamp":
            if sample.face=="notches": _etchings()
            elif sample.face=="perforations": _tape()
            else: _rubbing()
        "spectrum": _project()
        "clock":
            if sample.face=="timetable": _timetable()
            else: _movement()
        "film": _splice()
        "balance": _scale()


func _notification(what: int) -> void:
    if what == NOTIFICATION_TRANSLATION_CHANGED:
        queue_redraw()


func _label(word:String, at:Vector2, width:float, px:int, color:Color, font:Font=null) -> void:
    _draw_caption(tr(word, &"dial"),at,width,px,color,font if font else g.face)


func _draw_caption(word:String, at:Vector2, width:float, px:int, color:Color, face:Font) -> void:
    px = Typeset.point_size(face,word,width,px+g.print_gain)
    var offset:=Vector2(-width*.5,(face.get_ascent(px)-face.get_descent(px))*.5)
    draw_string(face,at+offset,word,HORIZONTAL_ALIGNMENT_CENTER,width,px,color)


func _line(a:Vector2,b:Vector2, tint:Color, weight:=2.0) -> void:
    draw_line(a,b,tint,weight,true)


func _ring(at:Vector2,radius:float,tint:Color,width:=1.8) -> void:
    draw_arc(at,radius,0,TAU,48,tint,width,true)


func _bolt(at:Vector2,radius:=5.0) -> void:
    draw_circle(at+Vector2.DOWN*2,radius+1,Color("101923"),true,-1,true)
    draw_circle(at,radius,metal,true,-1,true)
    _line(at+Vector2(-.56,.56)*radius,at+Vector2(.56,-.56)*radius,wood,1.4)


func _glow(p:Vector2,r:float,tint:Color) -> void:
    draw_texture_rect(shine,Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2),false,tint)


func _card(center:Vector2,extent:Vector2,selected:bool) -> void:
    var r:=Rect2(center-extent*.5,extent)
    draw_texture_rect(paper,Rect2(r.position+Vector2(2,4),extent),false,Color("0c13208a"))
    draw_texture_rect(paper,r,false,Color.WHITE if selected else Color("dad1ba"))
    if selected:
        draw_rect(r.grow(-6),vermilion,false,2.0,true)
        _line(r.position+Vector2(11,8),r.position+Vector2(11,extent.y-8),vermilion,4.0)


func _arrow(at:Vector2,side:int,tint:Color,span:=8.0) -> void:
    var inset:=Vector2(-span*side,0)
    draw_polyline(PackedVector2Array([at+inset+Vector2.UP*span,at,at+inset+Vector2.DOWN*span]),tint,3.0,true)


func _diamond(at:Vector2,r:float,tint:Color,cut:=-1) -> void:
    var points:=PackedVector2Array()
    for i in 4:
        var side:=Vector2.UP.rotated(i*PI*.5)
        if cut==i:
            points.append(at+(side*.62+side.rotated(-PI*.5)*.38)*r)
            points.append(at+(side*.62+side.rotated(PI*.5)*.38)*r)
        else: points.append(at+side*r)
    points.append(points[0])
    draw_polyline(points,tint,2.7,true)


func _sample_center(i:int) -> Vector2:
    return sample_origin+Vector2(i%3,i/3)*sample_spacing


func _holes(at: Vector2, mask: int, tint: Color, spacing: float) -> void:
    for i in 6:
        var center := at + Vector2((i-2.5)*spacing,0)
        if mask & (1<<i):
            draw_circle(center, spacing*.28, tint, true,-1,true)
        else:
            _ring(center, spacing*.19, Color(tint,.56),1.35)


func _tape() -> void:
    var tilt:=instrument.parts[0]
    var seen:=instrument.parts[2]
    _label("구멍 간격",Vector2(113,40),155,24,metal if tilt==1 else milk,g.pen)
    _label("인쇄 자국",Vector2(480,40),155,24,metal if tilt==2 else milk,g.pen)
    _card(Vector2(295,41),Vector2(161,40),false)
    _holes(Vector2(295,41),sample.rule[1],wood,21.0)
    for i in 6:
        var p:=_sample_center(i)
        var active:=i==instrument.focus
        if active: p.y-=3.0+2.0*sin(_stroke*PI)
        _card(p,Vector2(156,128),active)
        _label("%02d" % (i+1),p+Vector2(-48,-39),35,16,vermilion,g.small)
        _line(p+Vector2(-56,6),p+Vector2(56,6),Color(wood,.35),1.3)
        if seen & 1:
            _holes(p+Vector2(0,-12),sample.marks[i],vermilion if tilt==1 else wood,19.0)
        else:
            for j in 11:
                _line(p+Vector2(-50+j*9,-21),p+Vector2(-44+j*9,-5),Color(wood,.3),1.3)
        if seen & 2:
            _label(sample.labels[i],p+Vector2(0,30),114,25,vermilion if tilt==2 else wood,g.face)
        else:
            draw_rect(Rect2(p+Vector2(-35,23),Vector2(70,11)),Color(wood,.28))
        if instrument.parts[1] & (1<<i):
            draw_texture_rect(pin,Rect2(p+Vector2(32,-65),Vector2(43,43)),false)


func _timetable() -> void:
    var mid:=dial_center
    var x:=mid.x
    _label("통과 열차",mid+Vector2(0,-143),238,22,milk,g.pen)
    _card(mid+Vector2(0,-86),Vector2(237,68),false)
    _line(mid+Vector2(-32,-86),mid+Vector2(32,-86),wood,3.5)
    _label("2번 선로",mid+Vector2(0,-18),238,23,metal,g.pen)
    _card(mid+Vector2(0,72),Vector2(250,112),false)
    var start:=mid.y+30
    var bottom:=mid.y+112
    for i in 5:
        var pos:=x+(i-2)*43
        var edge:=PackedVector2Array([Vector2(pos,start),Vector2(pos-5,start+18),Vector2(pos+3,start+32),
            Vector2(pos-2,start+61),Vector2(pos,bottom)])
        draw_polyline(edge,Color(wood,.4),1.5,true)
        var current:=Vector2(pos,mid.y+70)
        var fits:=instrument.aligned(i)
        var shape:int=sample.rule[0] if i==0 else sample.rule[1] if i==4 else instrument.joint(i-1,true)
        draw_circle(current,14,wood,true,-1,true)
        if fits:
            draw_arc(current,16,0,TAU,24,cold,2,true)
        if fits or i in [0,4]:
            _joint_symbol(current,shape,cold if fits else metal,9)
        else:
            for sign in [-1,1]:
                _line(current+Vector2(-6,6*sign),current+Vector2(6,-6*sign),Color("ffba8e"),2.5)
    for i in 4:
        var p:=Vector2(x+(i-1.5)*43,mid.y+99)
        _label(str(i+1),p,24,16,wood,g.small)
        var active:=i==instrument.focus
        if active:
            _line(p+Vector2(-11,11),p+Vector2(11,11),vermilion,2.5)
        var face:=_joint_row(i)
        _card(face,Vector2(253,68),active)
        _label(sample.labels[instrument.parts[i]&3],face,110,21,wood)
        _label(str(i+1),face+Vector2(-64,0),26,16,vermilion,g.small)
        for side in 2:
            var sense:=1 if side else -1
            var shade:=Color("176466") if instrument.aligned(i+side) else vermilion
            _joint_symbol(face+Vector2(89*sense,0),instrument.joint(i,side==1),shade,10)
            _arrow(face+Vector2(113*sense,0),sense,wood,5.0)
    _label("조각 맞추기",Vector2(429,39),228,21,milk,g.pen)
    _label("들어오는 홈       나가는 홈",Vector2(429,347),276,18,milk,g.pen)
    _label("절단면",mid+Vector2(0,151),113,21,metal,g.pen)


func _etchings() -> void:
    var tilt := instrument.parts[0]
    var seen := instrument.parts[2]
    _label("겹홈",Vector2(128,40),160,24,metal if tilt==1 else milk,g.pen)
    _label("쐐기",Vector2(462,40),160,24,metal if tilt==2 else milk,g.pen)
    _line(Vector2(207,42),Vector2(380,42),Color(milk,.4))
    var lamp := Vector2(295 + [0.0,-75.0,75.0][tilt],42)
    _glow(lamp,40,metal)
    _bolt(lamp,8)
    for i in 6:
        var at := _sample_center(i)
        var active := instrument.focus == i
        if active: at.y -= 3.0 + 2.0*sin(_stroke*PI)
        _card(at,Vector2(156,128),active)
        _label("%02d"%(i+1),at+Vector2(-48,-39),35,16,vermilion,g.small)
        var base := at + Vector2(0,25)
        var arcs := (2 if sample.marks[i] == 1 else 1) if seen & 1 else 0
        var wedge := sample.rule[i+1] if seen & 2 else -1
        Rubbing.impression(self, base + Vector2(2,2), 45, arcs, wedge, Color("fff0c7"), Color("fff0c7"))
        Rubbing.impression(self, base, 45, arcs, wedge, wood, vermilion)
        if arcs == 0 and wedge < 0:
            for j in 7:
                var slash := base + Vector2(j*11-38,-30+sin(j+i)*5)
                _line(slash, slash+Vector2(7,18), Color(wood,.32), 2.4)
        if instrument.parts[1] & (1<<i):
            draw_texture_rect(pin,Rect2(at+Vector2(32,-65),Vector2(43,43)),false)
    if seen == 3:
        _label("반원과 쐐기",Vector2(295,350),380,20,milk,g.pen)


func _rubbing() -> void:
    var tilt:=instrument.parts[0]
    var incoming:=1 if tilt==1 else -1
    _label("홈의 모양",Vector2(125,43),170,22,metal if tilt==1 else milk,g.pen)
    _label("밑글자",Vector2(462,43),160,22,metal if tilt==2 else milk,g.pen)
    _line(Vector2(207,42),Vector2(380,42),Color(milk,.4))
    var lamp:=Vector2(295-75*incoming if tilt else 295,42)
    _glow(lamp,40,metal)
    _bolt(lamp,8)
    for i in 6:
        var center:=_sample_center(i)
        var active:=i==instrument.focus
        var marked:bool=(instrument.parts[1]&(1<<i))!=0
        var lifted:=4.0+sin(_stroke*PI)*3.0 if active else 0.0
        var p:=center+Vector2.UP*lifted
        draw_set_transform(p,deg_to_rad(-1.4 if i%2 else 1.6) if not active else 0.0)
        _card(Vector2.ZERO,Vector2(154,126),active)
        _label("%02d"%(i+1),Vector2(-48,-39),33,16,vermilion,g.small)
        if tilt==0:
            _ring(Vector2.ZERO,25,vermilion,3)
            _ring(Vector2.ZERO,30,vermilion)
            _label("맑음" if g.model.page.id=="ledger" else "인",Vector2.ZERO,49,21,vermilion,g.pen)
        else:
            var where:=Vector2(0,-11 if tilt==1 else 0)
            var tint:=vermilion if tilt==1 else wood
            if tilt==1:
                _emblem(where+Vector2(2,2),sample.marks[i],Color("fff8da"))
                _emblem(where,sample.marks[i],tint)
            else:
                _line(Vector2(-46,18),Vector2(46,18),Color(vermilion,.4),1)
                _label(sample.labels[i],where,108,25,wood,g.pen)
            if instrument.parts[2]==3:
                if tilt==1:
                    _label(sample.labels[i],Vector2(0,32),110,19,wood)
                else:
                    draw_set_transform(p+Vector2(0,36),0,Vector2.ONE*.56)
                    _emblem(Vector2.ZERO,sample.marks[i],vermilion)
                    draw_set_transform(p)
        if marked:
            draw_texture_rect(pin,Rect2(32,-65,43,43),false)
        draw_set_transform(Vector2.ZERO)
    if tilt!=0:
        var x:=295.0+incoming*(_stroke-.45)*550
        if _stroke>0:
            draw_colored_polygon(PackedVector2Array([Vector2(x-45,61),Vector2(x+15,61),Vector2(x+95,328),Vector2(x+31,328)]),Color(milk,.14))
    _label(["빛을 비춘다","왼쪽에서 비춘 자국","오른쪽에서 비친 글씨"][tilt],Vector2(295,350),420,19,milk,g.pen)


func _emblem(at:Vector2,shape:int,shade:Color) -> void:
    match shape:
        1:
            for side in [-1,1]:
                _line(at+Vector2(-13+side*6,18),at+Vector2(13+side*6,-18),shade,4)
        2,4,5,6:
            _diamond(at,26,shade,shape-5 if shape>=5 else -1)
            if shape==4: _diamond(at,16,shade)
        3:
            for i in 5:
                draw_circle(at+Vector2(i*8-16,sin(i*6.7)*12),3.0,shade,true,-1,true)
        7,8:
            var side:=1 if shape==7 else -1
            _line(at-Vector2(26,0),at+Vector2(26,0),shade,4)
            _arrow(at+Vector2(side*26,0),side,shade,13)


func _gate(i:int) -> Vector2:
    return gate_origin+Vector2(i*gate_spacing,0)


func _project() -> void:
    var glow:=.82+.14*sin(_seconds*3.0)
    var goal:=sample.marks[2]
    var lit:=instrument.exposed()
    for row in 2:
        var first:=row==0
        var sign_y:=-1 if first else 1
        var active:=instrument.focus==row
        var tint:=metal if first else cold
        var center:=gate_origin+Vector2(4*gate_spacing,sign_y*103)
        var caption:=center+Vector2(0,sign_y*55)
        var offset:=(_slide[row]-instrument.parts[row])*gate_spacing
        var start:=_gate(instrument.parts[row]).x+offset
        var length:float=(8-instrument.travel(row))*gate_spacing
        var origin:=Vector2(start+length*.5,center.y)
        var panel:=Rect2(start-21,center.y-19,length+42,38)
        _line(center-Vector2(246,0),center+Vector2(246,0),Color(tint,.45),3)
        draw_rect(panel,wood)
        draw_rect(panel,Color(tint,1.0 if active else .62),false,3.0 if active else 1.4,true)
        if active:
            _arrow(Vector2(panel.position.x-13,center.y),-1,tint,8)
            _arrow(Vector2(panel.end.x+13,center.y),1,tint,8)
        _label(sample.labels[row],caption,200,22,tint if active else milk,g.face)
        if active:
            _diamond(caption-Vector2(76,0),6,tint)
            _diamond(caption+Vector2(76,0),6,tint)
        for j in 9:
            var slot:=_gate(j)
            var source:=Vector2(slot.x+offset,center.y)
            var visible_hole:bool=(instrument.holes(row)&(1<<j))!=0
            if not visible_hole:
                if source.x>=start-1 and source.x<=start+length+1: _bolt(source,4)
                continue
            var end:=slot+Vector2(0,sign_y*24)
            var fan:=Vector2(13,0)
            draw_colored_polygon(PackedVector2Array([source-Vector2(5,0),source+Vector2(5,0),end+fan,end-fan]),Color(tint,.19*glow))
            _line(source,end,Color(tint,glow),2.2)
            draw_circle(source,9,tint,true,-1,true)
            draw_circle(source,5,wood,true,-1,true)
            _glow(source,21,tint)
        if absf(offset)<.5:
            _line(origin+Vector2(-7,sign_y*23),origin+Vector2(7,sign_y*23),tint,2.4)
    for j in 9:
        var p:=_gate(j)
        var needed:bool=(goal&(1<<j))!=0
        var shining:bool=(lit&(1<<j))!=0
        var shade:=milk if needed else Color(milk,.45)
        if needed: _diamond(p,23,shade)
        else: _ring(p,17,shade,1.0)
        if shining:
            var ray:=cold if needed else Color("ff8a6c")
            _glow(p,37,Color(ray,glow))
            if needed:
                _diamond(p,12,ray)
                draw_circle(p,5,milk,true,-1,true)
            else:
                for k in [-1,1]: _line(p+Vector2(-8,k*8),p+Vector2(8,-k*8),ray,3.7)
        else: draw_circle(p,3,shade,true,-1,true)

func _joint_symbol(pos:Vector2,kind:int,tint:Color,unit:=12.0) -> void:
    match kind:
        0: _ring(pos,unit,tint,2.8)
        1: draw_rect(Rect2(pos-Vector2.ONE*unit*.8,Vector2.ONE*unit*1.6),tint,false,2.8,true)
        2: _diamond(pos,unit*1.1,tint)
        3,4:
            var corners:=3 if kind==3 else 10
            var polygon:=PackedVector2Array()
            for i in corners:
                var r:=unit*1.18 if kind==3 or i%2==0 else unit*.54
                polygon.append(pos+Vector2.UP.rotated(i*TAU/corners)*r)
            polygon.append(polygon[0])
            draw_polyline(polygon,tint,2.5,true)


func _joint_row(i:int) -> Vector2:
    return Vector2(429,87+i*70)


func _movement() -> void:
    var c:=dial_center
    var r:=dial_radius
    draw_texture_rect(wheel,Rect2(c-Vector2.ONE*r,Vector2.ONE*r*2),false,Color(milk,.42))
    _ring(c,r+14,Color(metal,.6))
    _ring(c,r-25,Color(metal,.68))
    for i in 60:
        var u:=Vector2.UP.rotated(i*TAU/60)
        _line(c+u*(r-22),c+u*(r-22+(10 if i%5==0 else 4)),Color(milk,.69),1.4)
    draw_texture_rect_region(wheel,Rect2(c-Vector2.ONE*42,Vector2.ONE*84),Rect2(Vector2.ZERO,wheel.get_size()),Color(milk,.46))
    for i in 4:
        var active:=i==instrument.focus
        var start:float=i*PI*.5-PI*.5
        var tint:=metal if active else Color("70909b")
        var center:=_joint_row(i)
        var face:Vector2=center+Vector2.RIGHT*(sin(_stroke*PI)*4.0 if active else 0.0)
        _card(face,Vector2(253,68),active)
        _label(sample.labels[instrument.parts[i]&3],face+Vector2(4,0),112,21,wood)
        var forward:=Vector2.RIGHT.rotated(start+PI*.25)
        draw_arc(c,r,start+.06,start+PI*.5-.06,32,tint,6 if active else 3,true)
        _label(str(i+1),c+forward*(r-48),32,22,tint,g.small)
        _label(str(i+1),face+Vector2(-63,0),26,16,vermilion,g.small)
        _arrow(face+Vector2(68,0),1,wood,5.5)
        for side in 2:
            var joint:=instrument.joint(i,side==1)
            var good:=instrument.aligned(i+side)
            var signed_side:=1 if side else -1
            var p:=c+Vector2.RIGHT.rotated(start+PI*.25+signed_side*.56)*r
            draw_circle(p,16,wood,true,-1,true)
            _joint_symbol(p,joint,cold if good else milk,10)
            _joint_symbol(face+Vector2(91*signed_side,0),joint,Color("176466") if good else vermilion)
        if not instrument.aligned(i) and i>0:
            _line(center+Vector2(-19,-35),center+Vector2(19,-35),Color("fa946d"),2.5)
    var tangent:=Vector2.UP.rotated((instrument.focus+.5)*PI*.5)
    _line(c-tangent*10,c+tangent*(r-67),metal,3.7)
    _bolt(c,8)
    _label("시작",c+Vector2(68,-148),62,19,milk,g.pen)
    _joint_symbol(c+Vector2(18,-148),sample.rule[0],metal,11)
    _label("끝",c+Vector2(-57,-148),45,19,milk,g.pen)
    _joint_symbol(c+Vector2(-19,-148),sample.rule[1],metal,11)
    _label("시계 방향",c+Vector2(0,148),155,21,metal,g.pen)
    _arrow(c+Vector2(63,148),1,metal,7)
    _label("조각 순서",Vector2(429,44),225,19,milk,g.pen)
    _label("들어오는 홈       나가는 홈",Vector2(429,347),276,18,milk,g.pen)


func _film_at(row:int,frame:int) -> Vector2:
    return strip_origin+Vector2(frame,row)*strip_spacing


func _cel(center:Vector2,frame:int,extent:Vector2) -> void:
    if frame>=sample.frames.size() or not sample.frames[frame]: return
    var tex:=sample.frames[frame]
    var dim:=tex.get_size()
    var fit:=dim*minf(extent.x/dim.x,extent.y/dim.y)
    draw_texture_rect(tex,Rect2(center-fit*.5,fit),false)


# A film cell has two short lines between the pin and the underline.
# Keep both words of a clue such as "Fatal accident".
static func film_lines(copy: String, font: Font) -> PackedStringArray:
    if font.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x > FILM_WIDTH:
        return copy.split(" ",false,1)
    return PackedStringArray([copy])


func _splice() -> void:
    var frame:=instrument.parts[2]
    var next_frame:=instrument.paired_frame()
    for row in 2:
        var active:=instrument.paired_film() or row==instrument.focus
        var tint:=metal if active else cold
        var origin:=_film_at(row,0)
        var start:=origin-Vector2(38,39)
        draw_rect(Rect2(start,Vector2(5*strip_spacing.x+76,78)),Color("10222e"))
        for i in 6:
            var p:=_film_at(row,i)
            var selected:=i==(next_frame if row else frame)
            var cell:=Rect2(p-Vector2(37,28),Vector2(74,56))
            draw_rect(cell,Color("ffedc6") if selected else Color("355262"))
            if selected and active:
                draw_rect(cell.grow(2),metal,false,2.4,true)
            for j in 5:
                for side in [-1,1]:
                    draw_rect(Rect2(p.x-33+j*15,p.y+side*34-2,6,4),Color(milk,.63))
            var lines := film_lines(tr(sample.labels[2+row*6+i], &"dial"),g.face)
            var ink := wood if selected else milk
            if lines.size() == 2:
                var half := Vector2.DOWN * strip_line_pitch * 0.5
                _draw_caption(lines[0],p-half,FILM_WIDTH,16,ink,g.face)
                _draw_caption(lines[1],p+half,FILM_WIDTH,16,ink,g.face)
            else:
                _draw_caption(lines[0],p,FILM_WIDTH,20,ink,g.face)
            if instrument.parts[row]==i:
                draw_texture_rect(pin,Rect2(p+Vector2(10,-48),Vector2(33,33)),false)
                _line(p+Vector2(-17,20),p+Vector2(17,20),vermilion if selected else metal,3)
        var label_at:=Vector2((start.x+18)*.5,origin.y)
        _label(sample.labels[row],label_at,start.x-21,20,tint,g.pen)
        if active:
            _line(label_at+Vector2(-24,18),label_at+Vector2(24,18),tint,2.4)
            _diamond(label_at+Vector2(0,18),5,tint)
    var p:=_film_at(0,frame)
    var bottom:=_film_at(1,next_frame)
    if next_frame < frame:
        _arrow(p+Vector2(13,49),1,metal)
        _arrow(bottom-Vector2(13,49),1,metal)
    else:
        _line(p+Vector2(0,38),bottom-Vector2(0,38),metal,3)
    _line(bottom+Vector2(0,39),bottom+Vector2(0,55),metal,2)
    _diamond(bottom+Vector2(0,57),5,metal)
    draw_rect(Rect2(48,256,494,86),Color("10222e"))
    for n in 6:
        var center:=frame_origin+Vector2(n*frame_spacing,0)
        var selected:=frame==n
        var shot:=Rect2(center-Vector2(37,34),Vector2(74,68))
        draw_rect(shot,Color("ffe5b3") if selected else Color("bcb594"))
        _cel(center,n,Vector2(70,59))
        if selected: draw_rect(shot.grow(2),metal,false,2.8,true)
    _arrow(frame_origin+Vector2(-54,0),-1,metal)
    _arrow(frame_origin+Vector2(5*frame_spacing+53,0),1,metal)
    var caption:="두 띠가 흐르는 중" if instrument.running else "멈춘 필름"
    if sample.face=="cut": caption="역재생 중" if instrument.running else "손짓 → 다음 말"
    if sample.face=="sync": caption="두 띠 동시 노출"
    _label(caption,Vector2(295,359),280,18,milk,g.pen)


func _pan_y(side:int) -> Vector2:
    return fulcrum+Vector2.RIGHT.rotated(_angle)*beam*side+Vector2.DOWN*113


func _rack(i:int) -> Vector2:
    var span:=508.0/instrument.rows()
    return Vector2(295+span*(i-(instrument.rows()-1)*.5),306)


func _scale() -> void:
    var backup:=sample.rule[1]==3
    var cups:=sample.rule[1]==2
    var left:=instrument.load_on(1)
    var right:=instrument.load_on(2)
    var balanced:=left>0 and left==right
    var c:=fulcrum
    var tint:=cold if balanced else metal
    var arm:=Vector2.RIGHT.rotated(_angle)*beam
    _line(c+Vector2(0,10),c+Vector2(0,130),metal,9)
    for i in 4:
        _line(c+Vector2(-20-7*i,118+6*i),c+Vector2(20+7*i,118+6*i),metal,4.0)
    _line(c+Vector2.UP*46,c+Vector2.DOWN*20,tint,3)
    draw_arc(c,57,-PI*.66,-PI*.34,30,Color(milk,.7),2.0,true)
    _line(c,c+Vector2.UP.rotated(_angle*1.9)*58,tint,3.6)
    _line(c-arm,c+arm,tint,6)
    _bolt(c,12.0)
    _ring(c,19,metal)
    for side in [-1,1]:
        var pan:=_pan_y(side)
        var tip:Vector2=c+arm*side
        var clipped:bool=side<0 and sample.rule[0]>0
        _bolt(tip,7.5)
        var names:=PackedStringArray()
        if clipped: names.append("고정" if backup else "납 8kg")
        for i in instrument.rows():
            if instrument.parts[i]==(1 if side<0 else 2):
                names.append(sample.labels[i])
        var label:=("왼쪽" if side<0 else "오른쪽") if not backup else ("오토" if side<0 else "첨탑")
        if cups: label+=" 온기"
        _label(label,Vector2(c.x+beam*side,46),180,22,milk,g.pen)
        for d in [-1,1]:
            _line(tip,pan+Vector2(d*93,0),Color(tint,.7),2.2)
            _line(tip+Vector2(d*28,36),pan+Vector2(d*58,0),Color(tint,.45),1.3)
        if not names.is_empty():
            var n:=names.size()
            for j in n:
                var step:=26 if n>2 else 34
                var pos:=pan+Vector2(0,-step*.5-j*step)
                _card(pos,Vector2(131-j*7,step+2),false)
                _label(names[j],pos,116-j*7,18,wood)
        _line(pan-Vector2(99,0),pan+Vector2(99,0),tint,5)
        _line(pan-Vector2(73,-6),pan+Vector2(73,6),Color(tint,.6),3)
        if backup:
            var load_value:=left if side<0 else right
            for j in load_value:
                draw_circle(pan+Vector2((j-.5*(load_value-1))*13,16),3.6,milk)
    var span:=508.0/instrument.rows()
    for i in instrument.rows():
        var p:=_rack(i)
        var active:=instrument.focus==i
        var side:=instrument.parts[i]
        if active: p.y-=4+sin(_stroke*PI)*2
        _card(p,Vector2(span-4,78),active)
        _label(sample.labels[i],p+Vector2.UP*8,span-34,20,wood)
        if backup:
            for j in sample.marks[i]:
                draw_circle(p+Vector2((j-.5*(sample.marks[i]-1))*12,17),3.9,vermilion)
        else:
            _label(["대기","왼쪽","오른쪽"][side],p+Vector2.DOWN*17,span-36,17,vermilion,g.pen)
        if side>0: draw_texture_rect(pin,Rect2(p+Vector2(span*.5-32,-47),Vector2(30,30)),false)

## 종이 위를 클릭하면 그 자리를 고른 뒤 해당 키와 같은 동작을 한다.
func hit(at: Vector2) -> int:
    if insert:
        return insert.hit(insert.get_transform().affine_inverse()*at)
    match sample.kind:
        "watch": return $Pocket.hit(at,instrument)
        "stamp":
            if at.y<64:
                if sample.face=="perforations" and absf(at.x-295)<82: return KEY_NONE
                return KEY_W if at.x<295 else KEY_S
            for i in 6:
                if Rect2(_sample_center(i)-Vector2(79,65),Vector2(158,132)).has_point(at):
                    instrument.focus=i
                    return KEY_F
        "spectrum":
            if absf(at.y-gate_origin.y)<41: return KEY_NONE
            var row:=int(at.y>gate_origin.y)
            instrument.focus=row
            var mid:=_gate(instrument.parts[row]).x+(8-instrument.travel(row))*.5*gate_spacing
            if absf(at.x-mid)<gate_spacing*.5: return KEY_F
            return KEY_A if at.x<mid else KEY_D
        "clock":
            for i in 4:
                var d:=at-_joint_row(i)
                if absf(d.y)<34 and absf(d.x)<127:
                    instrument.focus=i
                    if absf(d.x)<66: return KEY_F
                    return KEY_A if d.x<0 else KEY_D
            if sample.face=="timetable":
                var offset:=at-dial_center
                if offset.y>=16 and offset.y<=127 and absf(offset.x)<=86:
                    instrument.focus=clampi(floori(offset.x/43.0+2),0,3)
                return KEY_NONE
            if at.distance_to(dial_center)<dial_radius+28:
                instrument.focus=floori(fposmod((at-dial_center).angle()+PI*.5,TAU)/(PI*.5))
                return KEY_NONE
        "film":
            for i in 6:
                for track in 2:
                    var d:=at-_film_at(track,i)
                    if absf(d.y)<41 and absf(d.x)<=strip_spacing.x*.5:
                        if instrument.paired_film():
                            instrument.parts[2]=posmod(i-int(track==1 and sample.face=="cut"),instrument.FRAMES)
                            return KEY_F
                        instrument.focus=track
                        instrument.parts[2]=i
                        return KEY_F
            if at.y>249:
                instrument.running=false
                if at.x<frame_origin.x-40:
                    return KEY_A
                if at.x>frame_origin.x+5*frame_spacing+40:
                    return KEY_D
                instrument.parts[2]=clampi(roundi((at.x-frame_origin.x)/frame_spacing),0,5)
        "balance":
            for i in instrument.rows():
                var d:=at-_rack(i)
                if absf(d.y)<44 and absf(d.x)<254.0/instrument.rows():
                    instrument.focus=i
                    return KEY_NONE
            if at.y<259:
                if absf(at.x-fulcrum.x)<48: return KEY_F
                return KEY_A if at.x<fulcrum.x else KEY_D
    return KEY_NONE
