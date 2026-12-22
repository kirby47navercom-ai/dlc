extends RefCounted
## 모든 시험은 무음·정지 상태에서 판독할 수 있다. 성공 프레임은 연출로 전환하기 전까지 유지한다.
const MOMENTS:=[17,18,19,20,30,31,32,33]
const SWITCH:=[3,0,1,1,2,3,0,2]
const HOT:=[3,1,2,3,0,2,1,3,2,0,3,1,0,2,1]
const RESONANT:=[1,3,0,2,2,1,2,1,0,3,2,1,0,3,1]
const TRIM:=[0,4,3]
const SUN:=[0,1,3]
const INK:=[2,3,6]
const OWNERS:=["마르코","그레타","클라라","토비"]
const OBJECTS:=["잃어버린 열 분","새를 고쳐 달란 부탁","잊지 않으려고 쓴 글","가족 이름을 적은 편지"]
const THINGS:=[2,0,3,1]
const CONTACTS:=[2,4,1,3]
const LABELS:=["배달부","생존","수로로 탈출"]
var index:int
var route:int
var stage:=0
var x:=0
var y:=0
var marks:=0
var values:Array=[]
var hint:=false
var won:=false
var warning:=""
var sound:=""
var moved:=false
var impact:=false
var undo:Array=[]


func open(subject:int,side:int,old:Array=[]) -> void:
    index=subject
    route=side
    reset()
    if not old.is_empty() and not _restore(old):reset()


func reset(clear_history:=true) -> void:
    stage=0
    x=0
    y=0
    marks=0
    warning=""
    hint=false
    won=false
    values=[0,0,0,0]
    if clear_history:undo.clear()
    if index==1:
        x=2
        y=1
    elif index==2 and route==0:values=[5,1,5,0]
    elif index==2:
        x=1
        y=2
        values[0]=3
    elif index==3:values=[5,6,1,0] if route==0 else [4,0,3,0]
    elif index==4:
        if route==0:values=[1,2,2,1]
        else:values=[0,0,0,0]


func snapshot() -> Array:
    return [stage,x,y,marks,int(hint)]+values


func _restore(old:Array) -> bool:
    if old.size()!=9:return false
    for n in old:
        if typeof(n)!=TYPE_INT or n<0:return false
    stage=old[0]
    x=old[1]
    y=old[2]
    marks=old[3]
    hint=bool(old[4])
    values=old.slice(5)
    if stage>=[2,2,1,1,4][index] or x>=[8,5,3 if route==0 else 7,3,4][index]:return false
    if y>=[1,3,1 if route==0 else 5,1,1][index] or marks>=32768:return false
    if values.max()>[0,0,6 if route==0 else 3,6,3][index]:return false
    if index==4:
        var verified:=0
        for i in stage:
            var place:=THINGS.find(i) if route==0 else CONTACTS.find(4-i)
            verified|=1<<place
            if values[place]!=0:return false
        if marks!=verified:return false
    return true


func remember(prior:Array) -> void:
    if prior==snapshot():return
    if undo.size()>=40:undo.pop_front()
    undo.append(prior)


func _pin() -> bool:
    impact=true
    match index:
        0:return _watch()
        1:return _shelf()
        2:return _sky()
        3:return _press()
        _:return _sign()


func input(code:int) -> void:
    moved=false
    if won:return
    var back:=code in [KEY_X,KEY_BACKSPACE]
    # A save contains the latest readings, not the former in-memory history.
    if back and undo.is_empty():return
    var dx:=int(code in [KEY_D,KEY_RIGHT])-int(code in [KEY_A,KEY_LEFT])
    var dy:=int(code in [KEY_S,KEY_DOWN])-int(code in [KEY_W,KEY_UP])
    if not dx and not dy and code not in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_H,KEY_R,KEY_F] and not back:
        return
    sound="blink"
    moved=true
    impact=false
    warning=""
    if code==KEY_H:
        hint=not hint
        return
    if back:
        _restore(undo.pop_back())
        return
    var prior:=snapshot()
    if code==KEY_R:
        reset(false)
        remember(prior)
        return
    if code in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
        won=_pin()
        if not won:remember(prior)
        if not warning.is_empty() and sound=="blink":sound="mute"
        if won:sound=["bell","glass","phase","press","rain"][index]
        return
    _adjust(dx,dy,code==KEY_F)
    remember(prior)


func point(cell:Vector2i,steps:int) -> void:
    # The chart chooses a position. Only the usual pin action evaluates proof.
    if won:return
    warning=""
    sound="blink"
    impact=false
    x=cell.x
    y=cell.y
    if index==2 and route==1 and steps:
        values[0]=posmod(values[0]+steps,4)
        sound="glass"
    elif index==3:_adjust(steps,0,false)
    else:_adjust(0,steps,false)


