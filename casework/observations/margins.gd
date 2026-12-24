@tool
extends "res://casework/observations/insert.gd"
## A raised mark can have the right outline yet still block the lamp.
@export_range(12,24) var small_hole := 18.0
@export_range(18,38) var large_hole := 30.0
@export_range(.25,.65) var clipped_corner := .42


func item(i: int) -> TextureRect:
    return get_node("Item%d"%i)


func _refresh() -> void:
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
    var clear := direction==2 and count>0
    for i in 6:
        var area := rect(item(i))
        var p := area.get_center()+Vector2.UP*13
        if i==study.focus:
            focus_box(area.grow(-5),red,2.3)
        var raised: int = sample.marks[i]
        var passes := raised==5
        if (study.parts[1] & (1<<i)) and not passes: clear = false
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
    ink.draw_rect(frame,Color("284451") if clear else black)
    ink.draw_rect(frame,brass,false,2.0,true)
    for side in [-1,1]:
        bolt(mid+Vector2(side*96,0),4.0)
    if clear:
        glow(mid,91+impulse*16,Color(blue,.68))
        _pair(mid,large_hole,0,cream,true)
    elif count>0 and direction==2:
        for i in 7:
            var a := mid+Vector2((i-3)*22,0)
            ink.draw_line(a+Vector2(-11,34),a+Vector2(11,-34),Color(cream,.24),3,true)
        _pair(mid,large_hole,0,Color(cream,.43),false)
    else:
        _pair(mid,large_hole,0,Color(cream,.42),false)
    for i in 3:
        var p := mid+Vector2((i-1)*16,58)
        ink.draw_circle(p,4.1,red if i<count else Color(black,.5),true,-1,true)


func hit(at: Vector2) -> int:
    if over($Raking,at): return KEY_W
    if over($Through,at) or over($Lamp,at): return KEY_S
    for i in 6:
        if over(item(i),at):
            study.focus = i
            return KEY_F
    return KEY_NONE
