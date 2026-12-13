extends Node2D
## 황동 조리개와 먹선은 조사 지점을 따라간다. 각 Pins의 위치와 크기는 컷별로 다르다.
const Model = preload("res://city/story/negative/exposure.gd")
const INK := Color("102330")
const TEA := Color("ffda86")
const MINT := Color("92fff2")
const PAPER := Color("fff6d4")
@export_range(15,80) var radius := 33
@export_range(.08,1.2,.01) var glide := .27
@export_range(8,50) var notch := 18
var _data: RefCounted
var _p := Vector2.ZERO
var _clock := .0
var _reach := .0
var _swing := .0
var _tween: Tween
var _fresh := true
@onready var plate := get_parent()


func observe(data: RefCounted, effect: bool) -> void:
    _data = data
    if _tween:
        _tween.kill()
    var p:Vector2 = plate.at(data.point)
    var angle:float = data.angle
    if _fresh:
        _p = p
        _swing = angle
        _fresh = false
    _tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    _tween.tween_property(self, "_p", p, glide)
    _tween.tween_property(self, "_swing", angle, glide)
    _tween.tween_property(self, "_reach", data.time/2.0, glide*1.55)
    if effect:
        _clock = .0
    queue_redraw()


func _process(delta: float) -> void:
    if plate.holding: return
    _clock += delta
    if _data:
        queue_redraw()


func _ring(p: Vector2, r: float, c: Color, w: float, a := .0, b := TAU) -> void:
    draw_arc(p,r,a,b,56,c,w,true)


func _disc(p: Vector2, selected: bool, ready: bool, last: bool) -> void:
    var light := MINT if ready else TEA
    if last:
        light = PAPER
    var r := 11.0 if selected else 7.0
    draw_circle(p,r+4,INK,true,-1.0,true)
    draw_circle(p,r+1.0,light,true,-1.0,true)
    draw_circle(p,r-1.4,INK,true,-1.0,true)
    draw_circle(p,r*.41,light,true,-1.0,true)
    if ready and not selected:
        _ring(p,r+6,Color(MINT,.8),1.4)


func _thread() -> void:
    for j in 2:
        var t := clampf(_reach*2-j,.0,1.0)
        if t < .01:
            continue
        var a:Vector2 = plate.at(j)
        var b:Vector2 = plate.at(j+1)
        var c := TEA if j == 0 else MINT
        var last := a
        for i in 33:
            var v := i/32.0*t
            var now := a.lerp(b,v) - Vector2(0,sin(v*PI)*(47+j*39))
            if j == 0 or i%2 == 0:
                draw_line(last,now,INK,4.4,true)
                draw_line(last,now,c,1.85,true)
            last = now
    if _data.pinned and not _data.found:
        var pin:Vector2 = plate.at(1)
        for sign_y in [-1,1]:
            var a := pin + Vector2(0,sign_y*39)
            var b := pin + Vector2(0,sign_y*52)
            draw_line(a,b,INK,6.,true)
            draw_line(a,b,TEA,3.,true)
            draw_line(b-Vector2(8,0),b+Vector2(8,0),TEA,2.,true)
    if _data.side == 1 and _data.isolated >= 0:
        var at:Vector2 = plate.at(_data.isolated)
        for j in 3:
            var d := fmod(_clock*.85+.333*j,1.)
            var fade := sin(d*PI)*.8
            if _data.isolated == 1:
                continue
            _ring(at,radius+6+d*37,Color(TEA if _data.isolated==0 else MINT,fade),1.7,-2.3,-.85)


func _diamond(p: Vector2, size: float, clipped: bool, col: Color, open: bool) -> void:
    var pts := PackedVector2Array()
    if clipped:
        pts.append(p+Vector2(-.43,-.57)*size)
        pts.append(p+Vector2(.43,-.57)*size)
    else:
        pts.append(p+Vector2.UP*size)
    for v in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
        pts.append(p+v*size)
    pts.append(pts[0])
    if not open:
        draw_colored_polygon(pts,Color(INK,col.a))
    draw_polyline(pts,Color(INK,col.a),6,true)
    draw_polyline(pts,col,2.8,true)


func _holes() -> void:
    var letter:Vector2 = plate.get_node("Letter").position
    var strap:Vector2 = plate.get_node("Strap").position
    var active:bool = _data.side == 1 or _data.aimed
    var col := MINT if active and absf(_swing) < .07 else TEA
    var fade := smoothstep(.81,.98,float(plate.film.material.get_shader_parameter("screen")))
    if fade < .12:
        return
    for i in 2:
        var dx := Vector2((float(i)-.5)*63.,0.)
        _diamond(letter+dx,notch,bool(i),Color(col,fade),false)
        _diamond(strap+dx,notch,bool(i),Color(PAPER,fade),false)
        if not active:
            continue
        var turn := _swing*0.18
        var lifted := letter+Vector2(_swing*10,_swing*19)+dx.rotated(turn)
        if _data.has_aid(Model.Aid.THREAD):
            draw_dashed_line(strap+dx,lifted,Color(INK,.88),3.7,8.0)
            draw_dashed_line(strap+dx,lifted,Color(MINT,.91),1.8,8.0)
            if absf(_swing)>.07:
                draw_line(lifted,letter+dx,INK,5.,true)
                draw_line(lifted,letter+dx,TEA,2.,true)
        _diamond(lifted,notch,bool(i),MINT,true)
    if active and absf(_swing) < .07:
        _ring(letter,70+sin(_clock*2.)*3.,Color(MINT,.76),2.2)


func _draw() -> void:
    if not _data or _data.sheet>=Model.COUNT:
        return
    if _data.sheet == 0:
        _thread()
    if _data.sheet == 1:
        _holes()
    for i in _data.last()+1:
        var pos:Vector2 = plate.at(i)
        _disc(pos,i==_data.point,_data.witnessed(i),_data.found)
    var r := radius + 2.0*sin(_clock*2.75)
    var spin := .36*sin(_clock*1.21)
    var lit := MINT if _data.witnessed(_data.point) else TEA
    if _data.found:
        lit = PAPER
    _ring(_p,r-3.,Color(INK,.8),2)
    for i in 4:
        var a := spin+i*PI/2.0
        _ring(_p,r,INK,6.2,a-.51,a+.51)
        _ring(_p,r,lit,2.7,a-.50,a+.50)
        var tip := Vector2.from_angle(a)
        draw_line(_p+tip*(r-6),_p+tip*(r+6),INK,5,true)
        draw_line(_p+tip*(r-6),_p+tip*(r+6),lit,2.4,true)
