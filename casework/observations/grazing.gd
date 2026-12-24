@tool
extends "res://casework/observations/insert.gd"
## The pressure marks and the surface stamp come from separate layers of the ledger.
@export_range(3,10) var hatch_spacing := 6.0


func item(i: int) -> Control:
    return get_node("Record%d"%i)


func _lifted(i: int) -> bool:
    return bool(study.parts[1] & (1<<i))


func _refresh() -> void:
    var low: bool = study.parts[0]==1
    for i in 6:
        var copy: Label = item(i).get_node("Word")
        var revealed := _lifted(i)
        copy.text = sample.labels[i] if revealed else "맑음"
        copy.add_theme_color_override("font_color",black if revealed else red)
    var i: int = study.focus
    var visible_ink := _lifted(i) or low
    $Crop/PageNo.text = "%02d"%(i+1)
    $Crop/Word.text = sample.labels[i] if visible_ink else "맑음"
    $Crop/Word.add_theme_color_override("font_color",black if visible_ink else red)
    $Action.text = "인주 되놓기" if _lifted(i) else "인주 걷기"
    $Rim.text = "필압 확인" if low else "표면 확인"


func _paint() -> void:
    lamps($Raking,$Front,study.parts[0])
    var low: bool = study.parts[0]==1
    for i in 6:
        var area := rect(item(i))
        var mid := area.get_center()
        ink.draw_line(Vector2(area.position.x,area.end.y),area.end,Color(black,.48),1.0,true)
        if _lifted(i):
            var left := Vector2(area.end.x-24,mid.y)
            ink.draw_polyline(PackedVector2Array([left+Vector2(-8,0),left+Vector2(-1,7),left+Vector2(10,-7)]),red,3,true)
        else:
            var letter := rect(item(i).get_node("Word")).get_center()
            var stamp := Rect2(letter-Vector2(66,18),Vector2(132,36))
            ink.draw_rect(stamp,Color(red,.68),false,1.5,true)
            if low:
                # The darker impression has two uneven pen strokes under the stamp.
                var channels: int = sample.marks[i]
                for j in channels:
                    var p := stamp.position+Vector2(-16-j*hatch_spacing,13)
                    ink.draw_line(p+Vector2(5,-3),p+Vector2(0,14),cream,2.5,true)
                    ink.draw_line(p+Vector2(3,-3),p+Vector2(-2,14),black,1.7,true)
        if i==study.focus:
            focus_box(area.grow(-1),red,2.5)
    var at := rect(item(study.focus))
    var start := Vector2(at.end.x,at.get_center().y)
    var end := rect($Crop)
    ink.draw_line(start,Vector2(end.position.x,end.get_center().y),brass,2.3,true)
    bolt(start,3.8)
    if low and not _lifted(study.focus):
        var center_word := center("Crop/Word")
        for i in 5:
            var anchor := center_word+Vector2((i-2)*31,0)
            ink.draw_line(anchor+Vector2(-19,26),anchor+Vector2(19,-26),Color(red,.29),4.0,true)
    if impulse>0:
        var pos := at.position+Vector2(0,at.size.y*(1.0-impulse))
        ink.draw_line(pos,pos+Vector2(at.size.x,0),Color(cream,.58),3,true)
    ink.draw_rect(rect($Action),brass,false,2.1,true)


func hit(at: Vector2) -> int:
    if over($Front,at): return KEY_S
    if over($Raking,at): return KEY_W
    if over($Action,at) or over($Crop,at): return KEY_F
    for i in 6:
        if over(item(i),at):
            study.focus = i
            return KEY_F
    return KEY_NONE
