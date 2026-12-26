@tool
extends RefCounted
## 수사 음향은 항상 같은 위치에 시각 눈금이 있다. 변화하는 것은 포인터뿐이다.


static func render(p,d:Dictionary) -> void:
    match d.kind:
        "wave":
            for k in 2:
                var y:=53.0+k*92.0
                var color:Color=p.TINT[k]
                p.word(0,y,125,d.series[k][0],color)
                p.line(Vector2(142,y),Vector2(790,y),p.STEAM,1.5)
                var trace:Array=d.series[k][1]
                if trace.is_empty():
                    p.word(170,y-18,570,"철판을 지나면 이 자리에 시험음이 찍힌다.",p.STEEL,20)
                    continue
                var pts:=PackedVector2Array()
                for j in trace.size():
                    pts.append(Vector2(142+648.0*j/(trace.size()-1),y-trace[j]*39.0))
                p.draw_polyline(pts,Color(color,.18),8.0,true)
                p.draw_polyline(pts,color,2.8,true)
                var head:=minf(p.hit*1.5,1.0) if p.hit<1.1 else fmod(p.t*.28,1.0)
                p.peg(pts[roundi(head*(pts.size()-1))],color,4)
        "strips":
            var x:=65.0
            for i in 4:
                var part:Array=d.segments[i]
                var w:float=69.0*part[3]
                var c:Color=p.GOLD if i==p.cursor else p.STEEL
                p.box(x+2,9,w-4,178,Color(c,.14 if i==p.cursor else .045))
                p.box(x+2,9,w-4,178,Color(c,.7 if i==p.cursor else .35),1.7)
                p.word(x+3,33,w-6,part[0],c,21)
                p.word(x+3,164,w-6,"%d분"%part[3],c,21)
                var points:=PackedVector2Array()
                for j in 51:
                    var f:=j/50.0
                    var y:=lerpf(146-12*part[1],146-12*part[2],f)
                    y+=sin(f*PI)*sin(f*PI*(part[1]+5))*13
                    points.append(Vector2(x+5+(w-10)*f,y))
                p.draw_polyline(points,c,2.6,true)
                p.peg(points[0],c,4)
                p.peg(points[-1],c,4)
                x+=w
            for at in [Vector2(53,74),Vector2(767,98)]:
                p.peg(at,p.CORAL)
                p.shine(at,p.CORAL)
        "ruler","graph":
            _graph(p,d)
        "correction":
            _correction(p,d)
        "voice":
            for i in 6:
                var x:=76+i*132
                var selected:bool=i==p.cursor
                if selected or d.mark&(1<<i):
                    p.box(x-61,7,122,188,Color(p.WATER,.13 if selected else .045))
                    p.box(x-61,7,122,188,p.GOLD if selected else p.STEAM,1.7)
                var high:float=d.beats[i]
                for j in range(-6,7):
                    var peak:=maxf(1.1,high*(1.6+absf(sin((j+1)*2.25))*4.7))
                    p.line(Vector2(x+j*8,76-peak),Vector2(x+j*8,76+peak),p.GOLD,3.4)
                var height:float=173-d.palms[i]*20.0
                p.line(Vector2(x-51,height),Vector2(x+51,height),p.WATER,3.0)
                if i<5:
                    p.line(Vector2(x+51,height),Vector2(x+81,173-d.palms[i+1]*20.0),p.WATER,2.0)
                p.word(x-30,29,60,"%02d"%(i+1),p.PAPER,19)
                if d.mark&(1<<i):
                    p.peg(Vector2(x+40,29),p.CORAL,7)
        "foot":
            for i in range(1,10):
                var x:=56.0+86.0*(i-1)
                p.word(x-30,180,60,str(i),p.STEEL,18)
                p.line(Vector2(x,17),Vector2(x,162),p.STEAM,1.4)
            for side in 2:
                var last:=Vector2.INF
                for i in 6:
                    if d.marks[i]!=side: continue
                    var measure:Array=d.data[i]
                    var loc:=Vector2(56+(measure[0]-1)*86,146-measure[1]*10.4)
                    var c:Color=p.TINT[side]
                    if last!=Vector2.INF: p.line(last,loc,c,2.7)
                    if i==p.cursor: p.shine(loc,c,17)
                    if side: p.box(loc.x-6,loc.y-6,12,12,c)
                    else: p.peg(loc,c,6)
                    p.word(loc.x-25,loc.y-20,50,str(measure[1]),c,17)
                    last=loc
        "blink":
            for i in 2:
                var y:=53.0+95*i
                p.word(10,y,128,"테이프 눈" if i else "맨눈",p.TINT[i])
                var trace:Array=d.test if i else d.normal
                var loc:=Vector2(191,y)
                var open:=.15+.85*(1.0-float(trace[int(p.t*4)%trace.size()])/7.0)
                for a in 2:
                    var curve:=PackedVector2Array()
                    for j in 33:
                        curve.append(loc+Vector2(2*j-32,sin(j*PI/32)*open*(24 if a else -24)))
                    p.draw_polyline(curve,p.TINT[i],2.3,true)
                p.peg(loc,p.TINT[i],open*12)
                for j in trace.size():
                    var x:=269.0+j*39
                    var peak:=maxf(2.0,float(trace[j])*4.8)
                    p.box(x-5,y-peak,10,peak*2,p.TINT[i])
                    if j==int(p.t*4)%trace.size():
                        p.box(x-14,y-40,28,80,p.STEAM,1.7)
        "soil":
            for j in 8:
                p.word(9,27+20*j,30,str(j),p.STEEL,17)
                p.line(Vector2(52,27+20*j),Vector2(766,27+20*j),p.STEAM,1.3)
            var points:=PackedVector2Array()
            for i in d.surface.size():
                var y:float=27.0+d.surface[i]*20
                p.box(57+i*49,y,48,189-y,Color("966446a0"))
                points.append(Vector2(81+i*49,y))
            p.draw_polyline(points,p.CORAL,2.8,true)
            for i in 2:
                var x:float=81+49*(4+7*i)
                var loc:=Vector2(x,27+20*d.measure[i])
                p.line(Vector2(x,7),loc,p.TINT[i],6)
                p.peg(loc,p.TINT[i])
                if p.cursor==i:p.shine(loc)
            var shift:=Vector2(91 if d.measure[2] else -91,0)
            p.link(Vector2(442,80)-shift*.4,Vector2(442,80)+shift*.4,p.PAPER)
            for i in 5:
                p.line(Vector2(670+9*i,27),Vector2(679+9*i,7+abs(i-2)*5),p.CORAL,3)
        "wavefront":
            for j in 2:
                var at:=Vector2(211+j*400,98)
                var age:int=4-j
                var c:Color=p.TINT[j]
                if p.cursor==j: p.shine(at,c,96)
                p.peg(at,c,5)
                for n in range(1,age+1):
                    p.draw_arc(at,n*20.0,0,TAU,72,Color(c,.42),2.0,true)
                var delta:float=age-d.time[j]
                if delta==0:
                    p.shine(at,c,12)
                else:
                    p.draw_arc(at,absf(delta)*20+1.8*sin(p.t*2),0,TAU,72,p.CORAL if delta<0 else c,3.0,true)
                p.word(at.x-182,98,78,"부츠" if j==0 else "구두",c,22)
                if d.time[2]==j:p.word(at.x+93,98,70,"먼저",p.GOLD,21,p.Note)


