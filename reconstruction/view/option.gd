@tool
extends Control
const Typeset = preload("res://interface/language/typeset.gd")
@export_range(1,5) var reading_step := 3
signal touched(index:int,side:int)
signal pointed(index:int)
@export_range(38, 62, 1, "suffix:px") var edge_width := 52.0
var active:=false
var sided:=false
var mark:=0
var _slip:Tween


func fill(first:String,second:String,selected:bool,move:bool,number:=0,insignia:=0) -> void:
    var change:=selected!=active
    active=selected
    sided=move
    mark=insignia
    $Brush.visible=active
    if change and active and not Engine.is_editor_hint():
        if _slip:_slip.kill()
        $Brush.self_modulate.a=.53
        $Brush.scale=Vector2(.975,.83)
        $Brush.pivot_offset=size*.5
        _slip=create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
        _slip.tween_property($Brush,"self_modulate:a",1.0,.125)
        _slip.tween_property($Brush,"scale",Vector2.ONE,.135)
    $Pin.text="%02d"%(number+1)
    $Pin.self_modulate=Color(1,1,.97) if active else Color(.96,.93,.81)
    _layout(first,second)
    $Pin.size.y=size.y
    queue_redraw()


func _layout(first:String,second:String) -> void:
    var extra:=reading_step*Typeset.step(self)
    var split:=size.x-97.0
    if second:
        var width:float=$Reading.get_theme_font("font").get_string_size(tr(second),HORIZONTAL_ALIGNMENT_LEFT,-1,23+extra).x
        split=clampf(size.x-maxf(width+52,232.0),size.x*.47,size.x*.78)
    _fit($Subject,first,64,split-63,(23 if second else 22)+extra)
    _fit($Reading,second,split+6,size.x-split-49,23+extra)
    $Reading.add_theme_color_override("font_color",Color("fff1c9") if active else Color("9ddcd9"))


func _fit(label:Label,words:String,x:float,w:float,pt:int) -> void:
    var face:=label.get_theme_font("font")
    while pt>17 and face.get_string_size(tr(words),HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>w-4:
        pt-=1
    label.text=words
    label.add_theme_font_size_override("font_size",pt)
    label.position.x=x
    label.size=Vector2(maxf(1.0,w),size.y)


func _draw() -> void:
    if not active:
        draw_line(Vector2(8,size.y),Vector2(size.x-9,size.y),Color("9ddcdb4c"),1.25,true)
    if mark:
        var c:=Color("f8c869") if mark==1 else Color("8ecfd2")
        var at:=Vector2(size.x-(51 if active and sided else 27),size.y*.51)
        draw_circle(at,12,c,true,-1,true)
        draw_string($Pin.get_theme_font("font"),at+Vector2(-12,6),str(mark),HORIZONTAL_ALIGNMENT_CENTER,24,17,Color("14323c"))
    if active and sided:
        for n in [-1,1]:
            var anchor:=Vector2(16 if n<0 else size.x-26,size.y*.50)
            var bend:=anchor+Vector2(n*8,0)
            draw_polyline(PackedVector2Array([anchor+Vector2(0,-10),bend,anchor+Vector2(0,10)]),Color("ffe5af"),3.0,true)


func _ready() -> void:
    mouse_filter=Control.MOUSE_FILTER_STOP
    var prefs:=get_tree().get_first_node_in_group(&"player_preferences")
    if prefs: prefs.changed.connect(_refit)


func _refit() -> void:
    if visible and $Subject.text:
        _layout($Subject.text,$Reading.text)


func _gui_input(event:InputEvent) -> void:
    if event is InputEventMouseMotion and event.relative.length_squared()>0:
        pointed.emit(get_index())
    if not event is InputEventMouseButton or not event.pressed or event.button_index!=MOUSE_BUTTON_LEFT:
        return
    accept_event()
    if sided:
        if event.position.x < edge_width:
            touched.emit(get_index(),-1)
        elif event.position.x > size.x-edge_width:
            touched.emit(get_index(),1)
        else:
            pointed.emit(get_index())
    elif not event.double_click:
        touched.emit(get_index(),0)