func _adjust(dx:int,dy:int,rotate:bool) -> void:
    match index:
        0:
            x=posmod(x+dx,8)
            sound="weight8" if route==1 and (SWITCH[x]&1) else "blink"
        1:
            x=posmod(x+dx,5)
            y=posmod(y+dy,3)
        2:
            if route==0:
                x=posmod(x+dx,3)
                values[x]=posmod(values[x]+dy,7)
                if x<2:values[x+1]=posmod(values[x+1]-dy,7)
            elif rotate:
                values[0]=posmod(values[0]+1,4)
                sound="glass"
            else:
                x=posmod(x+dx,7)
                y=posmod(y+dy,5)
        3:
            x=posmod(x+dy,3)
            values[x]=posmod(values[x]+dx*(1 if route==0 else x+1),7)
            if x<2:values[x+1]=posmod(values[x+1]+dx*(1 if route==1 else -1),7)
            if dx:sound="pressure" if route==0 else "wire"
        4:
            x=posmod(x+dx,4)
            if route==0 and not marks&(1<<x):
                values[x]=posmod(values[x]+(1 if rotate else dy),4)


func _watch() -> bool:
    var place:=3+stage if route==0 else 2+stage
    if x!=place:
        if route==0:
            warning="초침은 여기서 한 칸씩 간다. 건너뛰기 직전을 잡는다." if stage==0 else "빈 열 분 다음에 역장이 처음 본 시각을 찾는다."
        else:
            var signals:int=SWITCH[x]
            if signals==0:warning="분기기도 시계도 조용하다. 레버가 움직여야 한다."
            elif signals&2:warning="시계가 간다. 그 소리만 사라진 두 박자가 있다."
            else:warning="쇠가 먼저 울린 곳부터 순서대로 짚는다."
        return false
    marks|=1<<x
    stage+=1
    sound="roll"
    return stage==2


func heat_cell() -> int:
    return x+y*5


func _shelf() -> bool:
    var cell:=heat_cell()
    if route==0:
        if stage==0 and cell!=8:
            warning="못 두 개를 지난 연장선이 같은 칸에서 만나는지 본다."
            return false
        if stage==1 and cell!=4:
            warning="추에서 삐져나온 모서리는 위쪽이다. 새 그림이 그려져 있다."
            return false
        stage+=1
        sound="glass"
        return stage==2
    sound="weight"+str(RESONANT[cell]*3)
    if not (marks&(1<<cell)):
        marks|=1<<cell
        return false
    if HOT[cell]==0 and RESONANT[cell]==0:
        if marks==(1<<cell):
            warning="빈칸 하나만으로는 비교할 수 없다. 주변 바닥도 두드린다."
            return false
        return true
    warning="접촉 자국은 식었지만 쇠가 울린다." if HOT[cell]==0 else "아직 불티 자국이 남아 있다."
    return false


func error_at(col:int) -> int:
    var target:Array=TRIM if index==2 else (SUN if route==0 else INK)
    return posmod(values[col]-int(target[col])+3,7)-3


func _sky() -> bool:
    if route==0:
        for col in 3:
            if error_at(col)!=0:
                warning="%d번째 폭에서 잘린 선의 높이가 다르다."%(col+1)
                return false
        return true
    if values[0]!=1:warning="잘린 마름모 귀가 다른 쪽을 본다."
    elif x!=5 or y!=1:warning="붉은 덧칠에 구멍이 닿는다. 흰 여백을 찾는다."
    else:return true
    return false


func _press() -> bool:
    for col in 3:
        if error_at(col)!=0:
            warning=("%d번째 필름에 기울기가 남았다." if route==0 else "%d번째 투과창의 선이 끊겼다.")%(col+1)
            return false
    return true


func _sign() -> bool:
    if marks&(1<<x):
        warning="이미 돌아간 기록이다."
        return false
    if route==0:
        if THINGS[x]!=stage:
            warning=OWNERS[stage]+"의 기록을 찾는다.    ·    "+OBJECTS[stage]
            return false
        if values[x]!=0:
            warning="물건은 맞다. 위쪽이 어딘지 보고 돌린다."
            return false
    elif CONTACTS[x]!=4-stage:
        warning="아직 위에 남은 종이가 있다. 마지막 접점부터 거슬러 올라간다."
        return false
    marks|=1<<x
    stage+=1
    sound="phase"
    return stage==4


func action() -> String:
    if index==0:return ["앞박 잡기","뒤박 잡기"][mini(stage,1)]
    if index==1 and route==1:
        return "대조" if marks&(1<<heat_cell()) else "두드리기"
    if index==4:return "돌려주기" if route==0 else "한 겹 떼기"
    return "대조"


func clue() -> String:
    match index:
        0:
            if route==0:return "제동 직전부터 출발 직후까지    ·    %d / 2"%stage
            return "시계만 멎은 연속 두 칸    ·    %d / 2"%stage
        1:
            if route==0:return "두 못 너머의 집게" if stage==0 else "추 아래 종이 모서리"
            var cell:=heat_cell()
            if marks&(1<<cell):return "불티  %d     ·     쇠울림  %d"%[HOT[cell],RESONANT[cell]]
            return "불티와 울림이 모두 빈 칸을 찾는다."
        2:return "반쪽 홈 양옆의 절단선" if route==0 else "잘린 마름모 귀를 포갠다."
        3:return "낭독과 같은 박자의 원문" if route==0 else "잉크 아래 가로선을 잇는다."
        _:return "네 사람이 남긴 하루" if won else (OWNERS[stage]+"    ·    "+OBJECTS[stage] if route==0 else "수로 접점의 역순    ·    %d / 4"%stage)
