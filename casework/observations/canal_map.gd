@tool
extends "res://casework/observations/insert.gd"
## The canal in profile, with the same three ledges and two gates as the street.
## All tablet and site controls double as both artwork anchors and hit targets.
const Diagram = preload("res://casework/observations/canal_test.gd")
const Paper = preload("res://casework/observations/sample.gd")
@export var letter: Texture2D
@export var relay: Texture2D
@export var gate: Texture2D
@export var pin: Texture2D
@export var water := Color("327785")
@export var lit := Color("ffd57e")
@export var blue_draft := Color("16354b")
@export_range(.12,.8,.01) var flight := .38
@export var letter_offset := Vector2(-7,-88)
@export_enum("Pixels", "Ink", "Route") var preview := 0:
    set(value):
        preview=value
        if is_node_ready() and Engine.is_editor_hint(): _preview()

var _parcel: Tween
var _at := -2 # -1 beside the first terminal, 5 in the vault
var _position := Vector2.ZERO


func _ready() -> void:
    super()
    if Engine.is_editor_hint() and not study: _preview()


func _preview() -> void:
    var paper:=Paper.new()
    paper.kind="mirror" if preview==2 else "pipe"
    var trial:=Diagram.new(paper)
    if preview==1: trial.move(0,1)
    display(trial,0.0)


func hit(at: Vector2) -> int:
    if study.routing:
        if over($Terminal1,at): return KEY_E
        for i in 2:
            if over(get_node("Choice%d"%i),at) or over(get_node("Terminal%d"%(i+2)),at):
                study.focus=i
                return KEY_F
    else:
        if over($Pixels,at): return KEY_W
        if over($InkLayer,at): return KEY_S
        for i in 5:
            if _site(i).has_point(at) or _tab(i).has_point(at):
                study.focus=i
                return KEY_F
    return KEY_NONE


func _site(i: int) -> Rect2:
    return rect(get_node("Site%d"%i))


func _tab(i: int) -> Rect2:
    var slot:=_site(i)
    return Rect2(slot.get_center().x-23,$Choice0.position.y,46,$Choice0.size.y)


func _foot(which: String) -> Vector2:
    var box:=rect(get_node(which))
    return Vector2(box.get_center().x,box.end.y)


func _refresh() -> void:
    if not study.routing: return
    var next: int=study.rests()
    if next==_at: return
    var goal:=_foot("Terminal1")+Vector2(22,0) if next==-1 else _foot("Vault") if next==5 else Vector2(_site(next).position.x,_foot("Terminal2").y)
    goal+=letter_offset
    if _parcel: _parcel.kill()
    if Engine.is_editor_hint() or _at==-2 or next==-1 or (_prefs and _prefs.values.motion):
        _position=goal
    else:
        _parcel=create_tween()
        _parcel.tween_method(_carry,_position,goal,flight*(1+next*.4))
    _at=next


func _carry(here: Vector2) -> void:
    _position=here
    ink.queue_redraw()


func _picture(texture: Texture2D, at: Vector2, extent: Vector2, tint:=Color.WHITE) -> void:
    if not texture: return
    var ratio:=extent/texture.get_size()
    var span:=texture.get_size()*minf(ratio.x,ratio.y)
    ink.draw_texture_rect(texture,Rect2(at-span*.5,span),false,tint)


func _button(box: Rect2, label: String, focused: bool) -> void:
    ink.draw_rect(box,lit if focused else black)
    ink.draw_rect(box,brass if focused else Color(blue,.55),false,1.8,true)
    caption(label,box.get_center(),box.size.x-10,23,black if focused else cream)


func _bank(node: String, right: bool=false) -> void:
    var pos:=_foot(node)
    ink.draw_rect(Rect2(pos.x-20,pos.y,39,268-pos.y+8),Color(cream,.13))
    ink.draw_line(pos-Vector2(20,0),pos+Vector2(20,0),cream,3,true)
    _picture(relay,pos-Vector2(0,22),Vector2(40,43))
    if right: caption("보관소",pos+Vector2(-5,29),70,18,cream)
    else: caption(node.right(1),pos+Vector2(0,25),31,21,cream)


