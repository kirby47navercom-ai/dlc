@tool
extends Control
const Typeset := preload("res://interface/language/typeset.gd")
## 분 단위로 대조하는 원판. 900×350 기준으로 인스펙터에서 미리 본다.
const Check=preload("res://reconstruction/crossings/proof.gd")
const BODY=preload("res://interface/press/body.tres")
const TAG=preload("res://interface/press/tag.tres")
const INK=Color("112939")
const AQUA=Color("80f0df")
const GOLD=Color("ffcf74")
const RED=Color("fb896c")
const CREAM=Color("fff3d1")
const BRICK=Color("9c3723")
signal adjusted(finished:bool)
const PAPER:=Vector2(900,350)
const OUT:=Vector2i(-1,-1)
@export_range(10,60,1,"suffix:px") var drag_step:=23.0
@export var exhibits:Array[Texture2D]
@export_range(140,183,1) var paired_register_width:=170.0
@export var sky:Texture2D
@export var negative:Texture2D
@export_range(0,4) var page:=0:
    set(value):
        page=value
        _preview()
@export_range(0,1) var path:=0:
    set(value):
        path=value
        _preview()
@export_range(.03,.32,.01,"suffix:s") var speed:=.13
var exam
var clock:=0.0
var impact:=0.0
var age:=0.0
var elapsed:=0.0
var _from:=[]
var _xy:Vector2
var _progress:=0
var _origin:Vector2
var _pitch:Vector2
var _count:Vector2i
var _hit:Vector2
var _hover:=OUT
var _grab:=OUT
var _start:Vector2
var _steps:=0
var _prior:Array=[]


func _ready() -> void:
    _preview()
    if not Engine.is_editor_hint():
        set_process(false)
        mouse_exited.connect(func(): _hover=OUT)
        visibility_changed.connect(func():
            if not is_visible_in_tree():cancel_drag())


func _preview() -> void:
    if Engine.is_editor_hint() and is_node_ready():
        var inspecting:=Check.new()
        inspecting.open(page,path)
        assign(inspecting)


func assign(model) -> void:
    _hover=OUT
    _grab=OUT
    exam=model
    match exam.index:
        0:
            if exam.route==0:_grid(Vector2(121,277),Vector2(94,1),Vector2i(8,1),Vector2(94,68))
            else:_grid(Vector2(206,172),Vector2(84,1),Vector2i(8,1),Vector2(84,270))
        1:_grid(Vector2(252,94),Vector2(102,80),Vector2i(5,3),Vector2(102,80))
        2:
            if exam.route==0:_grid(Vector2(239,169.5),Vector2(211,1),Vector2i(3,1),Vector2(211,226))
            else:_grid(Vector2(355,69),Vector2(51,48),Vector2i(7,5),Vector2(51,48))
        3:_grid(Vector2(164,161),Vector2(286,1),Vector2i(3,1),Vector2(278,272))
        4:_grid(Vector2(150,168),Vector2(201,1),Vector2i(4,1),Vector2(194,250))
    clock=0
    age=0
    impact=0.0
    elapsed=speed
    _from=exam.values.duplicate()
    _xy=Vector2(exam.x,exam.y)
    _progress=exam.stage
    set_process(true)
    queue_redraw()


func _grid(origin:Vector2,pitch:Vector2,count:Vector2i,hit:Vector2) -> void:
    _origin=origin
    _pitch=pitch
    _count=count
    _hit=hit


func _pick(p:Vector2) -> Vector2i:
    if not exam or exam.won:return OUT
    var cell:=Vector2i(((p-_origin)/_pitch).round())
    if _count.y==1:cell.y=0
    if not Rect2i(Vector2i.ZERO,_count).has_point(cell):return OUT
    var gap:=(p-_origin-Vector2(cell)*_pitch).abs()*2.0
    return cell if gap.x<=_hit.x and gap.y<=_hit.y else OUT