## An uncut recording above a sheet of type. Both read the exact strings
## used for the proof so the enlarged line and the pin list always agree.
static func _correction(p,d:Dictionary) -> void:
    const SHEET:=Color("f4e6c4")
    const INK:=Color("402822")
    const RULE:=Color("b46e51")
    var edge:float=p.correction_margin
    p.line(Vector2(26,29),Vector2(794,29),p.STEEL,2.0)
    for i:int in d.voice.size():
        var x:=75.0+134.0*i
        var selected:bool=i==p.cursor
        var pin:bool=bool(d.mark & (1<<i))
        var tint:Color=p.CORAL if pin else p.GOLD if selected else p.STEEL
        p.box(x-45,7,90,43,p.DARK)
        p.box(x-45,7,90,43,tint,2.2 if selected else 1.0)
        p.peg(Vector2(x-26,29),tint,7 if pin else 4,pin)
        p.word(x-13,28,47,"%02d"%(i+1),tint,22,p.Note)
        if selected:
            p.box(x-45,51,90,4,tint)
        if pin:
            p.line(Vector2(x-26,34),Vector2(x-21,45),tint,2.0)
    p.box(20,63,780,60,Color(p.WATER,.12))
    p.box(20,63,780,60,p.WATER,1.4)
    p.box(20,133,780,60,SHEET)
    for x in [29,791]:
        for y in [142,156,170,184]:
            p.draw_circle(Vector2(x,y),3.4,p.DARK,true,-1.0,true)
    p.line(Vector2(edge,68),Vector2(edge,118),p.WATER,1.4)
    p.line(Vector2(edge,138),Vector2(edge,188),RULE,1.4)
    p.word(37,93,edge-52,"낭독",p.WATER,24)
    p.word(37,163,edge-52,"인쇄본",INK,24)
    p.word(edge+8,93,763-edge,d.voice[p.cursor],p.WHITE,29,p.Serif)
    p.word(edge+8,163,763-edge,d["print"][p.cursor],INK,29,p.Serif)
    # Six evenly spaced chimes run across all six phrases without a splice.
    p.word(16,226,125,"종소리",p.STEEL,21)
    var rhythm:=PackedVector2Array()
    for n in 6:
        for k in 26:
            var x:=145.0+73*n+2.8*k
            var amplitude:=17.0*(1.0-k/26.0)
            rhythm.append(Vector2(x,226.0+sin(k*PI/2.0)*amplitude))
    p.draw_polyline(rhythm,p.WATER,2.1,true)
    p.word(600,226,206,d.footer,p.STEEL,22)


