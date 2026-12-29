extends "res://casework/onsite/surface.gd"
## Lens and replay reveal the same interval through different shapes.
@export_range(1, 4, .1, "suffix:s") var sweep := 2.4
@export var cooling := Color("f8faed")
@export var warmth := Color("e76523")
var thermal := true
var _clock := 0.0
var _last := -1
var _slide_y: float
@onready var places := $Places


func bind(instrument, research, calm: bool) -> void:
    super(instrument,research,calm)
    thermal = true
    _clock = 0
    _last = -1
    set_process(not still)


func link_caption() -> String:
    return "열감"


func replay_caption() -> String:
    return "잔상"


func action(code: int, dx: int, dy: int) -> bool:
    if code in [KEY_Q,KEY_R]:
        thermal = code == KEY_Q
        _clock = 0
    elif code == KEY_F:
        _take(tool.focus)
    elif dx:
        var side := 1 if dx < 0 else 2
        tool.place(0 if tool.parts[tool.focus] == side else side)
    elif dy:
        tool.move(0,dy)
    else:
        return false
    return true


func _take(i: int) -> void:
    tool.focus = i
    if tool.parts[i] != 0:
        tool.place(0)
    else:
        tool.place(1 if tool.parts.has(2) or not tool.parts.has(1) else 2)


func press(at: Vector2) -> int:
    var i := slot_at(places,at)
    if i < 0:
        return 0
    _take(i)
    return KEY_F


func notice() -> String:
    if tool.parts.count(0) == 2:
        if tool.solved():
            return "식은 정도가 같다. 두 자국이 가리키는 순간도 겹친다."
        return "두 자국의 눈금이 다르다. 하나를 거두고 다시 맞댄다."
    return "열감  ·  같은 온기에는 같은 수의 고리가 남는다." if thermal else "잔상  ·  같은 순간에 닿은 자국은 같은 칸에서 빛난다."


func objection() -> String:
    if tool.parts.count(0) > 2:
        return "양쪽에 하나씩 놓고 어느 순간에 남았는지 비교한다."
    return notice()


func refresh() -> void:
    for i in places.get_child_count():
        var item = places.get_child(i)
        var side: int = tool.parts[i]
        var level: int = tool.sample.marks[i]
        item.get_node("Name").write(tool.sample.labels[i])
        item.get_node("Flag").visible = side > 0
        item.get_node("Side").visible = side > 0
        item.get_node("Side").write("Ⅰ" if side == 1 else "Ⅱ")
        item.get_node("Pin").visible = i == tool.focus
        var measure := "│ ".repeat(level).strip_edges()
        item.get_node("Heat").write(measure if thermal else "%02d / 05" % level)
    if _last != tool.focus:
        if _last >= 0:
            places.get_child(_last).position.y = _slide_y
        _last = tool.focus
        var selected: Control = places.get_child(_last)
        if not selected.has_meta("baseline"):
            selected.set_meta("baseline",selected.position.y)
        _slide_y = selected.get_meta("baseline")
        raise(selected, _slide_y-12)
    queue_redraw()


func close() -> void:
    super()
    if _last >= 0:
        places.get_child(_last).position.y = _slide_y
        _last = -1


func _process(delta: float) -> void:
    _clock = fmod(_clock+delta/sweep,1.0)
    queue_redraw()


func _drop(p: Vector2, w: float) -> void:
    draw_set_transform(p,0,Vector2(1,.67))
    draw_circle(Vector2(1,4),w,Color("60361475"),true,-1,true)
    draw_circle(Vector2.ZERO,w,Color("342b24c7"),true,-1,true)
    draw_circle(Vector2.ZERO,w*.87,Color("5f969ab9"),true,-1,true)
    draw_arc(Vector2.ZERO,w*.69,.18,1.7,18,Color("c6ffef"),2.8,true)
    draw_circle(Vector2(-.39,-.41)*w,w*.19,Color("fff1ce"),true,-1,true)


func _draw() -> void:
    if not tool:
        return
    for i in places.get_child_count():
        var item: Control = places.get_child(i)
        var p := item.position + Vector2(item.size.x*.5,96.0)
        var power: int = tool.sample.marks[i]
        var focus: bool = i == tool.focus
        var edge_color: Color = gold if focus else paper
        draw_set_transform(p,0,Vector2(1,.52))
        var r := [71.,41.,93.,71.][i] as float
        draw_circle(Vector2.ZERO,r+8,Color("4b211789"),true,-1,true)
        draw_arc(Vector2.ZERO,r,.12,TAU-.04,48,Color("411712ae"),7,true)
        draw_arc(Vector2.ZERO,r,1.0,3.35,28,Color("ffc5799a"),2,true)
        if thermal:
            # Use an unchanging, countable set of arcs as well as the glow.
            for k in power:
                var extent := r+4+k*6
                draw_arc(Vector2.ZERO,extent,.18,PI-.18,36,dark,5,true)
                draw_arc(Vector2.ZERO,extent,.18,PI-.18,36,edge_color,2,true)
            var rise := 0.0 if still else sin(TAU*_clock+i*.3)
            draw_circle(Vector2.ZERO,r,Color(warmth,.14+power*.105+.036*rise),true,-1,true)
        if i == 2:
            # A broad, concentric base with the dry gap beneath the spout.
            for radius in [40,52,66,74]:
                draw_arc(Vector2.ZERO,radius,.02,TAU-.55,48,Color("592816b3"),4,true)
                draw_arc(Vector2.ZERO,radius-3,0,PI,32,Color("fff0aeaf"),2,true)
            draw_line(Vector2(61,-45),Vector2(106,-60),Color("612811c9"),6,true)
            draw_line(Vector2(80,-10),Vector2(106,-60),Color("612811c9"),6,true)
        if i == 1:
            _drop(p+Vector2(-46,-25),9)
            _drop(p+Vector2(41,4),11)
            _drop(p,31)
        draw_set_transform(Vector2.ZERO)
        if not thermal:
            var opacity := .72 if still else clampf(1.0 - absf(_clock*5 - (power-.5)),.1,1.0)
            var start := p + Vector2(-80 if i<2 else 80,-92)
            draw_dashed_line(start,p,Color(dark,.91),6,10,true,true)
            draw_dashed_line(start,p,Color(cooling,opacity),3,10,true,true)
            for n in 5:
                var dot := p+Vector2((n-2)*24,43)
                draw_circle(dot,9,dark)
                draw_circle(dot,7,edge_color,n+1==power,-1.0 if n+1==power else 1.5,true)
            draw_arc(p,75+4*opacity,0,TAU,40,Color(cooling,opacity),3,true)
        if focus:
            draw_arc(p,124,PI-.4,PI+.4,20,gold,4,true)
            draw_arc(p,124,-.4,.4,20,gold,4,true)
