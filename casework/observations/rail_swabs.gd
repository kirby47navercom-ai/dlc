@tool
extends "res://casework/observations/six_rubbings.gd"
## File marks have a slender lip under low light. Metal dust has glints with
## a white edge, so a monochrome image is sufficient to tell it from rust.
@export var rust := Color("b66e42")
@export var steel := Color("657884")


func _print_sample(i: int, area: Rect2) -> void:
    var pos:=area.get_center()
    var rake: bool=study.parts[0]==1
    var front: bool=study.parts[0]==2
    var scored: bool=sample.marks[i]&1!=0
    var fresh: bool=sample.marks[i]&2!=0
    var end:=area.size.x*.42
    for side in [-1,1]:
        var sleeper:=Rect2(pos+Vector2(side*end*.65-11,-35),Vector2(22,70))
        ink.draw_rect(sleeper,Color("805136"))
        for j in [6,14]: ink.draw_line(sleeper.position+Vector2(j,2),sleeper.end-Vector2(22-j,2),Color("b48a60"),1,true)
        for dy in [-29,29]: bolt(sleeper.get_center()+Vector2(0,dy),4)
    var rail:=Rect2(pos-Vector2(end+3,21),Vector2(end*2+6,42))
    ink.draw_rect(rail.grow(2),black)
    ink.draw_rect(rail,steel)
    ink.draw_rect(rail.grow_individual(0,-6,0,-5),Color("415864"))
    ink.draw_line(rail.position,rail.position+Vector2(rail.size.x,0),Color(cream,.7),2,true)
    for j in 3:
        var a:=pos+Vector2(-end+3+(j*13+i)%20,j*9-8)
        var b:=pos+Vector2(end-4-(4*i+7*j)%17,j*9-12)
        ink.draw_line(a,b,Color(cream,.2),1.4,true)
        if scored and rake:
            ink.draw_line(a,b,black,5,true)
            ink.draw_line(a+Vector2(0,3),b+Vector2(0,3),cream,2,true)
    if front:
        for j in 14:
            var at:=pos+Vector2(sin(j*7.3+i*.4)*end*.75,(17*j+i)%29-14)
            if fresh:
                ink.draw_line(at-Vector2(2,-1),at+Vector2(3,0),Color.WHITE,3,true)
                if j%4==0:
                    ink.draw_line(at+Vector2(0,-5),at+Vector2(0,5),Color.WHITE,1.8,true)
                    glow(at,15+impulse*7,blue)
            else: ink.draw_circle(at,2.5,rust,true,-1,true)
