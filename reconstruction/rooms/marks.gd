extends Node2D
## 방마다 한 번의 연속 재연. 좌표는 Route/Point와 손잡이 노드, 바닥과 배경은 방 씬에서 조정한다.
const BRASS:=Color("ffdf85")
const LIME:=Color("b3fff1")
const NIGHT:=Color("194657")
const SIGNAL:=Color("ec7554")
const CHAIR:=preload("res://art/inquiry/seat.tres")
const GLOVE:=preload("res://art/inquiry/margins/glove.tres")
@export var intent:String
@export_range(0,1) var trace_opacity:=.85
@export_range(20,200) var grip_distance:=113.0
@export_range(60,220) var ring_width:=95.0
@export_range(0,5) var lingering:=.84
var aim:=Vector2.ZERO
var t:=0.0
var x:=0.0
var step:=0
var in_trial:=false
var remaining:=0.0
var point:=Vector2.ZERO
var reached:=false
var trail:=0.0
var _cool:=0.0
var _wake:=0.0
var hovered:=false
@onready var room=get_parent()
@onready var y:float=room.get_node("Start").position.y


func _ready() -> void:
    texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func punch(at:Vector2) -> void:
    remaining=lingering
    point=at


func refresh(target:Node2D,current:int,past:int,hero:Node2D,delta:float) -> void:
    aim=target.global_position
    t+=delta
    x=hero.position.x
    if room.episode==6:
        _wake=0.0 if past!=step and past in [1,2] else _wake+delta
    step=past
    reached=absf(x-aim.x)<room.reach
    in_trial=current==2
    remaining=maxf(0.0,remaining-delta)
    trail=move_toward(trail,float(step)/room.stages.get_child_count(),delta*.84)
    if room.episode==0 and in_trial and step>0:
        var cart=room.stages.get_child(0).get_node("Mover")
        var a:float=room.stages.get_child(0).position.x
        var limit:float=room.stages.get_child(-1).position.x+grip_distance
        var floor_x:float=room.stages.get_child(mini(2,step-1)).position.x
        var dest:=clampf(x+grip_distance,maxf(a,floor_x),limit)
        var prev:float=cart.position.x
        cart.position.x=move_toward(cart.position.x,dest-a,delta*760)
        if absf(cart.position.x-prev)>1.0 and not cart.playing:cart.wind()
    _cool-=delta
    if _cool<=0:
        _cool=.028
        queue_redraw()


func _at(i:int) -> Vector2:
    return room.stages.get_child(i).position


func _line(a:Vector2,b:Vector2,c:Color,line_width:=3.0) -> void:
    draw_line(a,b,Color(NIGHT,.54),line_width+3.0,true)
    draw_line(a,b,c,line_width,true)


func _oval(at:Vector2,r:float,height:float,clr:Color,weight:=2.3) -> void:
    draw_set_transform(at,0,Vector2(1,height))
    draw_arc(Vector2.ZERO,r,0,TAU,64,clr,weight,true)
    draw_set_transform(Vector2.ZERO,0)


func _prop(tex:Texture2D,pos:Vector2,r:float,tint:=Color.WHITE) -> void:
    var dim:=tex.get_size()
    dim*=r*2/maxf(dim.x,dim.y)
    draw_texture_rect(tex,Rect2(pos-dim*.5,dim),false,tint)


func marker_center() -> Vector2:
    var height:float=-625.0 if in_trial and room.feed and step==1 else -302.0
    return aim+Vector2(0,height+sin(t*3.0)*5.0)


func _draw() -> void:
    if not visible:return
    if in_trial:
        match room.episode:
            0: _junction()
            1: _basin()
            2: _glass()
            3,8: _photos()
            6: _footsteps()
            7: _threshold()
    if aim!=Vector2.ZERO:
        var intensity:=.5+.5*cos(t*4.0)
        var glow:=LIME if hovered else Color(BRASS,trace_opacity*(.66+intensity*.34))
        if not reached:
            var bob:=marker_center()
            draw_circle(bob,21,Color(NIGHT,.82),true,-1,true)
            draw_arc(bob,20,0,TAU,32,glow,2.5,true)
            draw_line(bob+Vector2(-9,-3),bob+Vector2(0,7),glow,3.5,true)
            draw_line(bob+Vector2(9,-3),bob+Vector2(0,7),glow,3.5,true)
        _oval(aim,ring_width+5*intensity,.20,Color(NIGHT,.7),16)
        _oval(aim,ring_width+5*intensity,.20,glow,7.0)
    if remaining>0:
        var f:=remaining/lingering
        _oval(point,44+(1-f)*136,.32,Color(LIME,f),9)
        for i in 13:
            var dir:=Vector2.UP.rotated(i*.42-2.52)
            var end:=point+Vector2(0,-62)+dir*(1-f)*181
            draw_line(end,end+dir*(6+9*f),Color(BRASS,f),3,true)