static func _graph(p,d:Dictionary) -> void:
    var rows:int=d.tracks.size()
    var total:int=d.tracks[0][1].size()
    var dx:=662.0/total
    for i in total:
        p.word(136+dx*i,181,dx,str(i+1),p.STEEL,17)
    for j in rows:
        var track:Array=d.tracks[j][1]
        var c:Color=p.TINT[j]
        var base:=162.0-(rows-j-1)*79
        var h:=127.0 if rows==1 else 62.0
        p.word(0,base-h*.48,122,d.tracks[j][0],c,21)
        p.line(Vector2(136,base),Vector2(798,base),p.STEAM,2.0)
        var points:=PackedVector2Array()
        for i in total:
            var x:=136+dx*(i+.5)
            var high:float=h*float(track[i])/d.range
            points.append(Vector2(x,base-high))
            if high>0:
                p.box(x-dx*.23,base-high,dx*.46,high,Color(c,.4))
                p.peg(points[-1],c,3.5)
        p.draw_polyline(points,c,1.9,true)
        if d.kind=="ruler":
            var count:float=d.marks[2]+1
            var x:float=136+dx*d.marks[j]
            var w:=minf(798-x,dx*count)
            var target:Color=p.PAPER if p.cursor in [j,2] else p.STEAM
            p.box(x,base-h-6,w,h+9,Color(target,.1))
            p.box(x,base-h-6,w,h+9,target,2.0)
    if d.kind=="graph" and d.has("marks"):
        for i in d.marks.size():
            var x:float=136+dx*(d.marks[i]+.5)
            p.line(Vector2(x,25),Vector2(x,161),p.TINT[i],3.0)
            p.word(x-17,15,34,["종","Ⅰ","Ⅱ"][i],p.TINT[i],18)
            if i==p.cursor:p.shine(Vector2(x,15),p.TINT[i],14)
