@tool
extends RefCounted
## 기어, 압흔과 배선. 위치와 자국은 모두 실험 모델의 현재 값에서 읽는다.
const WIRE_EXITS := ["외벽","전등","벨트"]


static func render(p,d:Dictionary) -> void:
    match d.kind:
        "rail":
            for i in 3:
                var x:=27+i*257.0
                for j in 2:
                    var picked:bool=d.actual[i]==j
                    var c:Color=p.GOLD if picked else p.STEAM
                    var y:=49.0+106*j
                    var pts:=PackedVector2Array([Vector2(x,102),Vector2(x+65,y),Vector2(x+190,y),Vector2(x+257,102)])
                    for h in [-5,5]:
                        var rail:=PackedVector2Array()
                        for a in pts:rail.append(a+Vector2(0,h))
                        p.draw_polyline(rail,c,2.4,true)
                    for n in d.choices[i][j]:
                        var at:float=x+127+13*(n-(d.choices[i][j]-1)*.5)
                        p.line(Vector2(at,y-13),Vector2(at,y+13),c,4)
                    p.word(x+61,y+(27 if j else -27),136,"%d칸"%d.choices[i][j],p.WHITE if picked else p.STEEL,19)
                    if picked:
                        var along:=minf(p.hit*1.62,1.0) if p.hit<.7 else fmod(p.t*.6,1.0)
                        p.peg(pts[1].lerp(pts[2],along),p.WATER,5)
                p.peg(Vector2(x,102),p.GOLD)
                if i==p.cursor:p.shine(Vector2(x,102))
            p.peg(Vector2(798,102))
        "water":
            for i in 3:
                var at:=Vector2(129+278*i,186)
                var w:=64.0 if i else 95.0
                var rim:float=at.y-20*d.capacity[i]-8
                var volume:float=d.levels[i]*20
                var c:Color=p.GOLD if i==p.cursor else p.STEEL
                if i==d.from:c=p.CORAL
                p.box(at.x-w,at.y-volume,w*2,volume,Color("62c7e06b"))
                if volume>0:
                    var surface:=PackedVector2Array()
                    for k in 41:
                        surface.append(Vector2(at.x-w+w*k/20.0,at.y-volume+sin(p.t*2.6+.28*k)*1.6))
                    p.draw_polyline(surface,p.WATER,2.5,true)
                    for k in 8:
                        var f:=fmod(.48*k+p.t*.43,1.0)
                        p.draw_circle(Vector2(at.x+sin(k*19.0)*(w-13),at.y-f*volume),2.0,Color(p.WATER,1.0-f))
                var path:=PackedVector2Array([Vector2(at.x-w,rim),at-Vector2(w,0),at+Vector2(w,0),Vector2(at.x+w,rim)])
                p.draw_polyline(path,c,3.5,true)
                if i==0:
                    for j in range(1,9):
                        p.line(Vector2(at.x-w,186-20*j),Vector2(at.x-w+18,186-20*j),c,1.8)
                p.word(at.x-55,at.y-25,110,"%d / %d"%[d.levels[i],d.capacity[i]],p.PAPER,23,p.Serif)
                if d.from==i:p.word(at.x-62,37,124,"붓는 쪽",p.CORAL,23,p.Note)
                if p.cursor==i:p.shine(Vector2(at.x+w,rim),p.GOLD)
            if d.from>=0 and p.cursor!=d.from:
                p.link(Vector2(129+278*d.from,63),Vector2(129+278*p.cursor,63),p.CORAL)
        "layers":
            for i in 4:
                var offset:=Vector2(115+i*28,150-i*40)
                var c:Color=p.TINT[d.stack[i]]
                var plate:=PackedVector2Array([offset,offset+Vector2(93,-17),offset+Vector2(362,-17),offset+Vector2(269,0)])
                p.draw_colored_polygon(plate,Color(c,.65 if i==p.cursor else .34))
                p.box(offset.x,offset.y,269,14,Color(c,.32))
                p.line(offset,offset+Vector2(269,0),c,2.1)
                p.word(4,offset.y,102,str(i+1)+"층",p.GOLD if i==p.cursor else p.STEEL,20)
                p.word(546,offset.y,251,d["keys"][d.stack[i]],c,22)
                if p.cursor==i:p.shine(offset,c)
        "seam":
            for j in 2:
                var y:=19.0+94*j
                var tint:Color=p.TINT[j]
                p.word(1,y+38,136,d.tracks[j][0],tint)
                if d.opened[j]:
                    p.box(140,y,649,74,Color(tint,.09))
                    for i in 12:
                        var depth:float=d.tracks[j][1][i]*12
                        var x:=143+54*i
                        p.box(x,y+depth,52,72-depth,Color(tint,.58))
                        p.line(Vector2(x,y+depth),Vector2(x+52,y+depth),tint,2.5)
                else:
                    for i in 28:
                        p.box(143+23*i,y,22,71+sin(p.t+i)*2,Color(tint,.24+sin(i*.46)*.1))
                    p.word(170,y+35,570,"앞막",p.PAPER,23)
        "glass":
            for j in 2:
                var y:=49.0+99*j
                p.word(4,y,128,"큰 거울" if j==0 else "작은 거울",p.TINT[j])
                for i in 9:
                    var at:=Vector2(174+i*73,y)
                    p.box(at.x-34,y-39,67,78,Color(p.STEEL,.075))
                    if i==d.targets[j]:
                        p.ring(at,19.0,p.TINT[j],12)
                    if i==d.offsets[j]:
                        var source:=Vector2(135,y+39)
                        p.line(source,at,Color(p.WATER,.77),2.2)
                        p.draw_circle(at,8,p.WHITE)
                        if j==p.cursor:p.shine(at)
                var hand:=Vector2(271.0+sin(p.t*(2.7-j))*(60 if j else -29),y+6*cos(p.t*3.6+j))
                p.peg(hand,p.CORAL)
                if d.offsets[j]!=d.targets[j]:
                    p.peg(Vector2(860-hand.x,y),Color(p.CORAL,.59),6.0,false)
        "rings":
            var center:=Vector2(410,101)
            for i in 4:
                var radius:=91-i*19.0
                var c:Color=p.TINT[i]
                p.draw_arc(center,radius,0,TAU,90,Color(c,.32),12.0,true)
                for h in 12:
                    var axis:=Vector2.UP.rotated(TAU*h/12.0)
                    var pos:=center+axis*radius
                    if h==d.stops[i]:
                        p.peg(pos,c,6)
                        if p.cursor==i:p.shine(pos,c,10)
                    else:p.draw_circle(pos,1.9,c)
                p.word(33 if i<2 else 557,65+74*(i%2),223,["하역장","중앙역","주조소","온실"][i],c,25,p.Serif)
            p.line(center,Vector2(410,3),p.WHITE,1.6)
            p.peg(center)
        "punch":
            var center:=Vector2(410,102)
            p.ring(center,91,p.GOLD,48)
            var diamond:=PackedVector2Array()
            for i in 5:
                diamond.append(center+Vector2.UP.rotated(i*PI/2)*65.0)
            p.draw_polyline(diamond,p.PAPER,5.5,true)
            var ray:=Vector2.UP.rotated(TAU*d.angle/12.0)
            var light:=center+ray*92
            var focus:Vector2=center+ray*(77-d.focus*9)
            p.line(light,focus,p.GOLD,11.0)
            p.shine(focus,p.GOLD)
            p.peg(light)
            for side in 2:
                var seen:bool=bool(d.found&(1<<side)) or (d.angle==(9 if side==0 else 3) and d.focus==2)
                var x:=135+550*side
                p.word(x-121,50,242,"왼쪽 절단면" if side==0 else "오른쪽 절단면",p.STEEL,21)
                for j in 5:
                    p.line(Vector2(x-65,83+j*12),Vector2(x+65,85+j*12),p.PAPER,3)
                    if seen:p.line(Vector2(x-24,84+j*12),Vector2(x+29-j*4,84+j*12),p.CORAL,8)
                if seen:p.word(x-98,167,196,"잉크가 스민 결",p.CORAL)
        "wire":
            var labels_x:float=818-p.wire_label_width
            var pitch:float=(labels_x-22-51)/5
            for i in 5:
                for j in 3:
                    var x:=51+pitch*i
                    var a:=Vector2(x,34+67*j)
                    var b:=Vector2(x+pitch,34+67*d.leads[i][j])
                    var c:Color=p.WATER if i==0 and j==1 else p.STEEL
                    p.line(a,b,p.DARK,10.0)
                    p.line(a,b,c,3.5)
                    p.peg(a,c,4)
            p.shine(Vector2(51,101),p.WATER,15)
            for i in 5:
                var at:=Vector2(51+pitch*(i+1),34+67*d.pins[i])
                p.peg(at,p.GOLD,7)
                if i==p.cursor:p.shine(at)
            for j in WIRE_EXITS.size():
                p.word(labels_x,34+j*67,p.wire_label_width,WIRE_EXITS[j],p.STEEL,20)
        "impact":
            var offset:=sin(PI*clampf(p.hit/.43,0,1))*48
            for i in 2:
                var x:=105+i*369
                var c:Color=p.TINT[i] if i==d.power[0] else p.STEEL
                var top:float=14+offset*int(i==d.power[0])*d.power[1]
                p.box(x,top,242,44,Color(c,.5))
                p.box(x+8,117,226,69,Color("f0d2a4e8"))
                for k in 4:p.line(Vector2(x+24,130+12*k),Vector2(x+206,130+12*k),Color("805b38"),1.7)
                p.word(x,top+20,242,["부고판","정정판"][i],p.PAPER)
                if d.inks&(1<<i):
                    p.box(x+81,121,93,60,Color("ad3625c0"))
                    p.word(x+81,151,93,"덧판",p.PAPER,21,p.Serif)
                if d.power[2]:p.link(Vector2(x-60,111),Vector2(x,top+23),p.CORAL)