func _junction() -> void:
    var end:float=room.station.get_child(2).position.x
    for n in [0,14]:
        _line(_at(0)+Vector2(-122,n),Vector2(end,y+n),Color("e8b976"),2)
    var cart:Node2D=room.stages.get_child(0).get_node("Mover")
    var rim:=cart.global_position+Vector2(-64,-10)
    for i in range(1,3):
        var pit:=_at(i)
        for j in range(-2,3):
            _line(pit+Vector2(12*j,-6),pit+Vector2(12*j+14,21),BRASS if step>i else Color("dbe2ec"),4)
        if i<step:
            var fade:=1.0-clampf(absf(rim.x-pit.x)/242.0,0,1)
            for j in range(3):
                _oval(pit,61+j*21+5*sin(t*6-j),.35,Color(LIME,(.64-j*.13)*fade),5)
            if fade>0.05 and cart.playing:
                for j in 9:
                    var age:=fmod(t*1.7+j*.119,1.0)
                    var src:=rim-Vector2((1.0+j%3)*27*age,(17.0+44*sin(j*1.7))*sin(age*PI))
                    draw_line(src,src+Vector2(3+age*10,-5+age*10),Color(BRASS,fade*(1-age)),2.6,true)
    if step>=3:
        for i in 7:
            var center:=_at(2)+Vector2(72+38*i,1)
            _line(center+Vector2(-9,-7),center+Vector2(6,0),BRASS,3)


func _basin() -> void:
    if step<1:return
    var start:=_at(1)
    var active:=1.0-clampf(absf(x-start.x-114)/535.0,0,1)
    for i in 2:
        var at:=start+Vector2(227*i,0)
        var w:=91.0-i*47
        var h:=.31+float(i)*.23
        draw_set_transform(at,0,Vector2(1,h))
        draw_circle(Vector2.ZERO,w,Color("552e1bc1" if i==0 else "1e242ce3"),true,-1,true)
        draw_set_transform(Vector2.ZERO,0)
        _oval(at,w,h,Color("382019"),15)
        _oval(at,w-1,h,Color("f1bc76"),4)
        var phase:=fposmod(t-i*.27,2.4)
        for j in 2:
            var pulse:=phase-j*.45
            if pulse<0 or pulse>1.31:continue
            var progress:=pulse/1.31
            _oval(at,w+progress*68.0,h*.8,Color(LIME,active*(1.0-progress)),4.5)
        for j in 7:
            var value:=fmod(t*.42+j*.179,1.0)
            var pos:=at+Vector2(37*sin(j*13.0+t),-117*value)
            draw_circle(pos,5+7*value,Color(LIME,.59*(1-value)),false,2.0,true)
        var spot:=at+Vector2(w*0.28,-5)
        for side in [-1,1]:
            var tooth:=spot+Vector2(side*w*.48,-4)
            _line(tooth,tooth+Vector2(8,20),Color("d08e52"),4)
        for j in 14:
            var fleck:=at+Vector2(.76*w*cos(j*1.6),15*sin(j*4.3))
            var glint:=maxf(.0,cos(t*3+j*.33))
            draw_line(fleck,fleck+Vector2(3.8,-1.4),Color(BRASS,.44+.56*glint*active),2.7,true)


func _glass() -> void:
    if step<1:return
    var center:=_at(1)
    var angle:=clampf((x-center.x)/415.0,-1.0,1.0)
    for i:int in [-1,1]:
        var source:=_at(0 if i<0 else 2)+Vector2(0,-145)
        var at:=center+Vector2(i*(141.0+35.0*angle),-13)
        var ray:=Color(LIME,.6) if i==1 else Color(BRASS,.6)
        var tip:=center+Vector2(-i*84+angle*56,-252)
        draw_colored_polygon(PackedVector2Array([source,tip+Vector2(-17,-62),tip+Vector2(26,104)]),Color(ray,.19))
        draw_line(source,tip,Color(ray,.5),2,true)
        var shadow:=at+Vector2(-i*34*angle,-37)
        draw_set_transform(shadow,i*.085,Vector2(i,.42))
        _prop(CHAIR,Vector2.ZERO,99,Color("12233772"))
        draw_set_transform(at-Vector2(0,80),0,Vector2(-i,1))
        _prop(CHAIR,Vector2.ZERO,94,Color("fff3dfda"))
        draw_set_transform(Vector2.ZERO,0)
        _oval(at+Vector2(0,5),56,.22,ray,4)
        if step<3:
            var reflected:=center+Vector2(i*(49+117*angle),-93)
            _prop(CHAIR,reflected,88,Color("83e5ef52"))
        # The actual hand trails depart together. The mirror light responds to the viewpoint.
        var phase:=fmod(t*.45,1.)
        var start:=at-Vector2(i*6,180)
        var target:=start+Vector2(i*143,-57 if i>0 else 45)
        var drift:=.5-.5*cos(phase*TAU)
        var hand:=start.lerp(target,drift)-Vector2(0,sin(drift*PI)*43)
        var previous:=start
        for n in range(1,13):
            var u:=drift*n/12.
            var edge:=start.lerp(target,u)-Vector2(0,sin(u*PI)*43)
            draw_line(previous,edge,Color(ray,u*.87),2.4,true)
            previous=edge
        _oval(hand,41,1.,Color(ray,.47),2.3)
        draw_set_transform(hand,i*0.26,Vector2(i,1))
        _prop(GLOVE,Vector2.ZERO,36,Color("9ebfd9b0"))
        draw_set_transform(Vector2.ZERO,0)
        draw_circle(hand,4,Color(ray,.85),true,-1,true)


