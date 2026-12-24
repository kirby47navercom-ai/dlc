extends Control
## 노라가 걸어온 길은 실제 프레임을 찍는다. 눈금과 물증, 천장 경로는 각 거리 씬의 좌표를 따른다.
const B=preload("res://reconstruction/log.gd")
const DARK=Color("0e2635")
const BONE=Color("fff3ce")
const FONT=preload("res://interface/press/tag.tres")
const BODY=preload("res://interface/press/body.tres")
@export var inks:=PackedColorArray([Color("ffcf77"),Color("89e8ef"),Color("e9fbbc"),Color("ffb898"),Color("ffdfb0")])
@export var medals:Array[Texture2D]
@export_range(120,240,1) var radius:=189.0
@export_range(.6,2.5,.1) var period:=1.46
var names:=[
    ["바닥에 남은 진동","실린 무게와 빈 울림","벽 너머 구동음","두 겹으로 울린 박자"],
    ["걸음의 선후","사건의 시각","겹쳐 보는 발자국","기록의 절단선"],
    ["난간 미리 보기","가려진 물증","고가 통로의 배선"],
    ["끊긴 진술","어긋난 어절","기록과 대조"],
    ["네모 끝 반쪽 홈","막 뒤의 윤곽","지워진 풍경","구름 너머의 햇빛"]]
var view
var ink:Color
var tier:=0
var at:Vector2
var t:=0.0


func _draw() -> void:
    if not view or not view.active:return
    at=view.focus()
    t=view.clock
    tier=view.rank
    ink=inks[view.side]
    var pulse:=sin(t*1.8)
    for i in 4:
        var a:=PI*.25+i*PI*.5
        var step:=.12+.02*pulse
        draw_arc(at,radius,a-step,a+step,28,DARK,7,true)
        draw_arc(at,radius,a-step,a+step,28,ink,3,true)
        draw_circle(at+Vector2.from_angle(a)*(radius+8),3,BONE)
    match view.side:
        B.SOUND:_hear()
        B.TIME:_time()
        B.LENS:_sight()
        B.VOICE:_words()
        B.LAYER:_seam()
    if view.side in [B.LAYER,B.LENS] and view.achieved(4,0):_optics()


func _ink(from:Vector2,to:Vector2,color:Color,width:=3.0) -> void:
    draw_line(from,to,Color(DARK,.85*color.a),width+3,true)
    draw_line(from,to,color,width,true)


func _notification(what: int) -> void:
    if what == NOTIFICATION_TRANSLATION_CHANGED:
        queue_redraw()


func _text(p:Vector2,words:String,font:Font=FONT,points:=22) -> void:
    words = tr(words)
    var span:=font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
    var start:=Vector2(clampf(p.x-span*.5,20.0,maxf(20.,1580-span)),clampf(p.y,67.,797.))
    draw_string_outline(font,start,words,HORIZONTAL_ALIGNMENT_LEFT,-1,points,7,DARK)
    draw_string(font,start,words,HORIZONTAL_ALIGNMENT_LEFT,-1,points,BONE)


func _direction(origin:Vector2,to:Vector2,color:Color) -> void:
    var axis:=origin.direction_to(to)
    var perp:=axis.orthogonal()
    _ink(origin,to,color,2)
    for i in [-1,1]:_ink(to,to-12.0*axis+9.0*i*perp,color,2.4)


func _plate(p:Vector2,mass:int,muted:=false) -> void:
    var scale_:=1.0+.115*mass
    var base:=Color(ink,.6 if muted else .95)
    for i in 3:
        var frac:=fposmod(t/period+.29*i,1.0)
        var value:=pow(sin(frac*PI),.73)
        var width:float=(21+frac*54)*scale_
        draw_set_transform(p,0,Vector2(1,.27))
        draw_arc(Vector2.ZERO,width,0,TAU,64,Color(DARK,value*.62),9.,true)
        draw_arc(Vector2.ZERO,width,0,TAU,64,Color(base,value*base.a),5.,true)
        draw_set_transform(Vector2.ZERO)
    if not muted and tier>=2:
        for j in 23:
            var h:float=3+absf(sin(t*6-j*.61)*cos(t*1.4-j*.08))*scale_*17
            var center:=p+Vector2((j-11)*6,-28)
            _ink(center-Vector2.UP*h*.35,center+Vector2.UP*h,base,2.)