func _has_point(local:Vector2) -> bool:
    return size.x>0 and size.y>0 and _pick(local*PAPER/size)!=OUT


func on_paper(at:Vector2) -> bool:
    return Rect2(Vector2.ZERO,size).has_point(get_global_transform_with_canvas().affine_inverse()*at)


func dragging() -> bool:
    return _grab!=OUT


func cancel_drag() -> void:
    if not dragging():return
    _grab=OUT
    before()
    exam._restore(_prior)
    advance()
    adjusted.emit(true)


func _move(cell:Vector2i,delta:int) -> void:
    if cell==OUT or (not delta and cell==Vector2i(exam.x,exam.y)):return
    before()
    exam.point(cell,delta)
    advance()
    adjusted.emit(false)


func _drag(p:Vector2) -> void:
    if exam.index==3 or (exam.index==2 and exam.route==0):
        var distance:=p.x-_start.x if exam.index==3 and exam.route==0 else p.y-_start.y
        var steps:=roundi(distance/drag_step)
        _move(_grab,steps-_steps)
        _steps=steps
    else:_move(_pick(p),0)


func _finish() -> void:
    _grab=OUT
    if _prior==exam.snapshot():return
    exam.remember(_prior)
    adjusted.emit(true)


func _gui_input(event:InputEvent) -> void:
    if not event is InputEventMouse or not exam or exam.won:return
    var p:Vector2=event.position*PAPER/size
    _hover=_pick(p)
    if event is InputEventMouseMotion:
        if dragging():_drag(p)
        return
    if not event is InputEventMouseButton:return
    if not event.pressed:
        if event.button_index==MOUSE_BUTTON_LEFT and dragging():
            _drag(p)
            _finish()
        return
    if _hover==OUT or dragging():return
    _prior=exam.snapshot()
    if event.button_index==MOUSE_BUTTON_LEFT:
        _grab=_hover
        _start=p
        _steps=0
        _move(_grab,0)
    elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
        var step:=1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
        if exam.index in [0,4]:
            _move(Vector2i(posmod(exam.x+step,_count.x),0),0)
        elif exam.index==1:
            _move(Vector2i(_hover.x,posmod(exam.y+step,_count.y)),0)
        else:_move(_hover,step)
        _finish()
    accept_event()


func before() -> void:
    _from=exam.values.duplicate()
    _xy=Vector2(exam.x,exam.y)
    _progress=exam.stage


func advance() -> void:
    elapsed=0.0
    if exam.impact:impact=1.0
    queue_redraw()


func _process(dt:float) -> void:
    if not exam or not is_visible_in_tree():return
    clock+=dt
    elapsed=minf(speed,elapsed+dt)
    if exam.won:age+=dt
    impact=maxf(0.,impact-dt*2.55)
    queue_redraw()


func _draw() -> void:
    if not exam or exhibits.size()<16:return
    var k:=size/PAPER
    draw_set_transform(Vector2.ZERO,0.,k)
    match exam.index:
        0:_watch()
        1:_shelf()
        2:_sky()
        3:_press()
        4:_hearing()
    if not exam.won and not dragging() and _hover!=OUT and _hover!=Vector2i(exam.x,exam.y):
        var center:=_origin+Vector2(_hover)*_pitch
        _box(center,_hit.x-6,_hit.y-6,AQUA)
    if impact>0:
        draw_rect(Rect2(21,17,858,316),Color(RED if not exam.warning.is_empty() else AQUA,.8*impact),false,3)
    if exam.won:
        var f:=smoothstep(0.,.95,age)
        for j in 3:
            var x:float=90+f*780-j*21
            draw_line(Vector2(x-40,32),Vector2(x+5,305),Color(CREAM,(1.-f)*.23),8+j*3,true)


func _lerp(a:float,b:float) -> float:
    return lerpf(a,b,smoothstep(0.,speed,elapsed))


