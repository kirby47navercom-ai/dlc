@tool
extends "res://casework/observations/insert.gd"
## FirstTime and SecondTime belong to the same Track 2 slip seen in chapters 2 and 7.
@export var times := PackedStringArray(["","","","","10:21",""])
@export var captions := PackedStringArray(["토비 진입","추격 접근","가방 탈취","태엽심 꺼냄","물가 이탈","빈손 남음"])
@export_range(1,5) var border := 3.0


func shot(i: int) -> TextureRect:
    return get_node("Shot%d"%i)


func line(i: int) -> Rect2:
    var row := "First" if i==0 else "Second"
    var left := rect($Waybill.get_node(row+"Time"))
    var right := rect($Waybill.get_node(row+"Seal"))
    return Rect2(left.position,Vector2(right.end.x-left.position.x,left.size.y))


func _refresh() -> void:
    var frame: int = study.parts[2]
    var pin: int = study.parts[1]
    for i in 6:
        var card := shot(i)
        card.get_node("Object").texture = sample.frames[i]
        card.get_node("Clip").visible = i==pin
        card.self_modulate = Color.WHITE if frame==i else Color("ccbe9f")
    $Play.text = "정지" if study.running else "재생"
    $Frame.text = "%02d"%(frame+1)
    $Description.text = captions[frame]
    $Readout.text = times[pin] if pin<6 and times[pin] else "–– : ––"
    $FirstPin.visible = study.slip()==0
    $SecondPin.visible = study.slip()==1


func _paint() -> void:
    var index: int = study.parts[2]
    var focus: int = study.focus
    for i in 6:
        var area := rect(shot(i))
        for x in 5:
            var hole := Vector2(area.position.x+(x+1)*area.size.x/6,area.end.y-10)
            ink.draw_rect(Rect2(hole,Vector2(5,4)),black)
        if index==i:
            focus_box(area.grow(-4),red if focus==study.FILM else black,border)
        if i==5:
            ink.draw_line(area.position+Vector2(16,57),area.end-Vector2(15,62),red,2.5,true)
    var mid := center("Readout")
    var locked: int = study.parts[1]
    if locked<6:
        var edge := rect(shot(locked))
        var bottom := Vector2(edge.get_center().x,edge.end.y)
        var elbow := Vector2(mid.x,bottom.y+3)
        ink.draw_polyline(PackedVector2Array([bottom,bottom+Vector2(0,3),elbow,elbow+Vector2(0,5)]),brass,2.2,true)
        bolt(bottom,3.7)
    ink.draw_rect(rect($Play).grow(-3),brass,false,1.5,true)
    ink.draw_rect(rect($Readout).grow(-4),brass if locked<6 else Color(cream,.44),false,1.5,true)
    if focus!=study.FILM:
        focus_box(line(0 if focus==study.FIRST else 1).grow(-2),red,2.4)
    if study.slip()>=0:
        var end := line(study.slip()).get_center()
        var x := rect($Slip).end.x
        var wire := PackedVector2Array([mid+Vector2(0,20),Vector2(x+14,mid.y+20),Vector2(x+14,end.y),Vector2(x-5,end.y)])
        ink.draw_polyline(wire,brass,2.4,true)
        bolt(wire[-1],4.2)
    if impulse>0:
        var lens := rect(shot(index)).grow(-7)
        var pos := lens.position+Vector2(lens.size.x*(1-impulse),0)
        ink.draw_line(pos,pos+Vector2(0,lens.size.y),Color(cream,.45),5.0,true)


func hit(at: Vector2) -> int:
    if over($Play,at): return KEY_R
    if over($Left,at) or over($Right,at):
        study.focus = study.FILM
        return KEY_A if over($Left,at) else KEY_D
    for i in 6:
        if over(shot(i),at):
            study.focus = study.FILM
            study.parts[2] = i
            return KEY_F
    for i in 2:
        if line(i).has_point(at) or over($FirstPin if i==0 else $SecondPin,at):
            study.focus = study.FIRST if i==0 else study.SECOND
            return KEY_F
    if over($Description,at) or over($Readout,at):
        study.focus = study.FILM
        return KEY_F
    return KEY_NONE