func _photos() -> void:
    for i in room.projectors.size():
        var frame:Node2D=room.projectors[i]
        if not frame.visible:continue
        var mount:=to_local(frame.global_position)
        if room.awning and room.awning.position_on_rail<0.43:continue
        if i>0:
            var prev:Node2D=room.projectors[i-1]
            var other:=to_local(prev.global_position)
            var l:=other+Vector2(117,28)
            var r:=mount-Vector2(117,-28)
            _line(l,r,BRASS if frame.lifted else Color("996846"),3)
            if frame.lifted and prev.lifted:
                var source:=l.lerp(r,fmod(t*.61,1.))
                draw_circle(source,3.8,Color("fff7c9"),true,-1,true)


func _footsteps() -> void:
    var prints:Node2D=room.get_node("Tracks")
    for i in prints.get_child_count():
        var print_at:Sprite2D=prints.get_child(i)
        var at:=print_at.position
        var heavy:bool=print_at.texture==prints.get_child(-1).texture
        if step<1:continue
        var distance:=absf(at.x-x)
        var water:=clampf(1.0-distance/475.0,0,1)
        if water<=0:continue
        # The boot splashes first. The shoe hits one tick later.
        var delay:=.36 if heavy else 0.0
        var phase:=fposmod(_wake-delay-absi(i-5 if not heavy else i-6)*.16,2.24)
        if phase<1.28:
            var wave:=phase/1.28
            var ring:=Color(LIME,(1.0-wave)*water*.86)
            _oval(at,29+77*wave,.31,ring,4)
            if wave>.16:_oval(at,16+68*wave,.29,Color(ring,ring.a*.62),2.5)
            if phase<.54:
                for j in 6:
                    var u:=phase/.54
                    var start:=at+Vector2(12*j-32,0)
                    var d:=(-1 if j%2 else 1)*(24+j*9)
                    var height:float=(62.0 if heavy else 36.0)*(.6+.41*sin(j*4.2))
                    var pos:=start+Vector2(d*u,-4*height*u*(1.0-u))
                    draw_circle(pos,(1.0-u)*3.6,ring,true,-1,true)
        if i<4:
            for j in 6:
                var p:=at+Vector2(42+j*5,7.0*cos(j*1.6))
                draw_circle(p,2.7-float(j)*.24,Color("54301ffc"),true,-1,true)
    if step>1:
        var end:=_at(2)+Vector2(-62,-24)
        for i in 8:
            var a:=end+Vector2(61,13+1.6*i)
            var b:=a+Vector2(29+5*i,5*sin(i*3.8+t)+i)
            _line(a,b,Color("ffce86"),1.3)


func _threshold() -> void:
    if not step:return
    var pos:=_at(2)
    for i in 14:
        var p:=pos+Vector2(-608+95*i,-3.0+31.0*sin(i*7.6))
        var age:=fmod(t*1.23+i*.268,1.0)
        _oval(p,7+38*age,.22,Color("c3eaff",.61*(1.0-age)),3)
    if step<3:
        var beam:=Color(BRASS,.82+.12*sin(t*3.))
        _line(pos-Vector2(132,0),pos+Vector2(132,0),beam,2.5)
        for side in [-1,1]:
            var offset:=pos+Vector2(132*side,0)
            draw_circle(offset,5.0,beam,true,-1,true)
    else:
        var echo:=room.get_node("Reflections")
        if echo.trailing>0.0:
            var claw:Vector2=echo.get_node("Shade").global_position
            for i in 3:
                var offset:=Vector2(i*5-5,3*int(i!=1))
                var strength:float=echo.get_node("Shade").modulate.a
                var toe:=claw+offset
                draw_line(toe,toe+Vector2(-3.0,11.0),Color("ffecab",strength),1.7,true)