func _cursor() -> Vector2:
    return Vector2(_lerp(_xy.x,exam.x),_lerp(_xy.y,exam.y))


func _turn(col:int,modulus:int) -> float:
    var half:=floori(modulus*.5)
    var diff:=posmod(int(exam.values[col]-_from[col])+half,modulus)-half
    return float(exam.values[col])-_lerp(diff,0.)


func _notification(what: int) -> void:
    if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_PAUSED]:
        cancel_drag()
    if what == NOTIFICATION_TRANSLATION_CHANGED:
        queue_redraw()


func _text(p:Vector2,label:String,col:=CREAM,sz:=23,hand:=false) -> void:
    label = tr(label)
    var font:Font=TAG if hand else BODY
    sz = Typeset.point_size(font,label,170,sz)
    var span:=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
    var where:=p-Vector2(span*.5,0)
    if col!=INK and col!=BRICK:
        draw_string_outline(font,where,label,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,4,INK)
    draw_string(font,where,label,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,col)


func _art(id:int,p:Vector2,breadth:float,rotation_:float=0.,color:=Color.WHITE) -> void:
    var item:Texture2D=exhibits[id]
    var k:=size/Vector2(900,350)
    var s:=item.get_size()*breadth/maxf(item.get_width(),item.get_height())
    draw_set_transform(p*k,rotation_,k)
    draw_texture_rect(item,Rect2(-s*.5,s),false,color)
    draw_set_transform(Vector2.ZERO,0.,k)


func _box(p:Vector2,w:float,h:float,c:=GOLD) -> void:
    var span:=Vector2(w,h)
    draw_rect(Rect2(p-span*.5,span),Color(c,.075))
    for sx in [-1,1]:
        for sy in [-1,1]:
            var key:=p+span*Vector2(sx,sy)*.5
            draw_line(key,key-Vector2(sx*14,0),c,3,true)
            draw_line(key,key-Vector2(0,sy*14),c,3,true)


func _arrow(p:Vector2,to:Vector2,hue:Color) -> void:
    draw_line(p,to,hue,2.6,true)
    var dir:=p.direction_to(to)
    for sign_ in [-1,1]:
        draw_line(to,to-dir*12+dir.orthogonal()*6*sign_,hue,2.4,true)


func _point(p:Vector2,turns:float,reach:float,col:Color,w:float) -> void:
    var tip:=p+Vector2.from_angle(turns*TAU-PI*.5)*reach
    draw_line(p,tip,INK,w+2.0,true)
    draw_line(p,tip,col,w,true)


func _hands(center:Vector2, width:float, minute:float, angle:=0.0) -> void:
    var ratio:=width/183.0
    var p:=center+Vector2(0,15*ratio).rotated(angle)
    _point(p,(10.+minute/60.)/12.+angle/TAU,33.*ratio,INK,5.*ratio)
    _point(p,minute/60.+angle/TAU,47.*ratio,BRICK,2.4*ratio)
    draw_circle(p,4*ratio,INK)


func _register(x:float, minute:int, label:String, color:Color) -> void:
    var ratio:=paired_register_width/237.0
    _art(1,Vector2(x,133),paired_register_width)
    _text(Vector2(x,58),label,color,22)
    _text(Vector2(x-43*ratio,133+19*ratio),"10",color,27,true)
    _text(Vector2(x+42*ratio,133+19*ratio),"%02d"%minute,color,27,true)


