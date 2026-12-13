extends Node2D
## 방마다 한 번의 연속 재연. 좌표는 Route/Point와 손잡이 노드, 바닥과 배경은 방 씬에서 조정한다.
const BRASS:=Color("ffdf85")
const LIME:=Color("b3fff1")
const NIGHT:=Color("194657")
const SIGNAL:=Color("ec7554")
const SHADOWS:=[preload("res://art/city/person1.tres"),preload("res://art/city/person5.tres")]
const BELT:=preload("res://art/slices/strap.tres")
const PARCEL:=preload("res://art/slices/letter.tres")
const CLIPS:=[
    preload("res://art/slices/plate.tres"),preload("res://art/city/watch.tres"),
    preload("res://art/city/mould.tres"),preload("res://art/city/flowers.tres")]
const LETTERS:=[
    preload("res://art/city/watch.tres"),preload("res://art/city/paper.tres"),
    preload("res://art/city/diary.tres"),preload("res://art/inquiry/bundle.tres")]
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
@onready var room=get_parent()
@onready var y:float=room.get_node("Start").position.y


func punch(at:Vector2) -> void:
    remaining=lingering
    point=at


func refresh(target:Node2D,current:int,past:int,hero:Node2D,delta:float) -> void:
    aim=target.global_position
    t+=delta
    x=hero.position.x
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


func _draw() -> void:
    if not visible:return
    if in_trial:
        match room.episode:
            0: _junction()
            1: _basin()
            2: _glass()
            3,8: _photos()
            4,5: _type()
            6: _footsteps()
            7: _threshold()
    if aim!=Vector2.ZERO:
        var intensity:=.5+.5*cos(t*4.0)
        var glow:=Color(BRASS,trace_opacity*(.66+intensity*.34))
        if not reached:
            var bob:=aim+Vector2(0,-302+sin(t*3.0)*5.0)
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
    for i in range(1,3):
        var pit:=_at(i)
        for j in range(-2,3):
            _line(pit+Vector2(12*j,-6),pit+Vector2(12*j+14,21),BRASS if step>i else Color("dbe2ec"),4)
        if i<step:
            for j in range(3):
                _oval(pit,61+j*21+5*sin(t*6-j),.35,Color(LIME,.64-j*.13),5)
    if step>=3:
        for i in 7:
            var center:=_at(2)+Vector2(72+38*i,1)
            _line(center+Vector2(-9,-7),center+Vector2(6,0),BRASS,3)


func _basin() -> void:
    if step<1:return
    var start:=_at(1)
    for i in 2:
        var at:=start+Vector2(227*i,0)
        _oval(at,91-i*47,.31+float(i)*.23,Color("302119"),15)
        _oval(at,89-i*47,.31+float(i)*.23,LIME,5)
        for j in 6:
            var value:=fmod(t*.42+j*.179,1.0)
            var pos:=at+Vector2(48*sin(j*13.0+t),-141*value)
            draw_circle(pos,7+7*value,Color(LIME,.45*(1-value)),false,2.0,true)


func _glass() -> void:
    if step<1:return
    var center:=_at(1)+Vector2(0,-122)
    for i in [-1,1]:
        var pos:=center+Vector2(i*(138+59*sin(t*.81)),0)
        var c:=Color(LIME,.91) if i==1 else Color(BRASS,.91)
        _oval(pos+Vector2(0,116),58,.22,c,7.0)
        var silhouette:Texture2D=SHADOWS[int(i==1)]
        draw_set_transform(pos+Vector2(0,16),0,Vector2(i,1))
        _prop(silhouette,Vector2.ZERO,116,Color("11263bf2"))
        draw_set_transform(Vector2.ZERO,0)
        if step<3:
            _prop(silhouette,center+Vector2(-i*47,16),116,Color("85afc884"))


func _photos() -> void:
    var sky:bool=room.episode==8
    var start:int=1 if sky else 0
    for i in 4:
        var at:=_at(i+start)+Vector2(0,-378)
        var open:=step>i+start
        var offset:=maxf(0.0,1.0-trail*room.stages.get_child_count()+i+start)
        var rise:=minf(1.0,offset)
        if i<3:
            _line(at,Vector2(_at(i+start+1).x,at.y),Color("f3cb89"),2)
        draw_rect(Rect2(at.x-106,at.y-75,212,150),Color("142936e8"))
        draw_rect(Rect2(at.x-105,at.y-74,210,148),BRASS,false,2.5,true)
        if open:_prop(LETTERS[i] if sky else CLIPS[i],at,64)
        if rise>0:
            for j in 10:
                draw_rect(Rect2(at.x-99+j*20,at.y-68,20,136*rise),Color("315979") if j%2 else Color("416b86"))
        if not sky and open:
            _line(at+Vector2(0,-57),at+Vector2(0,57),LIME,2)
            _line(at+Vector2(-93,29),at+Vector2(93,29),LIME,2)
            _oval(at+Vector2(0,29),10,1.0,BRASS)


func _type() -> void:
    var a:=_at(0)+Vector2(0,-303)
    var b:=_at(1)+Vector2(0,-303)
    var duct:bool=room.episode==4
    for h in [0,16]:_line(a+Vector2(0,h),b+Vector2(0,h),BRASS if duct or not step else NIGHT,6)
    if duct and step:
        var station:=a.lerp(b,minf(1.0,trail*2))
        _prop(PARCEL,station,51)
        for i in range(3):draw_rect(Rect2(b.x+i*47-68,b.y+67,42,39),Color("b54c3ce5"))
    if not duct and step:
        _line(a,a+Vector2(53,101),SIGNAL,5)
        for j in range(1,3):
            _oval(b+Vector2(-77+j*61,70),26,.86,BRASS,4)
        if step>=2:_prop(LETTERS[1],b+Vector2(0,130+sin(t*2)*7),62)


func _footsteps() -> void:
    for i in 10:
        var at:=_at(0).lerp(_at(2),i*.1)+Vector2(0,(i%2)*18-6)
        var heavy:=i>=5
        _oval(at,33 if heavy else 21,.3,Color("472f27dc"),9)
        if step>0:
            var age:=fmod(t*1.7+i*.56,1.0)
            _oval(at,28+35*age,.4,Color(LIME,1-age),4.5)
    if step>1:_prop(BELT,_at(2)+Vector2(0,-45),88)


func _threshold() -> void:
    if not step:return
    var pos:=_at(2)
    _line(pos-Vector2(135,0),pos+Vector2(135,0),BRASS,3.5)
    if step>2:
        var claw:=_at(3)+Vector2(0,-151)
        for i in 3:
            var offset:=Vector2(11*i,-13*int(i==1))
            _line(claw+offset,claw+offset+Vector2(-12,33),LIME,3)
