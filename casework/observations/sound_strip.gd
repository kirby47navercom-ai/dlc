@tool
extends "res://casework/observations/insert.gd"
## Two separate paper recordings. Pinning a waveform is a single action,
## including when the player stops the moving playhead with a click.
@export var bell: Texture2D
@export_range(10,24) var amplitude:=15.0
@export_range(44,74) var icon_size:=50.0


func strip(row: int) -> Rect2:
    return rect(get_node("Strip%d"%row))


func column(row: int, frame: int) -> Rect2:
    var track:=strip(row)
    var w:=track.size.x/6.0
    return Rect2(track.position+Vector2(w*frame,0),Vector2(w,track.size.y))


func _refresh() -> void:
    for row in 2:
        var pin: TextureRect=get_node("Pin%d"%row)
        pin.visible=study.parts[row]!=6
        if pin.visible:
            pin.position=column(row,study.parts[row]).position+Vector2(-2,-7)


func hit(at: Vector2) -> int:
    if over($Play,at): return KEY_R
    for row in 2:
        var pin: TextureRect=get_node("Pin%d"%row)
        var part: int=study.parts[row] if over(pin,at) else -1
        if part<0 and strip(row).has_point(at):
            part=clampi(floori(6.0*(at.x-strip(row).position.x)/strip(row).size.x),0,5)
        if part>=0:
            study.pin_sound(row,part)
            return KEY_NONE
    return KEY_NONE


func _level(row: int, i: int, phase: float) -> float:
    # A cut leaves a vertical edge midway through a cell. Silence has a
    # continuous baseline. The bell starts from silence and decays into it.
    if row==0:
        match i:
            0: return .96-.56*phase
            1: return .28+.6*pow(absf(sin(phase*PI*2)),4)
            2: return .48+.42*absf(sin(phase*7))
            3: return .86 if phase<.56 else 0.0
    elif i==2:
        return 0.0 if phase<.26 else 1.0-(phase-.26)*.38
    elif i==3: return .72-.34*phase
    elif i==4: return .38*(1-phase)
    return 0.0


func _paint() -> void:
    var control:=rect($Play)
    focus_box(control,Color(brass,.82),1.6)
    var mark:=control.get_center()-Vector2(67,0)
    if study.running:
        for dx in [-6,4]: ink.draw_rect(Rect2(mark+Vector2(dx,-8),Vector2(4,16)),cream)
    else:
        ink.draw_colored_polygon(PackedVector2Array([mark+Vector2(-6,-9),mark+Vector2(8,0),mark+Vector2(-6,9)]),brass)
    caption("정지" if study.running else "재생",control.get_center()+Vector2(13,0),133,21,cream,note)
    for row in 2:
        var track:=strip(row)
        var active: bool=study.focus==row
        var accent:=brass if active else blue
        caption(sample.labels[row],track.position+Vector2(95,-21),186,23,accent,note)
        if active:
            ink.draw_line(track.position+Vector2(7,-5),track.position+Vector2(177,-5),accent,2.0,true)
        for i in 6:
            var area:=column(row,i)
            var selected: bool=active and i==study.parts[2]
            var pinned: bool=study.parts[row]==i
            var mid:=area.get_center()
            var tint:=black if selected else cream
            var surface:=area.grow(-1)
            ink.draw_rect(surface,cream if selected else Color("294251"))
            if selected or pinned: focus_box(surface,accent,2.2)
            var icon: Texture2D = sample.frames[i] if row==0 else bell
            var center_icon:=mid-Vector2(0,28)
            if (i<4 if row==0 else i in [2,3,4]):
                var fit:=icon.get_size()*(icon_size/maxf(icon.get_width(),icon.get_height()))
                ink.draw_texture_rect(icon,Rect2(center_icon-fit*.5,fit),false)
            else:
                for j in [-1,0,1]:
                    ink.draw_circle(center_icon+Vector2(j*12,0),2.3,Color(tint,.58),true,-1,true)
            var along:=area.position+Vector2(0,area.size.y*.58)
            var wave:=red if selected else blue
            ink.draw_line(along,along+Vector2(area.size.x,0),wave,1.6,true)
            for tick in 24:
                var t:=tick/24.0
                var size_y:=amplitude*_level(row,i,t)*(.69+.31*absf(sin(51*t+i)))
                if size_y>1.0:
                    var x:=along+Vector2(t*area.size.x+1,0)
                    ink.draw_line(x-Vector2(0,size_y),x+Vector2(0,size_y),wave,2,true)
            caption(sample.labels[2+row*6+i],mid+Vector2(0,39),area.size.x-6,18,tint)
            if pinned:
                var pin: TextureRect=get_node("Pin%d"%row)
                ink.draw_texture_rect(pin.texture,rect(pin),false)