func _watch() -> void:
    if exam.route==0:
        var now:int=exam.MOMENTS[exam.x]
        var before:int=exam.MOMENTS[int(_xy.x)]
        for k in 2:
            var p:=Vector2(201+498*k,135)
            _art(0,p,183)
            _hands(p,183,_lerp(before,now))
        if exam.marks:
            var first:=0
            while first+1<exam.MOMENTS.size() and not (exam.marks & (1<<first)):
                first+=1
            _register(361,exam.MOMENTS[first],"고정 시각",AQUA)
            _register(539,now,"대조 시각",GOLD)
            if exam.won:
                _text(Vector2(450,225),tr("간격 %d분")%(now-exam.MOMENTS[first]),CREAM,23)
        else:
            _art(1,Vector2(450,135),237)
            _text(Vector2(407,154),"10",GOLD,35,true)
            _text(Vector2(492,154),"%02d"%now,GOLD,35,true)
            draw_dashed_line(Vector2(292,156),Vector2(336,156),AQUA,2.,7.)
            draw_dashed_line(Vector2(564,156),Vector2(608,156),AQUA,2.,7.)
    else:
        _art(2,Vector2(112,89),91,sin(clock*3.)*.18)
        _art(0,Vector2(112,184),86)
        _hands(Vector2(112,184),86,30)
        for k in 2:
            var y:=94+k*88
            draw_line(Vector2(176,y),Vector2(830,y),Color(CREAM,.29),1.8)
            for i in 8:
                var p:=Vector2(_origin.x+i*_pitch.x,y)
                if exam.SWITCH[i]&(1<<k):
                    for j in 12:
                        var v:=3.+sin(j*2.7+clock*2.)*6.+18.*sin(PI*j/12)
                        var pos:=p+Vector2(j*4-22,0)
                        draw_line(pos-Vector2(0,v),pos+Vector2(0,v),GOLD if not k else AQUA,2.4,true)
                else:draw_circle(p,6,CREAM,false,2,true)
    var left:=_origin.x
    var stride:=_pitch.x
    for i in 8:
        var p:=Vector2(left+i*stride,277)
        if exam.marks&(1<<i):
            draw_circle(p,23,Color(AQUA,.18))
            draw_line(p+Vector2(-26,17),p+Vector2(26,17),AQUA,3.,true)
        _text(p+Vector2(0,8),("10:%02d"%exam.MOMENTS[i]) if exam.route==0 else str(i+1),AQUA if exam.marks&(1<<i) else CREAM,21)
    var cursor:=Vector2(left+_cursor().x*stride,277)
    if exam.route:_box(cursor-Vector2(0,105),74,264)
    else:_box(cursor,81,49)


func _shelf() -> void:
    var corner:=_origin
    var pitch:=_pitch
    for i in 15:
        var p:=corner+Vector2(i%5,floori(i*.2))*pitch
        draw_rect(Rect2(p-Vector2(46,35),Vector2(92,70)),Color("33505a"))
        draw_rect(Rect2(p-Vector2(46,35),Vector2(92,70)),Color("be9568"),false,1.)
        if exam.route==0:
            if i==8:_art(5,p,68)
            if i==4 and exam.stage>0:_art(4,p,78,-.06)
            if i in [1,4,6,12,13]:_art(6,p+Vector2(11 if exam.stage and i==4 else 0,7),51)
            if i==4 and exam.stage>0:_arrow(p-Vector2(65,40),p-Vector2(29,17),AQUA)
        else:
            if exam.marks&(1<<i):
                for j in 2:
                    var count:int=exam.RESONANT[i] if j else exam.HOT[i]
                    var place:=p+Vector2(19 if j else -19,0)
                    if count==0:draw_circle(place,7,CREAM,false,2.,true)
                    for l in count:
                        if j:draw_arc(place,6+5*l,-PI*.39,PI*.39,14,AQUA,3.,true)
                        else:
                            var o:=place+Vector2(l*9-9,3*sin(clock*5.+l))
                            draw_line(o+Vector2(-3,8),o+Vector2(3,-9),RED,3.5,true)
            else:draw_circle(p,4,Color("b0925c"))
    if exam.route==0:
        var joint:=corner+Vector2(3,1)*pitch
        for start:Vector2 in [joint-Vector2(0,123),joint-Vector2(393,0)]:
            draw_circle(start,9,GOLD)
            draw_circle(start,4,INK)
            draw_dashed_line(start,joint,CREAM,2,7)
        if exam.stage:draw_dashed_line(joint,corner+Vector2(4,0)*pitch,AQUA,3.,9.)
    else:
        _art(5,Vector2(109,142),116,.2)
        _art(6,Vector2(794,140),122)
        _text(Vector2(110,235),"불티",RED,22)
        _text(Vector2(794,235),"쇠울림",AQUA,22)
    _box(corner+_cursor()*pitch,99.,77.)


