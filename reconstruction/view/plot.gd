@tool
extends Control
const Typeset := preload("res://interface/language/typeset.gd")
## 에디터에 놓인 한 장의 청사진. 아래 측정 자와 설명은 확대해도 같은 지면에 남는다.
const Writing=preload("res://interface/press/body.tres")
const Note=preload("res://interface/press/tag.tres")
const Serif=preload("res://interface/press/title.tres")
const Signals=preload("res://reconstruction/view/signals.gd")
const Machines=preload("res://reconstruction/view/machines.gd")
const Objects=preload("res://reconstruction/view/objects.gd")
const PAPER:=Color("fff0cf")
const WATER:=Color("85ded9")
const GOLD:=Color("ffda82")
const CORAL:=Color("ffab89")
const STEEL:=Color("bad4cf")
const DARK:=Color("0d2b36")
const STEAM:=Color("8fc7c765")
const WHITE:=Color("fffbed")
const TINT:=[GOLD,WATER,CORAL,Color("dabfff")]
@export_range(15,60) var refresh:=30
@export_range(110,122) var proof_cell_width:=121
@export_range(94,130) var wire_label_width:=100
@export_range(130,205) var correction_margin:=162
var cursor:=0
var data:={}
var t:=0.0
var hit:=2.0
var _left:=0.0
@export_range(0,3) var print_step:=2
var print_gain:=0


func _ready() -> void:
    var prefs:=get_tree().get_first_node_in_group(&"player_preferences")
    if prefs:
        prefs.changed.connect(_refit)
        _refit()


func _refit() -> void:
    print_gain=Typeset.step(self)*print_step
    queue_redraw()


func set_state(chart:Dictionary,row:=0,strike:=false) -> void:
    data=chart
    cursor=row
    if strike:
        hit=0.0
    queue_redraw()


func _process(delta:float) -> void:
    if data.is_empty() or data.kind=="correction" or not is_visible_in_tree():
        return
    t+=delta
    hit+=delta
    _left-=delta
    if _left<=0:
        _left=1.0/refresh
        queue_redraw()


func line(a:Vector2,b:Vector2,c:=STEEL,width:=2.0) -> void:
    draw_line(a,b,c,width,true)


func box(x:float,y:float,w:float,h:float,c:Color,weight:=-1.0) -> void:
    draw_rect(Rect2(x,y,w,h),c,weight<0,weight,true)


func _notification(what: int) -> void:
    if what == NOTIFICATION_TRANSLATION_CHANGED:
        queue_redraw()


func word(x:float,y:float,w:float,txt:String,c:=PAPER,pt:=22,font:Font=Writing,align:=HORIZONTAL_ALIGNMENT_CENTER) -> void:
    txt = tr(txt, &"dial")
    pt = Typeset.point_size(font,txt,w,pt+print_gain)
    draw_string(font,Vector2(x,y+font.get_ascent(pt)-font.get_height(pt)*0.5),txt,align,w,pt,c)


func peg(at:Vector2,color:=GOLD,r:=6.0,active:=true) -> void:
    draw_circle(at,r+2.5,DARK,true,-1,true)
    draw_circle(at,r,color,active,-1.0 if active else 1.7,true)
    if active:
        draw_circle(at-Vector2(r*.26,r*.34),r*.34,WHITE,true,-1,true)


func shine(at:Vector2,color:=GOLD,r:=12.0) -> void:
    var q:=.5+.5*sin(t*3.5)
    draw_circle(at,r*(1.2+.6*q),Color(color,.08+.10*q),true,-1,true)
    draw_arc(at,r,0,TAU,40,Color(color,.64+.3*q),1.7,true)


func link(a:Vector2,b:Vector2,color:=GOLD,width:=2.4) -> void:
    line(a,b,color,width)
    var s:=(a-b).normalized()*10
    for k in [-.63,.63]:
        line(b,b+s.rotated(k),color,width)


func picture(tex:Texture2D,at:Vector2,r:float,tint:=Color.WHITE) -> void:
    var ratio:=tex.get_size()
    var dim:=ratio*2.0*r/maxf(ratio.x,ratio.y)
    draw_texture_rect(tex,Rect2(at-.5*dim,dim),false,tint)


func ring(at:Vector2,r:float,c:=GOLD,n:=36) -> void:
    draw_arc(at,r,0,TAU,80,c,1.6,true)
    draw_arc(at,r+6,0,TAU,80,Color(c,.38),1.5,true)
    for k in n:
        var ray:=Vector2.UP.rotated(k*TAU/n)
        line(at+ray*(r-3),at+ray*(r-(12 if k%3==0 else 7)),c,1.6)


func _draw() -> void:
    if data.is_empty(): return
    draw_set_transform(Vector2.ZERO,0,size/Vector2(820,250))
    for x in 33:
        box(10+x*25,2,1,197,Color(STEEL,.05 if x%4 else .1))
    for y in 9:
        box(8,y*25,804,1,Color(STEEL,.05 if y%4 else .1))
    match data.kind:
        "wave","strips","graph","ruler","voice","correction","foot","blink","soil","wavefront":
            Signals.render(self,data)
        "rail","water","layers","seam","glass","rings","punch","wire","impact":
            Machines.render(self,data)
        _:
            Objects.render(self,data)
    if data.kind!="correction":
        word(3,226,814,data.footer,STEEL,22)