func _hear() -> void:
    var hero:Vector2=view.game.hero.get_global_transform_with_canvas().origin
    _plate(hero+Vector2(0,4),0,true)
    var wall:Node2D
    var best:=INF
    for item:Node2D in view.candidates():
        if not view.allowed(item):continue
        var p:=item.get_global_transform_with_canvas().origin
        var d:=p.distance_to(Vector2(800,480))
        if p.x>20 and p.x<1580 and p.y>20 and p.y<810:
            _plate(p,view.load_index(item),item!=view.anchor)
        elif d<best and (str(item.name) not in ["NPC","a","b","diary"]):
            wall=item
            best=d
    for i in view.wave_archive.size():
        var ref:Dictionary=view.wave_archive[i]
        var point:Vector2=get_viewport().canvas_transform*ref.world
        var stamp:=point.clamp(Vector2(113,167),Vector2(1487,731))
        var span:float=50.+ref.value*6.
        draw_set_transform(stamp,0.,Vector2(1.,.27))
        draw_arc(Vector2.ZERO,span,0.,TAU,54,DARK,10.,true)
        draw_arc(Vector2.ZERO,span,0.,TAU,54,Color("96e4ef"),5.,true)
        draw_set_transform(Vector2.ZERO)
        var label:="긴 울림" if ref.value>4 else ("빈 울림" if ref.value==0 else "짧은 울림")
        _text(stamp+Vector2(0,-79-37*i),("%d   "%(i+1))+label,BODY,19)
    if tier>=3 and wall and not view.quiet:
        var end:=wall.get_global_transform_with_canvas().origin
        var edge:=end.clamp(Vector2(54,170),Vector2(1546,762))
        _direction(edge+edge.direction_to(Vector2(800,450))*72,edge,ink)
        _text(edge+Vector2.UP*34,wall.caption,BODY,20)
    if tier>=4 and not view.quiet:
        for x in [32,1568]:
            for i in 43:
                var phase:=fposmod(t*1.35-i/42.,1.0)
                var l:=3+30*exp(-absf(phase-.25)*38)+21*exp(-absf(phase-.43)*34)
                var p:=Vector2(x,271+8*i)
                _ink(p,p+Vector2(l if x==32 else -l,0),ink,2.5)


func _print(frame:Dictionary,ghost:float) -> void:
    var xf:=get_viewport().canvas_transform
    draw_set_transform_matrix(xf*frame.xf)
    draw_texture_rect(frame.texture,frame.rect,false,Color(ink,ghost))
    if frame.eye:
        draw_set_transform_matrix(xf*frame.bird)
        var rect:Rect2=frame.shape
        if frame.flick:
            rect.size.x=-rect.size.x
        draw_texture_rect(frame.eye,rect,false,Color(BONE,ghost*.89))
    draw_set_transform_matrix(Transform2D.IDENTITY)


func _time() -> void:
    var frames:Array=view.frames
    var xf:=get_viewport().canvas_transform
    if frames.size()>=2:
        for i in range(1,frames.size()):
            var here:Vector2=xf*frames[i-1].pos+Vector2.UP*5
            var there:Vector2=xf*frames[i].pos+Vector2.UP*5
            if here.distance_to(there)<4:continue
            var color:=Color(ink,.38+.60*i/frames.size())
            if i%3==1:_direction(here,there,color)
            else:_ink(here,there,color,2.5)
        var pos:=roundi(fposmod(t*.43,1.0)*(frames.size()-1))
        if tier>=3:
            for lag in [6,3,0]:
                if pos>=lag:_print(frames[pos-lag],.46-.049*lag)
    if tier<2:return
    var ref:int=view.game.zone
    if view._back:ref=B.DISTRICTS[view.game.reconstruction.episode]
    var words:String=view.event_marks[ref]
    if ref == 1 and not view.game.state.research.proved("watch"):
        words = "멎은 회중시계"
    var center:=at+Vector2(0,-215)
    center=center.clamp(Vector2(530,180),Vector2(1320,585))
    _ink(center-Vector2(210,0),center+Vector2(210,0),ink,2.0)
    for i in range(-15,16):
        var y:=13 if i%5==0 else 6
        var p:=center+Vector2(i*14,0)
        _ink(p-Vector2(0,y),p+Vector2(0,y),ink,2)
    if view.pin>=0.:
        var pinned:=center+Vector2(400*(view.pin-.5),0)
        draw_line(pinned-Vector2(0,12),pinned+Vector2(0,32),Color("ffc874"),4,true)
        draw_circle(pinned+Vector2(0,37),7,Color("ffc874"))
        if not frames.is_empty():
            var frame_:Dictionary=frames[roundi(view.pin*(frames.size()-1))]
            var marker:Vector2=xf*frame_.pos
            draw_dashed_line(marker,pinned+Vector2(0,38),Color("ffc874"),2.,12.)
    var tick:=center+Vector2(400*(fposmod(t*.43,1.0)-.5),0)
    _ink(tick-Vector2(0,21),tick+Vector2(0,21),BONE,5)
    _text(center+Vector2(0,-26),words,BODY,21)
    if tier>=4:
        for x in [-1,1]:
            var p:=center+Vector2(x*7,0)
            _ink(p-Vector2(0,20),p+Vector2(0,33),Color("ff9e6c"),2.8)


