extends Node2D
## 가는 눈금과 파형을 실제로 듣는 소리에 맞춘다.
const Log = preload("res://reconstruction/log.gd")
const INK := Color("583c29")
const TONE := Color("137774")
const RED := Color("b43425")
@export var length := 236.0
var _reading: RefCounted
var _second := .0


func read(value: RefCounted) -> void:
    _reading=value
    _second=.0
    set_process(value.sense()==Log.SOUND and not value.found)
    queue_redraw()


func _process(delta:float) -> void:
    _second+=delta
    queue_redraw()
    if _second>1.45:set_process(false)


func _track_sample(which: int, at_y: float, scale_y: float, previous: bool) -> void:
    if which<0:
        draw_dashed_line(Vector2(0,at_y),Vector2(length,at_y),INK,1.5,6)
        return
    var peaks:Array = [[.04,.24,.44,.64,.84],[.0],[.24,.32,.52]][which]
    for i in 89:
        var t:=i/88.
        var a:=.0
        for hit in peaks:
            a+=exp(-absf(t-hit)*42.)
        var h:=1.0+scale_y*a*(.8+.2*sin(i*7.))
        var shade:=Color(RED,.78) if previous else (TONE if t<_second else INK)
        draw_line(Vector2(length*t,at_y-h),Vector2(length*t,at_y+h),shade,2.)


func _draw() -> void:
    if not _reading or _reading.sheet >= 3 or _reading.found:
        return
    var n := 3
    var index:int=_reading.time
    match _reading.sense():
        Log.SOUND:
            var paired:bool = _reading.previous_sound>=0 and _reading.isolated>=0
            if paired: _track_sample(_reading.previous_sound,-11.5,9.0,true)
            _track_sample(_reading.isolated,11.5 if paired else 0.,9.0 if paired else 18.0,false)
            return
        Log.LAYER:
            n=_reading.COATS+1
            index=_reading.raised
        Log.LENS:
            n=2*_reading.TILT+1
            index=_reading.TILT+_reading.angle
        Log.VOICE:
            index=_reading.point
    draw_line(Vector2.ZERO,Vector2(length,0),INK,1.8,true)
    for i in n:
        var pos:=Vector2(i*length/(n-1.),.0)
        var lit:bool = _reading.witnessed(i) if _reading.sense()==Log.VOICE else i==index
        draw_circle(pos,9 if lit else 6,INK,true,-1.,true)
        draw_circle(pos,7 if lit else 4,TONE if lit else Color("ffefc2"),true,-1.,true)
        if i==1 and _reading.pinned:
            draw_line(pos+Vector2(0,8),pos+Vector2(0,18),RED,3,true)
            draw_line(pos+Vector2(-5,18),pos+Vector2(5,18),RED,2,true)
        if index==i:
            draw_colored_polygon(PackedVector2Array([pos+Vector2(-6,-19),pos+Vector2(6,-19),pos+Vector2(0,-11)]),RED)
