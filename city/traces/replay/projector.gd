extends Node2D
## Post-proof street replay. There is one playhead, and no additional input
## mode. Two visits can reveal different layers without changing a save.
@export var required: PackedStringArray
@export var second_read: PackedStringArray
@export_enum("Post","Platform","Furnace","Cups","Press","Canal","Dome") var scene := 0
@export_range(160,720,5,"suffix:px") var reach := 395.0
@export var light := Color("ffda95")
@export var water := Color("81f0f4")
@export var dark := Color("173b49")
@export var digits: Font
@export_range(16,32,1,"suffix:px") var point_size := 24
var second := false
var _quiet := false
var _phase := -1.0
var _live := false


func _ready() -> void:
    hide()


func available(game: Node) -> bool:
    if absf(game.hero.global_position.x-global_position.x)>reach or absf(game.hero.global_position.y-global_position.y)>155:
        return false
    if not game.state.field_skill("OC_WORLD") or not game.state.has("SYS_ECHO"):
        return false
    if game.zone in [1,2] and not game.has("echo"):
        return false
    var note=game.state.research
    for proof in required:
        if not note.proved(proof):
            return false
    return true


func start(game: Node) -> bool:
    if not available(game):
        return false
    var note=game.state.research
    second=not second_read.is_empty()
    for proof in second_read:
        if not note.proved(proof):
            second=false
            break
    _quiet=game.hud.preferences!=null and (game.hud.preferences.values.motion or game.hud.preferences.values.soft_light)
    for prop in $Props.get_children():
        prop.prepare(note)
    _phase=-1.0
    _live=true
    show()
    seek(0.0)
    return true


func stop() -> void:
    _live=false
    hide()


func seek(t: float) -> void:
    if not _live or is_equal_approx(t,_phase):
        return
    _phase=t
    var beat := t if not _quiet else minf(.965,(floorf(t*10.0)+.5)*.1)
    for prop in $Props.get_children():
        prop.expose(beat,_quiet)
    modulate.a=1.0 if _quiet else smoothstep(0,.075,t)*(1.0-smoothstep(.89,1.0,t))
    queue_redraw()


func _ray(a: Vector2, b: Vector2, color: Color, thick := 3.0) -> void:
    draw_line(a,b,Color(dark,.8),thick+2.5,true)
    draw_line(a,b,color,thick,true)


func _time(at: Vector2, reading: String, color: Color) -> void:
    var wide := digits.get_string_size(reading,HORIZONTAL_ALIGNMENT_LEFT,-1,point_size).x*.5+12
    var box := Rect2(at-Vector2(wide,17),Vector2(wide*2,34))
    draw_rect(box,Color(dark,.94))
    draw_rect(box,color,false,2,true)
    draw_string(digits,at+Vector2(-wide+12,8),reading,HORIZONTAL_ALIGNMENT_LEFT,-1,point_size,color)


func _tracks(a: Vector2, b: Vector2, t: float, count: int, wet: bool) -> void:
    var direction := a.direction_to(b)
    for i in count:
        var q := float(i)/count
        if t<q:
            return
        var half := -1 if i%2==0 else 1
        var at := a.lerp(b,q)+direction.orthogonal()*half*8.0
        var color := water if wet else light
        draw_set_transform(at+$Focus.position,direction.angle()+half*.13,Vector2(1,.60))
        for size in [13.0,10.0]:
            var c := dark if size>11 else color
            draw_circle(Vector2(5,0),size,c,true,-1,true)
            draw_rect(Rect2(Vector2(-12,0)-Vector2(size*.50,size*.71),Vector2(size,size*1.42)),c)
        for shift in [-1,4,9]:
            draw_line(Vector2(shift,-7),Vector2(shift+2,7),dark,1.2,true)
        draw_set_transform($Focus.position)
        if wet:
            draw_arc(at+Vector2.DOWN*9,6,0,TAU,13,water,1.6,true)


func _heat(at: Vector2, rise: float, color: Color) -> void:
    for n in 3:
        var points := PackedVector2Array()
        for j in 13:
            var f:=j/12.0
            points.append(at+Vector2((n-1)*20+sin(f*5+_phase*12+n*.67)*6,-f*rise))
        draw_polyline(points,Color(dark,.57),5,true)
        draw_polyline(points,color,2.7,true)


func _draw() -> void:
    if not _live:
        return
    var t := _phase if not _quiet else minf(.965,(floorf(_phase*10.0)+.5)*.1)
    # The field remains lit. Project only around the recovered exhibit.
    var focus: Vector2 = $Focus.position
    var source: Vector2 = $Source.position
    var edge: Vector2 = $Edge.position-focus
    var spread := absf(edge.x)
    var size := Vector2(spread,absf(edge.y))
    for n in 9:
        var fade := 1.27-n*.064
        draw_set_transform(focus,0.0,size*fade)
        draw_circle(Vector2.ZERO,1,Color(dark,.152),true,-1,true)
        draw_set_transform(Vector2.ZERO)
    for side in [-1,1]:
        var p := focus+Vector2(spread*side,.0)
        draw_line(source,p,Color(water,.35),1.6,true)
        draw_arc(source,8.0,0,TAU,25,light,2,true)
        for n in 3:
            var start := -0.7+n*.57+(PI if side<0 else 0.0)
            draw_arc(focus,spread,start,start+.29,16,Color(light,.62),2.2,true)
    draw_set_transform(focus)
    _action(t)
    draw_set_transform(Vector2.ZERO)