func _sight() -> void:
    for sign_ in [-1,1]:
        _ink(at+Vector2(16*sign_,0),at+Vector2(34*sign_,0),ink,1.8)
        _ink(at+Vector2(0,16*sign_),at+Vector2(0,34*sign_),ink,1.8)
    if tier>=2:
        var spots:Array=view.game.reconstruction.room.station.get_children() if view._back else view.game.roofs.get_node("Records").get_children()
        for site:Node2D in spots:
            if not view._back and not site.available:continue
            var p:=site.get_global_transform_with_canvas().origin+Vector2(0,-85)
            if not Rect2(-240,-480,2080,1400).has_point(p) and tier<3:continue
            var in_frame:=p.clamp(Vector2(64,74),Vector2(1536,765))
            if p.distance_to(in_frame)<50.0:_direction(in_frame+Vector2.UP*54,in_frame,ink)
            if view._back:continue
            if p.distance_to(in_frame)<50.0:_text(in_frame+Vector2.UP*69,site.location,BODY,20)
            if tier<3:continue
            var from:Vector2=site.get_global_transform_with_canvas().origin
            for i in range(site.waypoints.size()-1,-1,-1):
                var point:=view.game.roofs.get_node_or_null(NodePath(site.waypoints[i])) as Node2D
                if not point:continue
                var to:=point.get_global_transform_with_canvas().origin
                draw_dashed_line(from,to,DARK,6.,18.)
                draw_dashed_line(from,to,ink,3.,18.)
                draw_circle(to,6,ink)
                from=to
    if not view._back:
        var target:Node2D=view.next_waypoint()
        if target:
            var to:=target.get_global_transform_with_canvas().origin.clamp(Vector2(74,78),Vector2(1510,780))
            _direction(to+Vector2(-51,33),to,BONE)


func _words() -> void:
    var p:=at+Vector2.UP*129
    p=p.clamp(Vector2(168,134),Vector2(1425,666))
    for j in 37:
        var x:float=(j-18)*7.5
        var mark:=absf(x)<19.0 or (tier>=2 and j in [5,6,7])
        var h:=2. if mark else 3+11*absf(cos(t*4+x*.08)+sin(x*.12))
        var n:=p+Vector2(x,0)
        _ink(n+Vector2.UP*h,n-Vector2.UP*h,Color("df7345") if mark else ink,3.)
    if not view.caption.visible:
        _text(p+Vector2(0,-35),"기록을 들은 주민 앞에서 대조한다.",BODY,20)
    elif tier>=3 and view.caption.get_node("Evidence").visible:
        var end:Vector2=view.caption.position+Vector2(0,.5*view.caption.size.y)
        draw_dashed_line(p.clamp(Vector2(160,180),Vector2(1440,637)),end,Color(ink,.69),3,10)


func _seam() -> void:
    var x:=at.x+114+14*sin(t*1.7)
    var start:=at+Vector2(x-at.x,-154)
    var shape:=PackedVector2Array([start,start+Vector2(0,100),start+Vector2(-33,100),
            start+Vector2(-33,129),start+Vector2(0,129),start+Vector2(0,303)])
    draw_polyline(shape,Color(DARK,.7),7,true)
    draw_polyline(shape,ink,2.8,true)
    if view.achieved(3,0):
        for i in 31:
            var p:=start+Vector2(16,i*10)
            _ink(p,p+Vector2(16 if i%5==0 else 6,0),ink,1.4)
    if tier>=2:
        var k:float=101 if view.focused else 31
        for i in 4:
            var h:=at.y-65+i*46
            _ink(Vector2(x+6,h),Vector2(x+k,h-9),Color(ink,.77),1.8)
    if tier==4:
        for j in 6:
            var from:=at+Vector2(-218+j*28,-348)
            var to:=at+Vector2(-30+j*22,15)
            draw_line(from,to,Color(ink,.12+.045*sin(t+j)),7.,true)


func _optics() -> void:
    if not view.anchor:return
    var spot:Vector2=view.anchor.get_global_transform_with_canvas().origin
    var lens:=at+Vector2(136.+19.*sin(t*1.13),-54.)
    if lens.distance_to(spot)>675.:return
    draw_dashed_line(lens,spot,DARK,4.,10.)
    draw_dashed_line(lens,spot,BONE,2.,10.)
    draw_circle(lens,7,ink,false,2.4,true)
    draw_circle(spot,9,ink,false,2.4,true)
