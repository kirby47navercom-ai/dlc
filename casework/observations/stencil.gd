@tool
extends "res://casework/observations/insert.gd"
## The original impressions and our trial print share the row baselines.
## Repositioning either the paper or the mask requires a fresh impression.
var _last_shift := -1
var _travel := 0.0
var _last_print := false
var _fresh := false
@onready var _stamp: Vector2 = $Handle/Stamp.position


func _refresh() -> void:
    var adjustment: int = study.parts[1]
    _travel = 0.0 if _last_shift<0 else float(_last_shift-adjustment)
    _last_shift = adjustment
    _fresh = study.parts[2]==1 and not _last_print
    _last_print = bool(study.parts[2])
    var marks: int = study.mask_print() if _last_print else 0
    for i in 6:
        var original: Label = $Before.get_node("Row%d"%i)
        var trial: Label = $After.get_node("Row%d"%i)
        original.text = sample.labels[i]
        var stamped := bool(marks & (1<<i))
        trial.text = "맑음" if stamped else original.text
        trial.add_theme_color_override("font_color",red if stamped else black)


func animate(stroke: float) -> void:
    super(stroke)
    if is_node_ready():
        var shift := 7.0*sin(PI*impulse) if _fresh else 0.0
        $Handle/Stamp.position = _stamp+Vector2(0,shift)


func _paint() -> void:
    var sel: int = study.parts[0]
    for i in 2:
        var button := rect($First if i==0 else $Second)
        if i==sel:
            focus_box(button,brass,2)
        else:
            ink.draw_rect(button,Color(cream,.46),false,1.4,true)
    var top := center("Before/Row0").y
    var stride := center("Before/Row1").y-top
    var bar := rect($Plate)
    var shift: float = study.parts[1]-1+_travel*impulse*impulse
    var actual: int = study.mask_print() if _last_print else 0
    ink.draw_rect(bar.grow_individual(4,20,4,20),black)
    for i in 6:
        var index := 1<<i
        var src := rect($Before.get_node("Row%d"%i))
        var dst := rect($After.get_node("Row%d"%i))
        var pos := src.get_center()
        if i:
            for frame in [src,dst]:
                ink.draw_line(frame.position,frame.position+Vector2(frame.size.x,0),Color(black,.26),1.4,true)
        if sample.marks[2] & index:
            ink.draw_rect(src.grow(-4),red,false,1.6,true)
            ink.draw_rect(src.grow(-7),Color(red,.6),false,1.1,true)
        if actual & index:
            ink.draw_rect(dst.grow(-4),red,false,1.6,true)
            ink.draw_rect(dst.grow(-7),Color(red,.6),false,1.1,true)
        var aperture := Vector2(bar.get_center().x,top+stride*(i+shift))
        if aperture.y<74 or aperture.y>304: continue
        var slot := Rect2(aperture-Vector2(bar.size.x/2,16),Vector2(bar.size.x,32))
        ink.draw_rect(slot,Color("c09961"))
        ink.draw_rect(slot.grow(-2),Color("f7d498"),false,1.4,true)
        var hole := slot.grow(-6)
        if sample.marks[sel] & index:
            ink.draw_rect(hole,black)
            ink.draw_line(aperture-Vector2(12,0),aperture+Vector2(12,0),cream,2.4,true)
        else:
            bolt(aperture,4.2)
        if _last_print and (actual^sample.marks[2]) & index:
            var mark := Vector2(dst.position.x-17,pos.y)
            ink.draw_line(mark-Vector2(6,6),mark+Vector2(6,6),brass,2.5,true)
            ink.draw_line(mark-Vector2(-6,6),mark+Vector2(-6,6),brass,2.5,true)
    focus_box(rect($Handle).grow(-4),red,1.6)


func hit(at: Vector2) -> int:
    if over($First,at): return KEY_A if study.parts[0]!=0 else KEY_NONE
    if over($Second,at): return KEY_D if study.parts[0]!=1 else KEY_NONE
    if over($Up,at): return KEY_W
    if over($Down,at): return KEY_S
    if over($Plate,at): return KEY_W if at.y<center("Plate").y else KEY_S
    if over($Handle,at) or over($After,at): return KEY_F
    return KEY_NONE
