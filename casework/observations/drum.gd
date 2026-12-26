@tool
extends "res://casework/observations/insert.gd"
## The proof stays on the table while the cylinder is jogged or played.
@export var stages := PackedStringArray(["인주 묻음","급지","원본 인쇄","덧인쇄","압착","배출"])
@export var original := PackedStringArray(["배달부","생존","수로로 탈출"])
@export var altered := PackedStringArray(["신원 미상","사고사","단순 사고 종결"])
@export_range(62,86) var radius := 77.0
@export_range(0.2,0.8,0.05) var slow_rate := 0.4
var _proof := -1
var _head := -1
var _turn := 0.0
var _press := false
@onready var _stamp: Vector2 = $Clamp/Stamp.position
@onready var _paper: Vector2 = $Proof.position


func _refresh() -> void:
    var step: int = study.parts[2]
    var top: int = study.parts[0]
    var bottom: int = study.parts[1]
    _turn = 0.0 if _head<0 else wrapf(_head-step,-3,3)
    _head = step
    _press = _proof>=0 and _proof!=top
    _proof = top
    $Feed.text = stages[step]
    $Play.text = "정지" if study.running else "재생"
    $Speed.text = "느리게" if study.focus else "보통"
    $Proof/Serial.text = "시쇄 대기" if top==6 or top!=bottom else "시쇄    %02d" % (top+1)
    for i in 3:
        var row: Label = $Proof.get_node("Sort%d"%i)
        var text := ""
        if top==bottom and top<6:
            if top==2 or (top==1 and i==0) or (top==3 and i<2):
                text = original[i]
            elif top>=4:
                text = altered[i]
        row.text = text
        row.add_theme_color_override("font_color",red if top>=4 else black)


func animate(stroke: float) -> void:
    super(stroke)
    if not is_node_ready(): return
    var strike := sin(PI*impulse) if _press else 0.0
    $Clamp/Stamp.position = _stamp+Vector2(0,8*strike)
    $Proof.position = _paper+Vector2(0,4*strike)


func moment(i: float) -> Vector2:
    return center("Wheel")+Vector2.UP.rotated(i*TAU/6)*radius


func _paint() -> void:
    var pivot := center("Wheel")
    for i in 6:
        var pos := moment(i)
        ink.draw_line(pivot,pos,Color(brass,.58),3.0,true)
        ink.draw_circle(pos,24,Color("0d2636"),true,-1,true)
        ink.draw_circle(pos,22,brass if i==_head else Color("c69b60"),i==_head,-1.0 if i==_head else 2.2,true)
        caption("%02d"%(i+1),pos,39,21,black if i==_head else cream,note)
    var needle := moment(_head+_turn*impulse*impulse)
    var shaft := (needle-pivot).normalized()
    ink.draw_line(pivot,needle-shaft*25,cream,5.0,true)
    ink.draw_circle(pivot,34,black,true,-1,true)
    ink.draw_circle(pivot,32,brass,false,2.0,true)
    if sample.frames[_head]:
        var source: Texture2D = sample.frames[_head]
        var scale_fit := 46.0/maxf(source.get_width(),source.get_height())
        var extent := source.get_size()*scale_fit
        ink.draw_texture_rect(source,Rect2(pivot-extent*.5,extent),false)
    else:
        bolt(pivot,14)
    for button in [$Play,$Speed]:
        ink.draw_rect(rect(button).grow(-4),brass,false,1.6,true)
    for i in 3:
        var row: Label = $Proof.get_node("Sort%d"%i)
        var area := rect(row)
        ink.draw_rect(area,Color(black,.35),false,1.5,true)
        if _proof>=3 and _proof<6 and study.parts[1]==_proof and (i==2 or _proof>=4):
            ink.draw_rect(area.grow(-3),Color(red,.75),false,1.4,true)
        if row.text.is_empty():
            var point := area.get_center()
            for x in 4:
                var left := point+Vector2(x*28-53,1)
                ink.draw_line(left,left+Vector2(21,0),Color(black,.38),2.2,true)
    focus_box(rect($Clamp).grow(-6),red,2.1)


func hit(at: Vector2) -> int:
    if over($Play,at): return KEY_R
    if over($Speed,at): return KEY_W if study.focus else KEY_S
    if over($Clamp,at) or over($Proof,at): return KEY_F
    if over($Prev,at): return KEY_A
    if over($Next,at): return KEY_D
    for i in 6:
        if at.distance_to(moment(i))<=29:
            study.seek(i)
            break
    return KEY_NONE