func _place(i: int) -> void:
    var site:=_site(i)
    var mid:=site.get_center()
    var pixel: bool=study.layer(i)==0
    if i in [2,4]:
        var foot:=Vector2(mid.x,_foot("Terminal2").y)
        ink.draw_line(foot-Vector2(31,0),foot+Vector2(31,0),brass,3,true)
        _picture(gate,foot-Vector2(0,36),Vector2(site.size.x,78),Color.WHITE if pixel else Color(cream,.35))
        if pixel:
            ink.draw_line(foot-Vector2(18,34),foot+Vector2(18,-34),lit,6,true)
            bolt(foot-Vector2(0,34),5)
        else:
            ink.draw_dashed_line(foot-Vector2(0,70),foot-Vector2(0,8),Color(blue,.5),2,6,true,true)
    else:
        var edge:=Vector2(site.position.x,mid.y)
        if pixel:
            var tiles:=maxi(1,roundi(site.size.x/12.0))
            var wide:=site.size.x/tiles
            for j in tiles:
                var part:=edge+Vector2(wide*j,0)
                ink.draw_rect(Rect2(part,Vector2(wide-1,12)),brass)
                ink.draw_rect(Rect2(part+Vector2(0,9),Vector2(wide-1,3)),Color(red,.53))
        else:
            ink.draw_dashed_line(edge,edge+Vector2(site.size.x,0),Color(blue,.48),2,5,true,true)
    if study.routing: return
    var tab:=_tab(i)
    var spot:=tab.get_center()
    var picked: bool=study.marked(i)
    var held: bool=study.focus==i
    var tint: Color=brass if held else blue if picked else Color(cream,.45)
    var lift:=mid+Vector2(0,15)
    ink.draw_dashed_line(lift,Vector2(spot.x,tab.position.y-3),tint,1.5,4,true,true)
    if held: focus_box(site.grow(-2.5),tint,2)
    # Pin sockets are not lettered. A, D and E already have key bindings.
    ink.draw_circle(spot,22,lit if held else black,true,-1,true)
    ink.draw_arc(spot,21,0,TAU,40,brass if held else tint,2,true)
    if picked:
        _picture(pin,spot-Vector2(0,4+impulse*5 if held else 4),Vector2(31,38))
        ink.draw_line(spot+Vector2(-10,13),spot+Vector2(10,13),red if held else blue,3,true)
    else:
        ink.draw_circle(spot,6,black if held else Color(blue,.5),false,2,true)


func _paint() -> void:
    ink.draw_rect(Rect2(Vector2(7,6),size-Vector2(14,12)),blue_draft)
    for i in 23:
        var x:=18.0+25*i
        ink.draw_line(Vector2(x,10),Vector2(x,377),Color(blue,.085))
    for i in 15:
        var y:=16.0+25*i
        ink.draw_line(Vector2(10,y),Vector2(size.x-10,y),Color(blue,.085))
    ink.draw_rect(Rect2(14,249,size.x-28,31),Color(water,.5))
    for i in 23:
        var rim:=Vector2(17+i*24,251)
        ink.draw_arc(rim,12,0,PI,8,Color(blue,.45),1.5,true)
    for i in 4: _bank("Terminal%d"%(i+1))
    _bank("Vault",true)
    for i in 5: _place(i)
    if study.routing:
        caption("단말기",Vector2(295,36),240,25,cream,note)
        for i in 2:
            var box:=rect(get_node("Choice%d"%i))
            var pole:=_foot("Terminal%d"%(i+2))
            var selected: bool=study.focus==i
            ink.draw_line(pole+Vector2(0,41),Vector2(box.get_center().x,box.position.y),brass if selected else Color(blue,.5),2,true)
            var layer:=tr("도트",&"dial") if not study.parts[i] else tr("선화",&"dial")
            _button(box,str(i+2)+"   "+layer,selected)
        var tint:=blue if _at==5 else lit
        var point:=_position
        if _parcel and _parcel.is_running(): point.y-=absf(sin(clampf(_parcel.get_total_elapsed_time()/flight,0,3)*PI))*13
        glow(point,44,tint)
        _picture(letter,point,Vector2(55,45))
        if _at in [2,3]:
            var at:=Vector2(_site(_at).position.x,_foot("Terminal2").y-21)
            ink.draw_circle(at,11,red,true,-1,true)
            ink.draw_line(at-Vector2(7,0),at+Vector2(7,0),cream,3,true)
    else:
        _button(rect($Pixels),"도트",study.parts[0]==0)
        _button(rect($InkLayer),"선화",study.parts[0]==1)
