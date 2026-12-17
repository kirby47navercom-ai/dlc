@tool
extends RefCounted
const OWL=preload("res://art/inquiry/post.tres")
const WATCH=preload("res://art/city/watch.tres")
const LETTER=preload("res://art/inquiry/bundle.tres")
const PEN=preload("res://art/city/paper.tres")
const TEA=preload("res://art/city/diary.tres")


static func render(p,d:Dictionary) -> void:
    match d.kind:
        "type":
            # Keep the six columns aligned and leave the diamonds in the right margin.
            var width:float=p.proof_cell_width
            var pitch:float=(746.0-width)/5
            for i in 18:
                var x:=8.0+(i%6)*pitch
                var y:=14+60*floori(i/6.0)
                var chosen:bool=i in d.mask
                var c:Color=p.WATER if chosen else p.STEAM
                p.box(x,y,width,55,Color(c,.28 if chosen else .09))
                p.box(x,y,width,55,c,2.1)
                if i in d.changes:
                    var at:int=d.changes.find(i)*2
                    p.word(x+2,y+14,width-4,d.cells[at],p.PAPER,16)
                    p.word(x+2,y+39,width-4,d.target[at],p.CORAL,16)
                else:
                    for j in 3:p.line(Vector2(x+22,y+13+j*13),Vector2(x+width-22-j*6,y+13+j*13),p.STEAM,2.0)
            for y in [65,135]:
                var shape:=PackedVector2Array()
                for k in 5:shape.append(Vector2(779,y)+Vector2.UP.rotated(k*PI/2)*19)
                p.draw_polyline(shape,p.GOLD,3.0,true)
        "fibre":
            for i in 8:
                var x:=126.0+71*i
                var h:float=d.first[i]*26
                var y:float=178-d.second[i]*26
                p.box(x,22,65,h,Color("ba8966b5"))
                p.box(x,y,65,178-y,Color("73b1a3c9"))
                for k in 5:
                    p.line(Vector2(x+8+k*11,23+h),Vector2(x+27+k*11,18+h+(k%2)*6),p.GOLD,1.8)
                if absf((22+h)-y)<.1:p.line(Vector2(x,y),Vector2(x+65,y),p.WHITE,2.1)
            p.link(Vector2(409,191),Vector2(690 if d.pull else 120,191),p.CORAL,2.6)
            p.word(4,94,112,"부츠",p.STEEL)
            p.word(700,94,113,"구두",p.STEEL)
        "rain":
            for i in 8:
                for j in 4:
                    var x:=100.0+i*78
                    var y:=12.0+j*45
                    var target:bool=i==d.position[0] and j==d.position[1]
                    p.box(x,y,76,43,Color(p.STEEL,.17 if j==3 else .04))
                    p.box(x,y,76,43,p.GOLD if target else p.STEAM,2 if target else 1)
                    if d.position[2]:
                        if j==3 and i in [3,4,5]:p.box(x+4,y+5,68,33,Color(p.GOLD,.26))
                        if j==2 and i==2:p.word(x,y+21,76,"우산",p.WATER,20)
                        if j==2 and i==5:p.word(x,y+21,76,"우편",p.CORAL,20)
                        if j==0 and i==4:p.word(x,y+21,76,"등불",p.GOLD,20)
                    if target:p.shine(Vector2(x+38,y+22),p.GOLD,16)
            for i in 41:
                var loc:=Vector2(61+fmod(i*148,680),fmod(i*330+p.t*203.0,175.0))
                p.line(loc,loc+Vector2(-5,15),Color(p.WATER,.1 if d.position[2] else .72),1.7)
            if not d.position[2]:p.word(156,103,512,"물에 잠긴 골목",p.PAPER,26,p.Serif)
        "time":
            p.line(Vector2(72,99),Vector2(746,99),p.STEEL,2.0)
            for i in 5:
                var x:=82.0+164*i
                var c:Color=p.GOLD if i==p.cursor else p.STEEL
                p.peg(Vector2(x,99),c,7.0)
                if i==p.cursor:p.shine(Vector2(x,99))
                p.word(x-75,141,150,d["keys"][d.stack[i]],c,21,p.Serif)
                p.word(x-50,56,100,"%02d"%(i+1),c,25,p.Note)
            p.peg(Vector2(82+fmod(p.t*135,656),99),p.CORAL,5)
        "cloud":
            for i in 4:
                var open:bool=bool(d.open&(1<<i))
                var x:=17+i*198
                var touched:bool=bool(d.link&(1<<i))
                var c:Color=p.GOLD if touched else p.STEEL
                if touched:p.line(Vector2(113+p.cursor*198,6),Vector2(x+91,56),c,2)
                p.peg(Vector2(x+91,56),c)
                p.box(x,61,183,119,Color("ebd8b0") if open else Color("476369"))
                if not open:
                    for n in 9:
                        p.draw_circle(Vector2(x+n*17+23,126-17*absf(sin(n))),23.0,Color("85999a"),true,-1,true)
                    p.word(x+3,149,177,"덧칠",p.WHITE,21)
                else:
                    p.word(x+6,121,171,d.names[i],p.DARK,24,p.Serif)
                    for j in [81,163]:p.line(Vector2(x+25,j),Vector2(x+158,j),Color("a58556"),1.6)
                p.word(x+5,27,173,"%d"%(i+1),p.STEEL,20)
            p.peg(Vector2(113+p.cursor*198,6),p.GOLD)
        "memory":
            var stills:Array=[WATCH,PEN,TEA,LETTER]
            for i in 4:
                var at:=Vector2(113+198*i,79)
                p.ring(at,68.0,p.GOLD if p.cursor==i else p.STEAM,24)
                p.picture(stills[d.order[i]],at,50)
                p.word(at.x-88,175,176,d.names[i],p.GOLD if p.cursor==i else p.STEEL,23,p.Serif)
        "seal":
            for i in 2:
                var x:=183.0+i*454.0
                var teeth:int=d.first if i==0 else d.second
                p.box(x-136,12,272,176,Color("f3e0b6"))
                p.word(x-112,37,224,("청원    " if i==0 else "폐기    ")+d.dates[i],p.DARK,21)
                for k in 4:
                    p.line(Vector2(x-110,77+k*24),Vector2(x+108,83+k*24),Color("796757"),1.5)
                var stamp:=Color("b63726")
                p.draw_circle(Vector2(x,115),59,stamp,false,7.0,true)
                p.draw_circle(Vector2(x,115),49,stamp,false,2.2,true)
                for tooth in teeth:
                    var dir:=Vector2.UP.rotated((tooth-float(teeth-1)*.5)*.23)
                    p.line(Vector2(x,115)+dir*45,Vector2(x,115)+dir*66,stamp,5.5)
                p.word(x-48,116,96,"모두 동의" if i==0 else "폐기",stamp,21,p.Serif)
                p.word(345,78+47*i,130,"톱니 %d개"%teeth,p.TINT[i],19)
        "arms":
            for i in 2:
                var pos:=Vector2(207+i*400,91)
                var c:Color=p.GOLD if p.cursor==i else p.STEAM
                p.ring(pos,77,c)
                p.draw_circle(pos,66,Color("fcdfac") if i==p.cursor else Color("bbbead"))
                p.picture(d.items[i],pos+Vector2(0,2*sin(p.t*2.2) if i==p.cursor else 0),66)
                p.word(pos.x-182,192,364,d.names[i],p.GOLD if i==p.cursor else p.STEEL,24,p.Serif)
            p.line(Vector2(292,91),Vector2(531,91),p.STEAM,1.8)
            p.peg(Vector2(410,91),p.GOLD,9)
        "pinned":
            for i in 3:
                var at:=Vector2(135+275*i,80)
                var c:Color=p.GOLD if p.cursor==i else p.STEEL
                if i<2:p.line(at,at+Vector2(275,0),p.CORAL,2.5)
                p.draw_circle(at,68,p.DARK)
                p.ring(at,65,c,24)
                p.picture(d.items[i],at,53,Color.WHITE if d.active[i] else Color("92a5ab9d"))
                p.word(at.x-127,176,254,d.names[i],c,22,p.Serif)
                if d.active[i]:p.peg(at+Vector2(49,40),p.CORAL,8)