func _puncture(at: Vector2, color: Color) -> void:
    var hole := PackedVector2Array([Vector2(-13,0),Vector2(-3,-11),Vector2(3,-11),Vector2(13,0),Vector2(0,14)])
    for i in hole.size():
        hole[i]+=at
    draw_colored_polygon(hole,dark)
    hole.append(hole[0])
    draw_polyline(hole,color,2.5,true)


func _action(t: float) -> void:
    match scene:
        0:
            var rows := 3 if second else 2
            for i in rows:
                var p := Vector2(64, -61+i*55)
                if t>.20+i*.15:
                    _puncture(p,water if i==2 else light)
            _tracks(Vector2(198,283),Vector2(-160,283),smoothstep(.23,.74,t),7,false)
        1:
            var loading := smoothstep(.43,.68,t)
            _time(Vector2(-104,-108),"10:21" if t<.54 else "10:27",light)
            _ray(Vector2(-160,80),Vector2(157,80),light)
            if t>.45:
                _tracks(Vector2(201,288),Vector2(-112,288),loading,6,true)
                if second:
                    _time(Vector2(118,-108),"10:21",water)
                    _ray(Vector2(174,-82),Vector2(199,-68),water)
                    _ray(Vector2(199,-68),Vector2(199,108),water)
                    for n in 3:
                        var a := Vector2(199,104+fposmod(t*186+n*54,158.0))
                        draw_circle(a,6,dark,true,-1,true)
                        draw_circle(a,4,water,true,-1,true)
        2:
            _time(Vector2(-95,-108),"10:30",light)
            for i in 3:
                var x := -35+i*13
                if t>.21+.06*i:
                    _ray(Vector2(x,-115),Vector2(x+6,-108),light)
                    _ray(Vector2(x+6,-108),Vector2(x,-101),light)
            if t>.2:
                _heat(Vector2(-88,-26),smoothstep(.2,.57,t)*57,light)
            if second:
                var at:=Vector2(94,42+smoothstep(.52,.62,t)*15)
                _ray(at-Vector2(65,0),at+Vector2(65,0),water)
                _ray(at+Vector2.DOWN*6,Vector2(94,78),water)
                if t>.6:
                    _time(Vector2(94,105),"8 kg",water)
        3:
            for n in [-1,1]:
                var pulse := smoothstep(.07,.27,t)
                draw_circle(Vector2(94*n,48),41,Color(dark,.68),true,-1,true)
                draw_arc(Vector2(94*n,12),61,0.1,2.98,32,light,3.5,true)
                _heat(Vector2(94*n,-35),pulse*56,water)
                if t>.18:
                    var lean := -1.02 if n>0 else -.3
                    draw_set_transform($Focus.position+Vector2(94*n,71),lean,Vector2(.43,1.0))
                    draw_circle(Vector2(0,16),36,Color(dark,.89),true,-1,true)
                    draw_set_transform($Focus.position)
        4:
            for n in 3:
                var x := (n-1)*75.0
                var at := Vector2(x,21)
                draw_rect(Rect2(at-Vector2(30,39),Vector2(60,78)),Color(dark,.83))
                draw_rect(Rect2(at-Vector2(30,39),Vector2(60,78)),light,false,2.0,true)
                if t<.47+n*.115:
                    for j in 4:
                        _ray(at+Vector2(-16,j*12-18),at+Vector2(16,j*12-18),light,3.5)
            if second and t<.46:
                _ray(Vector2(-168,-47),Vector2(147,-107),water,2.0)
        5:
            _time(Vector2(-95,-102),"10:21",light)
            _time(Vector2(107,-102),"10:21",water)
            _ray(Vector2(-177,74),Vector2(15,74),light)
            _ray(Vector2(20,-76),Vector2(20,86),water,1.6)
            _tracks(Vector2(217,287),Vector2(-216,287),smoothstep(.09,.76,t),8,true)
            _ray(Vector2(148,62),Vector2(185,91),water)
            _ray(Vector2(185,91),Vector2(185,247),water)
        6:
            _ray(Vector2(-177,2),Vector2(-97,-66),light,3)
            _ray(Vector2(176,2),Vector2(173,-76),water,3)
            if second and t>=.29:
                for side in [-1,1]:
                    var outlet := Vector2(side*129,80)
                    _ray(Vector2(0,-19),Vector2(0,18),light)
                    _ray(Vector2(0,18),outlet,water)
                    var point := Vector2(0,18).lerp(outlet,smoothstep(.33,.71,t))
                    draw_circle(point,9,dark,true,-1,true)
                    draw_circle(point,6,light,true,-1,true)
