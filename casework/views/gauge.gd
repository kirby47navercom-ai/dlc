@tool
extends Control
const Typeset := preload("res://interface/language/typeset.gd")
## 조사 장치의 눈금·반사각·잉크 구멍을 실물 조작 상태로부터 읽는다.
const Bench = preload("res://casework/models/bench.gd")
@export var small: Font
@export var face: Font
@export var pen: Font
@export var brush: Texture2D
@export_group("작업판")
@export var ink := Color("253a49")
@export var plate := Color("19364a")
@export var ivory := Color("ffefd0")
@export var brass := Color("edbb65")
@export var rust := Color("a03424")
@export var cyan := Color("7ae2e3")
@export_range(10,24,1) var frame_rate := 12.0
@export_group("마우스 조작")
@export var row_arrows := Vector2(185,543)
@export var order_arrows := Vector2(78,558)
@export_range(18,32,1) var arrow_radius := 24.0
@export_range(16,26,1) var sheet_spacing := 21.0
@export_group("편집기 미리 보기")
@export var specimen: Resource = preload("res://casework/chapters/station.tres"):
    set(value):
        specimen=value
        if is_node_ready(): _preview()
@export_range(0,5) var page_index := 2:
    set(value):
        page_index = value
        if is_node_ready():
            _preview()
@export_range(0,2) var step_index:=0:
    set(value):
        step_index=value
        if is_node_ready(): _preview()
var model
var clock := 0.0
var _reel_clock := 0.0
var _active := false
var _load := 0.0
var _press := 0.0
var _prev_degree := 0.0
var _last_plate := -1
var drop_row := -1
var help_level := 0
var known := {}
@export_range(0,3) var print_step := 2
var print_gain := 0


func _ready() -> void:
    _preview()
    if not Engine.is_editor_hint():
        set_process(false)
        var prefs := get_tree().get_first_node_in_group(&"player_preferences")
        if prefs:
            prefs.changed.connect(_refit)
            _refit()


func _refit() -> void:
    print_gain = print_step * Typeset.step(self)
    queue_redraw()
    $Tray.queue_redraw()
    if $Tray.insert:
        $Tray.insert.ink.queue_redraw()


func _preview() -> void:
    if not Engine.is_editor_hint(): return
    if not specimen or not "pages" in specimen or specimen.pages.size()<=page_index:
        reset()
        return
    var preview := Bench.new()
    var page: Resource=specimen.pages[page_index]
    if not page or not "instruments" in page or page.instruments.is_empty():
        reset()
        return
    preview.configure(page,mini(step_index,page.instruments.size()-1))
    display(preview,{})


func display(tool, facts: Dictionary) -> void:
    if model != tool:
        drop_row = -1
        _load = 1.0
        _press = 0.0
        _reel_clock = 0.0
    model = tool
    $Tray.display(model)
    known = facts
    _active = model!=null
    if not Engine.is_editor_hint() and model:
        mouse_default_cursor_shape = CURSOR_DRAG if model.kind == "overlay" else CURSOR_POINTING_HAND
    set_process(_active and not model.study)
    queue_redraw()


func reset() -> void:
    model = null
    $Tray.display(null)
    _active = false
    set_process(false)
    queue_redraw()


func mark_turn() -> void:
    _press = 1.0
    $Tray.tap()
    queue_redraw()


func _process(delta: float) -> void:
    if not _active or not is_visible_in_tree():
        return
    clock = fposmod(clock+delta,TAU)
    _load = move_toward(_load,0.0,delta*5.3)
    _press = move_toward(_press,0.0,delta*7.0)
    if model.kind=="film" and not model.paused:
        _reel_clock += delta*frame_rate
        if _reel_clock>=1.0:
            model.cursor = posmod(model.cursor+floori(_reel_clock),model.period)
            _reel_clock = fposmod(_reel_clock,1.0)
    queue_redraw()


func _notification(what: int) -> void:
    if what == NOTIFICATION_TRANSLATION_CHANGED:
        queue_redraw()


