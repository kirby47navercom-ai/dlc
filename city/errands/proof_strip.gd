@tool
extends Control
## This is an impression of the player's arrangement, not a solution checker.
## Each column stays under its card as the cards change places.
@export var sample: Resource:
    set(value):
        sample = value
        if Engine.is_editor_hint() and is_node_ready():
            _preview()
@export var plates: Texture2D
@export var lettering: Font
@export var ink := Color("ffdf9b")
@export var beam := Color("a6e5df")
@export var mark := Color("ff9661")
@export var ground := Color("143438")
@export_range(0., .4, .01) var duration := .19
@export var gap := 184.
var sheet: Resource
var layout := PackedInt32Array()
var observed := PackedInt32Array()
var tilt := 0.
var _motion: Tween


func _ready() -> void:
    if Engine.is_editor_hint():
        _preview()


func _preview() -> void:
    if sample and sample.has_method("fits"):
        expose(sample, sample.opening, PackedInt32Array(range(sample.notes.size())), gap, true)


func expose(data: Resource, cards: PackedInt32Array, notes: PackedInt32Array, spacing: float, still: bool) -> void:
    var opening := not visible or data != sheet
    sheet = data
    layout = cards.duplicate()
    observed = notes
    gap = spacing
    $Title.text = sheet.instrument_title
    var target := 0.
    if sheet.specimen_row == 2:
        var units := studs()
        target = clampf(float(units[0]+units[3]-units[1]-units[2])*4., -16., 16.)
    if _motion:
        _motion.kill()
    show()
    if still or duration == 0. or not is_inside_tree():
        modulate.a = 1.
        _swing(target)
    else:
        _motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
        _motion.tween_property(self, "modulate:a", 1., duration).from(.08 if opening else modulate.a)
        _motion.tween_method(_swing, 0. if opening else tilt, target, duration)
    queue_redraw()


func _swing(angle: float) -> void:
    tilt = angle
    queue_redraw()


func studs() -> PackedInt32Array:
    var counts := PackedInt32Array()
    for item in layout.size():
        counts.append(sheet.values[layout.find(item)])
    return counts


func _column(slot: int) -> float:
    return size.x*.5 + (slot-(layout.size()-1)*.5)*gap


func _line(a: Vector2, b: Vector2, color: Color, width := 2.) -> void:
    draw_line(a,b,color,width,true)


func _ring(p: Vector2, radius: float, color: Color, width := 2.) -> void:
    draw_arc(p,radius,0,TAU,42,color,width,true)


func _words(center: Vector2, caption: String, color: Color, point := 23) -> void:
    var w := lettering.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,point).x
    draw_string(lettering,center + Vector2(-w/2.,lettering.get_ascent(point)*.38),caption,
            HORIZONTAL_ALIGNMENT_LEFT,-1,point,color)


func _cut(frame: int, crop: Rect2, location: Vector2, scale_by := 1.) -> void:
    var origin := Vector2(frame%5,floori(frame/5.))*120.
    draw_texture_rect_region(plates,Rect2(location-(crop.size*scale_by*.5),crop.size*scale_by),
            Rect2((origin+crop.position)*2.,crop.size*2.))


func _draw() -> void:
    if not sheet or layout.is_empty():
        return
    draw_rect(Rect2(Vector2(2,4),size),Color(0.15,.1,.04,.25))
    draw_rect(Rect2(Vector2.ZERO,size),ground)
    draw_rect(Rect2(Vector2(4,4),size-Vector2(8,8)),Color(ink,.8),false,1.6)
    for sx in [16.,size.x-16.]:
        for sy in [16.,size.y-16.]:
            draw_circle(Vector2(sx,sy),5.,ink)
            _line(Vector2(sx-3,sy+1),Vector2(sx+3,sy-1),ground,2.)
    for x in [42.,size.x-156.]:
        _line(Vector2(x,28),Vector2(x+114,28),Color(ink,.65))
        _line(Vector2(x+19,34),Vector2(x+95,34),Color(ink,.38),1.)
    match sheet.specimen_row:
        0: _seals()
        1: _platform()
        2: _scale()
        3: _shade()
        4: _types()
        5: _water()


# Two rubbings under each person. Matching them would mean using local paper.
func _seals() -> void:
    var homes: PackedStringArray = sheet.rules[0].get_slice("|",1).split(",")
    for slot in layout.size():
        var p := Vector2(_column(slot),104.)
        for side in [-1,1]:
            var item: int = layout[slot] if side == -1 else homes.find(str(slot))
            var stamp := p+Vector2(40*side,0)
            draw_circle(stamp,34.,Color("faedcc") if side < 0 else Color("ebc186"))
            _ring(stamp,31.,Color("88502b"),1.6)
            var area := Rect2(0,0,54,54)
            if item == 2: area = Rect2(11,6,75,54)
            if item == 3: area = Rect2(5,42,66,68)
            if item == 4: area = Rect2(12,10,75,48)
            _cut(item,area,stamp,50./area.size.x)