func _diamond(p:Vector2,c:Color,nick:=false,scale_:=1.0) -> void:
    var path_:=PackedVector2Array([Vector2(-15,0),Vector2(0,-19),Vector2(15,0),Vector2(0,19),Vector2(-15,0)])
    if nick:path_=PackedVector2Array([Vector2(-15,0),Vector2(-6,-11),Vector2(6,-11),Vector2(15,0),Vector2(0,19),Vector2(-15,0)])
    for i in path_.size():path_[i]=p+path_[i]*scale_
    draw_colored_polygon(path_,Color(INK,.55))
    draw_polyline(path_,c,3.2,true)


func _sky() -> void:
    if exam.route==0:
        var original:=negative if exam.won else sky
        for col in 3:
            var s:=Vector2(204,215)
            var top:=_origin+Vector2(_pitch.x*col,0)-s*0.5
            var rect:=Rect2(top,s)
            var offset:float=exam.error_at(col)+_turn(col,7)-exam.values[col]
            var uv:=original.get_size()
            var src:=Rect2(uv*Vector2(.13+.23*col,.18-offset*.04),uv*Vector2(.23,.64))
            draw_texture_rect_region(original,rect,src,Color.WHITE)
            var p:=top+Vector2(0,107+offset*23)
            var path_:=PackedVector2Array([p,p+Vector2(204,0)])
            if col==1:
                path_=PackedVector2Array([p,p+Vector2(84,0),p+Vector2(84,-32),p+Vector2(119,-32),p+Vector2(119,0),p+Vector2(204,0)])
            draw_polyline(path_,INK,6.,true)
            draw_polyline(path_,AQUA if exam.error_at(col)==0 else CREAM,2.7,true)
            if col==exam.x:_box(rect.get_center(),209,228)
        _arrow(Vector2(66,169),Vector2(131,169),AQUA)
        _arrow(Vector2(830,169),Vector2(765,169),AQUA)
    else:
        _art(7,Vector2(237,166),275)
        _art(8,Vector2(773,218),160)
        var spot:=_origin
        for j in 5:
            for i in 7:
                var p:=spot+Vector2(i,j)*_pitch
                draw_circle(p,3,Color(CREAM,.45))
        var center:=spot+Vector2(5,1)*_pitch
        draw_line(center+Vector2(-32,44),center+Vector2(-32,-44),Color(RED,.75),14,true)
        for i in 2:
            var p:=center+Vector2(0,-26+i*52)
            _diamond(p,AQUA,i==1,1.23)
        var cursor:=spot+_cursor()*_pitch
        var r:=_turn(0,4)*PI*.5
        _art(9,cursor,144,r,Color(1,1,1,.74))
        for i in 2:_diamond(cursor+Vector2(-26+i*52,0).rotated(r),GOLD,i==1)
        _box(cursor,61,62)