func _text(s: String, center: Vector2, width: float, font: Font, px: int, tint: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
    s = tr(s, &"dial")
    if not font:
        return
    px = Typeset.point_size(font,s,width,px+print_gain)
    var base := center + Vector2(-width*0.5,(font.get_ascent(px)-font.get_descent(px))*0.5)
    draw_string(font,base,s,align,width,px,tint)


func _trim(rect: Rect2, tint: Color) -> void:
    draw_texture_rect(brush,rect,false,tint)


func _stud(pos: Vector2, radius: float, tint: Color) -> void:
    draw_circle(pos+Vector2(0,1),radius+1.5,Color("28170e88"),true,-1,true)
    draw_circle(pos,radius,tint,true,-1,true)
    draw_arc(pos,radius*0.71,3.65,5.61,8,Color("fffadcbb"),1.6,true)


func _bed() -> void:
    _trim(Rect2(-9,-6,size.x+18,size.y+11),plate)
    draw_rect(Rect2(10,9,size.x-20,size.y-18),plate)
    for i in range(24,int(size.x)-16,24):
        draw_line(Vector2(i,18),Vector2(i,size.y-17),Color("b8e7ff15"),1)
    for j in range(24,int(size.y)-16,24):
        draw_line(Vector2(15,j),Vector2(size.x-14,j),Color("b8e7ff15"),1)
    for x in [26.0,size.x-26]:
        for y in [24.0,size.y-24]:
            _stud(Vector2(x,y),4.0,brass)


func _draw() -> void:
    if not model or not brush:
        return
    if model.study:
        _bed()
    elif model.network:
        _bed()
        _network()
    elif model.kind=="overlay":
        _bed()
        _overlap()
    else:
        _lanes()


func row_at(point: Vector2) -> int:
    if not Rect2(Vector2.ZERO, size).has_point(point):
        return -1
    return floori(point.y * 4.0 / size.y)


func arrow_at(point: Vector2) -> int:
    var arrows := order_arrows if model.kind == "order" else row_arrows
    if absf(point.x - arrows.x) <= arrow_radius:
        return -1
    if absf(point.x - arrows.y) <= arrow_radius:
        return 1
    return 0


func _lanes() -> void:
    var step := size.y/4.0
    for i in 4:
        var selected: bool = i==model.focus
        var y := (i+.5)*step
        var offset := -14.0*_load*_load + (sin(_press*PI)*2.0 if selected else 0.0)
        draw_set_transform(Vector2(offset,0))
        var pigment := plate if selected else Color("ffefd2d8")
        _trim(Rect2(-4,y-0.48*step,size.x+7,step*0.96),pigment)
        var dark := ivory if selected else ink
        var light := brass if selected else rust
        var text_color := cyan if selected else Color("176767")
        var id: int = model.values[i] if model.kind=="order" else i
        if model.kind=="order":
            _text("%02d" % (i+1),Vector2(56,y),55,small,23,light)
            _text(model.page.captions[id],Vector2(251,y),298,face,25,dark,HORIZONTAL_ALIGNMENT_LEFT)
            if known.has("draft"):
                # 기준 띠는 이전 기록보다 잉크가 마른 경우에만 번진다.
                var older: bool=i>0 and model.values[i-1]>id
                var chip := light if older else dark
                _text("앞선 소인" if older else "",Vector2(424,y),126,pen,19,chip)
                for l in 4-id:
                    draw_line(Vector2(486-4*l,y+9),Vector2(490-4*l,y-9),Color(chip,.76),2.5,true)
            for k in 3:
                draw_line(Vector2(505,y+7*k-7),Vector2(532,y+7*k-7),light,2.3,true)
            _arrows(y,selected,order_arrows)
            if drop_row == i and not selected:
                var edge := y + (0.45 if i > model.focus else -0.45) * step
                draw_line(Vector2(15,edge),Vector2(size.x-15,edge),rust,4,true)
                _stud(Vector2(15,edge),6,rust)
            continue
        _text(model.page.captions[i],Vector2(92,y),138,face,21,dark)
        var now: int = model.reading(i)
        var goal: int = model.reading(i,true)
        var correct := now==goal
        var mark := text_color if correct else light
        _arrows(y,selected,row_arrows)
        match model.kind:
            "stamp":
                for row in 2:
                    var mask: int = model.impression(i,model.values[i] if row==1 else model.reference[i])
                    var yy := y + (-16 if row==0 else 16)
                    for j in 13:
                        var pos := Vector2(273+19*j,yy)
                        var fill := (mask & (1<<j))!=0
                        if fill:
                            draw_circle(pos,5.9,dark if row==0 else mark,true,-1,true)
                        else:
                            draw_circle(pos,5.4,Color(dark,0.67),false,1.6,true)
                    _text("원판" if row==0 else "사본",Vector2(225,yy),48,pen,20,dark)
            "clock":
                _dial(Vector2(249,y),model.values[i],-1,model.period,dark,light)
                _text("%02d" % model.values[i],Vector2(318,y),63,small,25,dark)
                if known.has("cups") and i>0:
                    _text("동시" if now==0 else "먼저" if now<0 else "나중",Vector2(392,y+24),59,pen,18,mark)
                _text("기준" if i==0 else "차이",Vector2(392,y),59,pen,19,light)
                _text("%+d / %+d" % [now,goal],Vector2(483,y),108,small,20,mark)
            "balance":
                _scale(Vector2(401,y),now,goal,dark,light)
                if known.has("replace") and not correct:
                    _text("%+d" % (now-goal),Vector2(404,y-30),51,small,16,mark)
                _text("%d" % model.values[i],Vector2(240,y),60,small,29,dark)
                _text("%d" % now,Vector2(297,y+4),45,small,20,mark)
                _text("%d" % goal,Vector2(504,y+4),45,small,20,dark)
            "spectrum":
                _dial(Vector2(242,y),now,goal,model.period,dark,mark)
                for k in 12:
                    var x := 296+18*k
                    var tint := Color.from_hsv(k/12.0,0.59,0.94)
                    draw_rect(Rect2(x,y-10,15,20),tint)
                    if now==k:
                        draw_rect(Rect2(x-2,y-14,19,28),dark,false,2.2)
                    if goal==k:
                        draw_colored_polygon(PackedVector2Array([Vector2(x,y-26),Vector2(x+15,y-26),Vector2(x+7.5,y-15)]),mark)
                if known.has("key"):
                    _text("%02d" % goal,Vector2(296+goal*18+8,y+26),44,small,16,mark)
            "film":
                _cel(Vector2(265,y),now,dark)
                _cel(Vector2(455,y),goal,light)
                _text("%02d" % (now+1),Vector2(342,y),52,small,19,mark)
                _text("%02d" % (goal+1),Vector2(393,y),52,small,19,dark)
        if correct and model.kind!="order":
            var at := Vector2(558,y)
            draw_polyline(PackedVector2Array([at+Vector2(-7,0),at+Vector2(-2,6),at+Vector2(9,-8)]),text_color,3.4,true)
    draw_set_transform(Vector2.ZERO)


func _arrows(y: float, active: bool, arrows: Vector2) -> void:
    var tint := brass if active else Color(rust, 0.67)
    for side in [-1,1]:
        var p := Vector2(arrows.x if side<0 else arrows.y,y)
        draw_polyline(PackedVector2Array([p+Vector2(-6*side,-9),p,p+Vector2(-6*side,9)]),tint,2.7,true)


func _dial(at: Vector2, tick: int, target: int, n: int, tint: Color, mark: Color) -> void:
    draw_circle(at,33.0,Color(tint,0.7),false,1.5,true)
    for j in n:
        var v := Vector2.UP.rotated(j*TAU/n)
        draw_line(at+v*26,at+v*31,tint,1.5,true)
        if j==target:
            draw_circle(at+v*28,4.8,mark,true,-1,true)
    var needle := Vector2.UP.rotated(tick*TAU/n)
    draw_line(at-needle*5.0,at+needle*24.0,mark,3.6,true)
    _stud(at,4.0,brass)


func _scale(at: Vector2, mass: int, reference: int, tint: Color, edge: Color) -> void:
    var angle := clampf((reference-mass)*0.06,-0.19,0.19)
    var beam := Vector2.RIGHT.rotated(angle)*60
    var axis := at+Vector2(0,-14)
    draw_line(axis-beam,axis+beam,tint,3,true)
    draw_colored_polygon(PackedVector2Array([axis,at+Vector2(-15,21),at+Vector2(15,21)]),edge)
    _stud(axis,4.5,brass)
    for d in [-1,1]:
        var p: Vector2 = axis+beam*d
        draw_polyline(PackedVector2Array([p+Vector2(-21,17),p,p+Vector2(21,17)]),edge,1.7,true)
        draw_line(p+Vector2(-22,17),p+Vector2(22,17),tint,2.8,true)


func _cel(center: Vector2, number: int, tint: Color) -> void:
    var sheet: Texture2D = model.page.reel
    var cells: Vector2i = model.page.cells
    var slice := sheet.get_size()/Vector2(cells)
    var index := roundi((cells.x*cells.y-1)*number/11.0)
    var source := Rect2(Vector2(index%cells.x,index/cells.x)*slice,slice)
    var extent := slice * minf(89/slice.x,48/slice.y)
    draw_rect(Rect2(center-Vector2(51,35),Vector2(102,70)),Color(tint,0.15))
    draw_texture_rect_region(sheet,Rect2(center-extent*0.5-Vector2(0,5),extent),source)
    # Registration notches distinguish even visually identical reel frames.
    for i in model.period:
        var tick := center+Vector2((i-5.5)*7,28)
        var weight := 4.0 if i==number else 1.0
        var height := 10.0 if i==number else 4.0
        draw_line(tick-Vector2(0,height),tick,tint,weight,true)
    for side in [-1,1]:
        for k in 5:
            draw_rect(Rect2(center.x+side*47-2,center.y-30+k*13,4,6),tint)


func _overlap() -> void:
    var origin := size/2.0
    var spacing := sheet_spacing
    for x in range(-10,11):
        for y in range(-6,7):
            draw_circle(origin+Vector2(x,y)*spacing,1.2,Color(ivory,0.35))
    var marks := [Vector2(-3,-1),Vector2(3,-1),Vector2(0,2)]
    var punched: bool = model.page.id in ["punch","strap","toby","consent"]
    if punched:
        marks = [Vector2(-2,-1),Vector2(2,1)]
    else:
        marks[1].y = posmod(model.page.variation,3)-1
    var index: int = model.plate*3
    var shift := Vector2(model.values[index]-4,model.values[index+1]-4)*spacing
    for layer in 2:
        var tint := brass if layer==0 else cyan
        var turn: float = 0.0 if layer==0 else PI*0.5*model.values[index+2]
        draw_set_transform(origin+(Vector2.ZERO if layer==0 else shift),turn)
        var plate_area := Rect2(-104,-79,208,158)
        draw_rect(plate_area,Color(tint,0.14))
        draw_rect(plate_area,tint,false,2,true)
        draw_line(Vector2(70,-79),Vector2(104,-45),tint,3.0,true)
        draw_line(Vector2(-83,62),Vector2(-37,62),tint,1.6,true)
        draw_line(Vector2(-83,54),Vector2(-12,54),tint,1.6,true)
        for pin in marks:
            var p: Vector2 = pin*spacing
            # 마름모 펀치의 오른쪽 위 모서리만 깎여 있다.
            var points := PackedVector2Array([p+Vector2(0,-16),p+Vector2(7,-9),p+Vector2(7,-2),p+Vector2(16,0),p+Vector2(0,16),p+Vector2(-16,0),p+Vector2(0,-16)])
            if punched:
                # 토비의 펀치는 두 구멍 가운데 오른쪽 마름모의 윗귀만 이가 나갔다.
                points = PackedVector2Array([p+Vector2(16,0),p+Vector2(0,16),p+Vector2(-16,0),p+Vector2(0,-16),p+Vector2(16,0)])
                if pin == marks[1]:
                    points = PackedVector2Array([p+Vector2(16,0),p+Vector2(0,16),p+Vector2(-16,0),p+Vector2(-8,-8),p+Vector2(0,-3),p+Vector2(8,-8),p+Vector2(16,0)])
            draw_colored_polygon(points,Color(tint,0.25))
            draw_polyline(points,tint,2.5,true)
            draw_circle(p,2,tint,true,-1,true)
    draw_set_transform(Vector2.ZERO)
    if known.has("strap"):
        var axis:=Vector2(80,305)
        draw_arc(axis,31,0,TAU,40,Color(ivory,.55),1.5,true)
        for radial in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
            draw_line(axis+radial*23,axis+radial*32,brass,2.0,true)
        draw_line(axis,axis+Vector2.UP.rotated(model.values[index+2]*PI*.5)*26,cyan,3.0,true)
        draw_circle(axis,4.2,brass,true,-1,true)
    _text("원본",Vector2(71,66),89,pen,22,brass)
    _text("사본 %d" % (model.plate+1),Vector2(501,66),108,pen,22,cyan)
    _text("%d°" % (model.values[index+2]*90),Vector2(497,320),96,small,20,ivory)


func _unit() -> float:
    return minf((size.x-106)/model.network.columns,(size.y-50)/model.network.rows)


func _start() -> Vector2:
    return size*.5 - Vector2(model.network.columns,model.network.rows)*_unit()*.5


func pick_cell(local: Vector2) -> int:
    var coord := ((local-_start())/_unit()).floor()
    if coord.x < 0 or coord.x >=model.network.columns or coord.y<0 or coord.y>=model.network.rows:
        return -1
    return int(coord.y*model.network.columns+coord.x)


func _network() -> void:
    var board = model.network
    var step := _unit()
    var corner := _start()
    var half := step*0.5
    var points := PackedVector2Array()
    var pulse := clock*3.0
    var highlight: int = board.inspect_cell() if help_level in [1,2] else board.next_joint().x if help_level==3 else -1
    for i in board.kinds.size():
        var pos: Vector2 = corner+(Vector2(board.cell(i))+Vector2(.5,.5))*step
        points.append(pos)
        var active: bool = i==model.focus
        var inside: bool = board.travelled.has(i)
        var tint := brass if inside else Color("a98b61")
        var square := Rect2(pos-Vector2(half,half),Vector2(step,step)).grow(-2.0)
        draw_rect(square,Color(cyan,0.115) if inside else Color(ivory,0.052))
        draw_rect(square,Color(ivory,0.24),false,1.3)
        var part: int = board.kinds[i]
        var angle: int = board.rotations[i]
        if part==board.PIPE or part==board.BEND:
            var a := Vector2.RIGHT.rotated(angle*PI*.5)*half
            var b := a.rotated(PI*.5) if part==board.BEND else -a
            var path := PackedVector2Array([pos+a,pos,pos+b])
            draw_polyline(path,Color("0a1921"),step*.28,true)
            draw_polyline(path,tint,step*.21,true)
            draw_polyline(path,Color("725336"),step*.105,true)
            for end in [pos+a,pos+b]:
                var cross: Vector2 = (pos-end).normalized().orthogonal()*step*.14
                draw_line(end-cross,end+cross,tint,3.3,true)
        elif part==board.MIRROR:
            var arm := Vector2(half*.61,half*.61*(1 if angle==0 else -1))
            draw_line(pos-arm,pos+arm,Color("0c242f"),9.4,true)
            draw_line(pos-arm,pos+arm,ivory,5.4,true)
            draw_line(pos-arm-Vector2(0,1.7),pos+arm-Vector2(0,1.7),Color("64b5e1"),2.6,true)
        else:
            draw_circle(pos,3.0,Color(ink.lightened(.27),0.8),true,-1,true)
        if i==highlight:
            var guide := square.grow(-6.0)
            var span := step*.18
            for sign_x in [-1,1]:
                for sign_y in [-1,1]:
                    var edge := guide.get_center()+guide.size*.5*Vector2(sign_x,sign_y)
                    draw_polyline(PackedVector2Array([edge-Vector2(sign_x*span,0),edge,edge-Vector2(0,sign_y*span)]),ivory,3.2,true)
        if active:
            draw_rect(square.grow(-1.0),brass,false,3.4+sin(pulse)*.75,true)
    var first := points[board.path[0]]
    var last := points[board.path[-1]]
    _text("입구",Vector2(maxf(first.x-half-30,32),first.y),55,pen,20,ivory)
    _text("출구",Vector2(minf(last.x+half+30,size.x-32),last.y),55,pen,20,cyan if board.arrived else ivory)
    var trace := PackedVector2Array([first-Vector2(half+4,0)])
    for i in board.travelled:
        trace.append(points[i])
    if board.exit_side>=0:
        trace.append(trace[-1]+Vector2(board.DELTA[board.exit_side])*(half+4))
    if trace.size()>1:
        draw_polyline(trace,Color(cyan,0.23),9.0,true)
        draw_polyline(trace,cyan,3.1,true)
        for i in range(trace.size()-1):
            var f := fposmod(clock*4.0,1.0)
            draw_circle(trace[i].lerp(trace[i+1],f),2.3,Color.WHITE,true,-1,true)
    for k in board.checkpoints.size():
        var pos := points[board.checkpoints[k]]+Vector2(half*.59,-half*.59)
        _stud(pos,11.8,cyan if k<board.lit else brass)
        _text(str(k+1),pos,20,small,16,ink)