# Do not draw the bouquet locations before Nora has seen both the note and the train order.
func _platform() -> void:
    for i in layout.size():
        var x := _column(i)
        var wash := i in [0,1]
        var chalk := beam if wash else Color(ink,.45)
        var rect := Rect2(x-48,75,96,37)
        draw_rect(rect,Color(chalk,.32 if wash else .04))
        draw_rect(rect,chalk,false,2.)
        for j in 3:
            draw_rect(Rect2(x-38+j*28,83,19,14),chalk,false,2.)
        for offset in [-28.,28.]:
            _ring(Vector2(x+offset,121),8,chalk,3.)
        if wash:
            for j in 3:
                _line(Vector2(x-67+j*44,138+j%2*6),Vector2(x-32+j*44,138+j%2*6),beam,3.)
        if 2 in observed and 3 in observed and abs(i-1)==1:
            _cut(1,Rect2(4,4,54,54),Vector2(x+43,74),.87)


func _scale() -> void:
    var counts := studs()
    var c := size.x*.5
    var fulcrum := Vector2(c,72)
    draw_colored_polygon(PackedVector2Array([Vector2(c-31,149),fulcrum,Vector2(c+31,149)]),Color(ink,.58))
    _line(Vector2(c-50,149),Vector2(c+50,149),ink,5.)
    for side in [-1,1]:
        var x: float = c + 233*side
        var y: float = 72 - tilt*side
        _line(fulcrum,Vector2(x,y),ink,4.)
        for d in [-1,1]:
            _line(Vector2(x,y),Vector2(x+d*156,y+55),ink)
        _line(Vector2(x-155,y+55),Vector2(x+155,y+55),ink,5.)
        var pair := [0,3] if side<0 else [1,2]
        for index in 2:
            var item: int = pair[index]
            var place := Vector2(x+(-49 if index==0 else 49),y+36)
            var warm := 3 in observed and item in [0,1]
            var letter := tr(sheet.items[item]).get_slice(" ",1)
            _words(place, "%s  %d" % [letter,counts[item]],mark if warm else beam,24)
        _words(Vector2(x,y+37),"+",ink,20)
    draw_circle(fulcrum,13.,ground)
    _ring(fulcrum,11.,ink,3.)
    _ring(fulcrum,4.,beam,2.)


func _shade() -> void:
    for slot in layout.size():
        var a := Vector2(_column(slot),73.)
        if slot%2==0:
            draw_circle(a,12.,ink)
            for i in 10:
                var ray := Vector2.RIGHT.rotated(i*TAU/10.)
                _line(a+ray*16,a+ray*22,ink,2.5)
        else:
            _line(a+Vector2(-24,0),a+Vector2(24,0),beam,3.)
            for i in 5:
                _line(a+Vector2(i*10-23,0),a+Vector2(i*10-28,9),beam)
        _cut(15+layout[slot],Rect2(0,0,120,120),Vector2(a.x,128),.52)
    if 1 in observed:
        var x := _column(layout.find(2))
        var end := minf(x+gap-36,size.x-20)
        var arc := Curve2D.new()
        arc.add_point(Vector2(x+25,115),Vector2.ZERO,Vector2(31,-17))
        arc.add_point(Vector2(end,126),Vector2(-19,-24))
        draw_polyline(arc.tessellate(),mark,3.,true)
        draw_circle(Vector2(end,129),5.,mark)


func _types() -> void:
    var a := _column(layout.find(0))
    var b := _column(layout.find(4))
    _line(Vector2(a,63),Vector2(b,63),ink,3.)
    for x in [a,b]:
        _line(Vector2(x,62),Vector2(x,76),ink,3.)
    for slot in layout.size():
        var x := _column(slot)
        _cut(20+layout[slot],Rect2(25,56,70,46),Vector2(x,99),1.13)
        _line(Vector2(x,129),Vector2(x,150),beam,3.)
        if slot!=layout.size()-1:
            for step in range(1,10):
                var mark_x := x + gap*step/10.
                _line(Vector2(mark_x,150),Vector2(mark_x,136 if step==5 else 143),Color(beam,.7))


func _water() -> void:
    for slot in layout.size():
        var item := layout[slot]
        var x := _column(slot)
        var amount: int = sheet.marks[item]
        for i in 4:
            var wet := i<amount
            var block := Rect2(x-47,132-i*19,94,15)
            draw_rect(block,Color(beam,.72 if wet else .06))
            draw_rect(block,Color(beam,.87 if wet else .42),false,1.)
        var level := Vector2(x+56,139-(amount-1)*19)
        draw_rect(Rect2(level-Vector2(3.5,3.5),Vector2(7,7)),ink)
        _words(Vector2(x,58),tr(sheet.items[item]).get_slice(" ",1),ink,21)
