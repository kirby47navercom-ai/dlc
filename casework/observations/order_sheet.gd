@tool
extends "res://casework/observations/six_rubbings.gd"
## Either scrap may go down first. A half impression by itself approves nothing.
@export var scorch := Color("5f3727")
@export var fibre := Color("cba273")


func _refresh() -> void:
    super()
    $Sheet.self_modulate.a=1 if study.parts[2] else .63


func _paint() -> void:
    lamps($Raking,$Front,study.parts[0])
    for side in 2:
        var control:=rect($Raking if side==0 else $Front)
        var seen: bool=study.parts[2]&(1<<side)!=0
        var paper:=brass if seen else cream
        ink.draw_rect(control,black)
        focus_box(control,paper,1.9)
        caption(raking_title if side==0 else front_title,control.get_center(),158,19,paper,note)
        if seen: bolt(control.position+Vector2(14,21))
    var area:=rect($Sheet)
    var left:=area.position+Vector2(20,31)
    var right:=area.end-Vector2(20,31)
    var tone:=Color(scorch,.82)
    for region in [Vector2(left.x,left.y),Vector2(right.x,right.y)]:
        var sign:=1 if region.x==left.x else -1
        for n in 18:
            var grain: Vector2=region+Vector2(sin(n)*8+n*.7,n*3.6)*sign
            ink.draw_circle(grain,8+5*cos(n),Color(scorch,.36),true,-1,true)
    for i in 6:
        var cell:=rect(item(i))
        var mid:=cell.get_center()
        var ring:=mid-Vector2(0,17)
        var picked: bool=study.parts[1]&(1<<i)!=0
        if picked: ink.draw_rect(cell,Color(red,.12))
        if study.focus==i: focus_box(cell,red,2.5)
        else: ink.draw_rect(cell,tone,false,1.4,true)
        var halves: int=sample.marks[i]&study.parts[2]
        for j in 2:
            var start:=PI*.5+PI*j
            if halves&(1<<j):
                ink.draw_arc(ring,22,start,start+PI,24,red,3.7,true)
                ink.draw_arc(ring,15,start,start+PI,24,red,1.6,true)
                for k in 3:
                    var path:=Vector2.RIGHT.rotated(start+(k+1)*PI*.25)
                    ink.draw_line(ring+path*12,ring+path*17,red,2.8,true)
            elif study.parts[2]&(1<<j):
                var side:=2*j-1
                for t in 4:
                    ink.draw_line(ring+Vector2(4*side,-14+7*t),ring+Vector2(side*23,-7+7*t),Color(scorch,.64),2,true)
        if halves==3:
            var diamond:=PackedVector2Array([Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT])
            for k in 4: diamond[k]=ring+diamond[k]*8
            ink.draw_colored_polygon(diamond,red)
        caption(sample.labels[i],mid+Vector2(0,27),cell.size.x-13,19,black)
    if study.parts[2]==3:
        caption("의회 검열국 회수원",Vector2(294,326),253,16,red,note)
