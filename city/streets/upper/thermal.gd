@tool
extends Node2D
## The same curved band drives the cape and the rising flecks. Move the
## outlet or End in the street scene to move both the current and its ink.
@export_range(65,300,1,"suffix:px") var half_height := 175.0
@export_range(-145,145,1,"suffix:px") var bow := -46.0
@export_range(.8,4,.1,"suffix:s") var cycle := 2.1
@export var ember := Color("fe964e")
@export var glint := Color("ffef9f")
@export var ochre := Color("743517")
@onready var end: Marker2D = $End
var _phase := 0.0
var _lit := -3.0
var _still := false


func _ready() -> void:
    if not Engine.is_editor_hint():
        var bounds := Rect2(Vector2.ZERO,end.position).abs().grow_individual(40,half_height+absf(bow)+42,40,half_height+absf(bow)+42)
        $Bounds.rect = bounds
        $Bounds.screen_entered.connect(_refresh)
        $Bounds.screen_exited.connect(_refresh)
        enable(false,false)


func _refresh() -> void:
    set_process(visible and not _still and $Bounds.is_on_screen())


func enable(active: bool, calm: bool) -> void:
    visible = active
    _still = calm
    _refresh()
    if not active or calm:
        _phase = .31
    _lit = -3.0
    queue_redraw()


func _arc(f: float) -> Vector2:
    return end.position * f + Vector2.DOWN*(4.0*bow*f*(1.0-f))


func carry(point: Vector2) -> bool:
    if not visible or absf(end.position.x) < 1.0:
        return false
    var p := to_local(point)
    var f := p.x/end.position.x
    if f < 0 or f > 1 or absf(p.y-_arc(f).y) > half_height:
        return false
    _lit = f
    return true


func _process(dt: float) -> void:
    if not Engine.is_editor_hint():
        _phase = fmod(_phase+dt/cycle,1.0)
    queue_redraw()


func _draw() -> void:
    if not is_node_ready() or absf(end.position.x) < 1:
        return
    if Engine.is_editor_hint():
        for side in [-1,1]:
            var edge := PackedVector2Array()
            for i in 37:
                edge.append(_arc(i/36.0)+Vector2.DOWN*(side*half_height))
            draw_polyline(edge,Color(ember,.7),2,true)
    var count := maxi(2,roundi(absf(end.position.x)/246))
    for i in count:
        var f := (i+.5)/count
        var lit := 1.0-smoothstep(0.0,.19,absf(f-_lit))
        var wave := fmod(i*.618+_phase,1.0)
        var opacity := .74+.21*lit
        for j in 2:
            var ribbon := PackedVector2Array()
            var top := 0.0
            var level := fmod(wave + .5*j,1.0)
            var a := opacity*smoothstep(0.0,.24,level)*smoothstep(0.0,.24,1.0-level)
            var edge := PackedColorArray()
            var center := PackedColorArray()
            var ink := ember.lerp(glint,.50+lit*.42)
            for k in 25:
                var t := k/24.0
                var x := (i-.34+1.17*t+.38*level)/count
                top = (1.0-2*level)*half_height*.83 - 67*(t-.5) + 15*sin(t*TAU+level*TAU+i)
                ribbon.append(_arc(x)+Vector2.DOWN*top)
                var fade := a*maxf(0.0,sin(PI*t))
                edge.append(Color(ochre,.84*fade))
                center.append(Color(ink,fade))
            draw_polyline_colors(ribbon,edge,7.4,true)
            draw_polyline_colors(ribbon,center,3.7+lit,true)
            draw_line(ribbon[11],ribbon[14],Color(glint,a),3.7,true)
            for k in [7,16]:
                var spark := ribbon[k] - Vector2(4,20+9*sin(k+i+level*TAU))
                draw_colored_polygon(PackedVector2Array([spark+Vector2(0,-8),spark+Vector2(3,0),
                    spark+Vector2(0,8),spark-Vector2(3,0)]),Color(glint,a))
    if not _still:
        _lit = -3.0
