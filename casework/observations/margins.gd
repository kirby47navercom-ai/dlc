@tool
extends "res://casework/observations/insert.gd"
## A raised mark can have the right outline yet still block the lamp.
@export_range(12,24) var small_hole := 18.0
@export_range(18,38) var large_hole := 30.0
@export_range(.25,.65) var clipped_corner := .46875
@export_range(.10,.36,.01) var stack_time := .22
var _pinned := -1
var _press: Tween


func item(i: int) -> TextureRect:
    return get_node("Item%d"%i)


func _flip(i: int, adding: bool) -> void:
    var leaf: TextureRect = $Lamp/Leaf
    if _press:
        _press.kill()
    leaf.hide()
    if _prefs and _prefs.values.motion:
        return
    var target: Vector2 = $Lamp/Stack.position
    var source: Vector2 = rect(item(i)).get_center() - $Lamp.position - leaf.pivot_offset
    leaf.get_node("Fragment").texture = sample.specimens[i]
    leaf.position = source if adding else target
    leaf.scale = Vector2.ONE * (.57 if adding else .94)
    leaf.rotation = -.12 if adding else .0
    leaf.modulate.a = .93
    leaf.show()
    _press = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    _press.tween_property(leaf,"position",target if adding else source,stack_time)
    _press.tween_property(leaf,"scale",Vector2.ONE * (.94 if adding else .57),stack_time)
    _press.tween_property(leaf,"rotation",.0 if adding else -.12,stack_time)
    _press.tween_property(leaf,"modulate:a",0.,stack_time*.34).set_delay(stack_time*.66)
    _press.chain().tween_callback(leaf.hide)


func _refresh() -> void:
    var pin: int = study.parts[1]
    if _pinned>=0 and _pinned!=pin:
        for i in 6:
            if (pin ^ _pinned)==(1 << i):
                _flip(i, bool(pin & (1 << i)))
    _pinned = pin
    for i in 6:
        var card := item(i)
        card.get_node("Title").text = sample.labels[i]
        card.get_node("Tack").visible = bool(study.parts[1] & (1<<i))
        card.self_modulate = Color.WHITE if i==study.focus else Color("e3d7bb")


func _shape(at: Vector2, r: float, cut: int) -> PackedVector2Array:
    var points := PackedVector2Array()
    for index in 4:
        var ray := Vector2.UP.rotated(index*PI*.5)
        if index==cut:
            for turn in [-1,1]:
                points.append(at+ray.lerp(ray.rotated(turn*PI*.5),clipped_corner)*r)
        else:
            points.append(at+ray*r)
    return points


func _pair(at: Vector2, r: float, edge: int, tint: Color, lit: bool) -> void:
    for side in [-1,1]:
        var p := at+Vector2(side*r*1.4,0)
        var points := _shape(p,r,edge if side==1 else -1)
        if lit:
            ink.draw_colored_polygon(points,blue)
        points.append(points[0])
        ink.draw_polyline(points,tint,maxf(2,r*.10),true)


func _paint() -> void:
    var direction: int = study.parts[0]
    lamps($Raking,$Through,direction)
    var count: int = study.pins()
    var opaque := false
    var side_cut := false
    var uncut := false
    for i in 6:
        var area := rect(item(i))
        var p := area.get_center()+Vector2.UP*13
        if i==study.focus:
            focus_box(area.grow(-5),red,2.3)
        var raised: int = sample.marks[i]
        if study.parts[1] & (1<<i):
            opaque = opaque or raised==4
            side_cut = side_cut or raised==6
            uncut = uncut or raised==2
        if not direction:
            _pair(p,small_hole,-1,Color("a58b6b"),false)
        else:
            var cut := -1 if raised==2 else 1 if raised==6 else 0
            # Only the stack on the right is lit from behind.
            _pair(p,small_hole,cut,black if direction==1 else red,false)
    var place := rect($Lamp)
    var mid := place.get_center()
    for i in mini(count,3):
        var offset := Vector2(0,4.0*(2-i))
        ink.draw_rect(Rect2(place.position+offset,place.size).grow(-9),Color(black,.4),false,1.4,true)
    var frame := Rect2(mid-Vector2(87,49),Vector2(174,97))
    var clear := direction==2 and count>0 and not (opaque or side_cut or uncut)
    ink.draw_rect(frame,Color("284451") if clear else black)
    ink.draw_rect(frame,brass,false,2.0,true)
    for side in [-1,1]:
        bolt(mid+Vector2(side*96,0),4.0)
    var ray := Color("7ccecf").lerp(Color("edffff"),minf(count,3)/3.)
    if clear:
        glow(mid,54+10*minf(3,count)+impulse*16,Color(blue,.68))
        _pair(mid,large_hole,0,cream,true)
    elif count>0 and direction==2:
        if opaque:
            for i in 7:
                var a := mid+Vector2((i-3)*22,0)
                ink.draw_line(a+Vector2(-11,34),a+Vector2(11,-34),Color(cream,.24),3,true)
            _pair(mid,large_hole,0,Color(cream,.43),false)
        else:
            # Light leaks through a miscut pair, outlining exactly the extra or missing corner.
            var center := mid+Vector2.RIGHT*large_hole*1.4
            var reach := large_hole * clipped_corner
            _pair(mid,large_hole,0,cream,true)
            if side_cut:
                var tip := center+Vector2.RIGHT*large_hole
                _edge(tip,Vector2.LEFT,reach,black)
            if uncut:
                var tip := center+Vector2.UP*large_hole
                _edge(tip,Vector2.DOWN,reach,ray)
    else:
        _pair(mid,large_hole,0,Color(cream,.42),false)
    for i in 3:
        var p := mid+Vector2((i-1)*16,58)
        ink.draw_circle(p,4.1,red if i<count else Color(black,.5),true,-1,true)


func _edge(tip: Vector2, toward: Vector2, reach: float, fill: Color) -> void:
    var base := tip + toward*reach
    var corner := PackedVector2Array([base + toward.orthogonal()*reach,tip,base - toward.orthogonal()*reach])
    ink.draw_colored_polygon(corner,fill)
    corner.append(corner[0])
    ink.draw_polyline(corner,Color("ffac6b"),3,true)


func hit(at: Vector2) -> int:
    if over($Raking,at): return KEY_W
    if over($Through,at) or over($Lamp,at): return KEY_S
    for i in 6:
        if over(item(i),at):
            study.focus = i
            return KEY_F
    return KEY_NONE