func _press() -> void:
    for i in 3:
        var p:=_origin+Vector2(_pitch.x*i,0)
        var error:float=exam.error_at(i)+_turn(i,7)-exam.values[i]
        var tilt:=error*12 if exam.route==0 else 0.
        var height:=error*18 if exam.route==1 else 0.
        var frame_:=Rect2(p-Vector2(119,71),Vector2(238,142))
        var paper:=PackedVector2Array([p+Vector2(-119,71+height),p+Vector2(-119+tilt,-71+height),
                p+Vector2(119-tilt,-71+height),p+Vector2(119,71+height)])
        draw_rect(frame_,Color(CREAM,.07))
        draw_rect(frame_,Color(CREAM,.33),false,2.)
        var color:=AQUA if exam.error_at(i)==0 else RED
        draw_colored_polygon(paper,Color(color,.14))
        var top:=p+Vector2(0,height)
        for j in 4:
            draw_line(paper[j],paper[(j+1)%4],color,2.,true)
            draw_circle(paper[j],3.5,color)
        if exam.route==0:
            var origin:=Vector2(p.x+tilt*1.5,42)
            for corner in [1,2]:draw_line(origin,paper[corner],Color(GOLD,.72),1.6,true)
            draw_circle(origin,4,GOLD)
            for j in 12:
                var g:=Vector2(p.x+(j-6)*12,285)
                var h:=5+absf(sin(clock*3+j*.55))*11.
                draw_line(g-Vector2.UP*h,g+Vector2.UP*h,CREAM,3.,true)
        else:
            draw_dashed_line(p-Vector2(128,-39),p+Vector2(128,39),CREAM,1.,8.)
            draw_line(top-Vector2(119,-39),top+Vector2(119,39),color,4.,true)
        if exam.error_at(i)==0:
            _text(top+Vector2(0,10),exam.LABELS[i],AQUA,28,true)
        else:
            _art(12,top,95,.08*error)
            _text(top+Vector2(0,6),str(i+1),GOLD,24)
            draw_line(top+Vector2(-72,16+tilt*.52),top+Vector2(72,-16-tilt*.52),Color(BRICK,.89),12,true)
        if exam.x==i:_box(p,258,188)


func _hearing() -> void:
    # Each of the four seals disappears separately as its witness is heard.
    var seals := tr("모|두|동|의").split("|")
    for i in 4:
        var column:=Vector2(_origin.x+i*_pitch.x,0)
        var done:bool=exam.marks&(1<<i)!=0
        var reach:=smoothstep(0.,speed*1.8,elapsed) if _progress<exam.stage and (exam.x==i or exam.route==0) else 1.
        var p:=column+Vector2(0,153+(49*reach if done else 0.))
        var who:int=exam.THINGS[i]
        var icon:int=[0,4,14,15][who]
        var clouds:=Rect2(column.x-91,48,182,238)
        var cell:=sky.get_size()
        var src:=Rect2(Vector2(cell.x*i*.25,0),Vector2(cell.x*.25,cell.y))
        draw_texture_rect_region(sky,clouds,src,Color(1,1,1,.34*(1.-reach) if done else .45))
        if done:
            _text(column+Vector2(0,88),exam.OWNERS[who],AQUA,23,true)
            if exam.route==1:_text(column+Vector2(0,118),"빗길 수리" if who in [0,3] else "매연 저감",CREAM,20)
            _art(icon,p,113)
            if icon==0:_hands(p,113,30)
        elif exam.route==0:
            var angle:float=deg_to_rad(exam.SEAMS[i])
            var ray:=Vector2.UP.rotated(-angle)*88.
            draw_dashed_line(p+Vector2.UP*90.,p,Color(CREAM,.76),1.8,5.)
            draw_arc(p,39.,-PI*.5-angle,-PI*.5,22,CREAM,1.8,true)
            draw_line(p-ray,p+ray,Color(GOLD,.20),16,true)
            draw_line(p-ray,p+ray,GOLD,5,true)
            draw_line(p-ray,p+ray,CREAM,2,true)
            if exam.won:_text(column+Vector2(0,269),"%d°"%exam.SEAMS[i],GOLD,25,true)
        else:
            _art(icon,p,124,0.,Color(1,1,1,.55))
            _text(p+Vector2(0,13),seals[i],RED,38,true)
            _text(column+Vector2(0,266),"접점  %d"%exam.CONTACTS[i],CREAM)
        if exam.x==i and not exam.won:_box(column+Vector2(0,168),190,254)
