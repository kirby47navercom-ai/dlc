extends "res://reconstruction/devices/instrument.gd"
## 각 분기는 세 가닥을 교차시킨다. 대조 실험 시에는 원고와 동력을 통제한다.
const WIRING := [[1,0,2],[2,1,0],[0,2,1],[1,0,2],[0,2,1]]
const PINS := ["위","가운데","아래"]


func open(index:int, data:Resource, prior:Dictionary={}) -> void:
    super.open(index,data,prior)
    if slot==1 and phase==0 and int(prior.get("page",-1))==1 and prior.has("visited"):
        # The first printing used the obituary here too. Move each pin to
        # its equivalent in the correction, including any misplaced pins.
        const CORRECTION := [1,0,2,3,5,4]
        var old := mark
        mark=0
        for i in CORRECTION.size():
            if old & (1<<i): mark |= 1<<CORRECTION[i]
        cursor=CORRECTION[cursor]


func snapshot() -> Dictionary:
    var data := super.snapshot()
    if slot==1: data.round=1
    return data


func initial() -> Array:
    return [[1,1,1,1,1],[],[0,1,1]][slot]


func valid() -> bool:
    if slot==0:
        return within(values,2)
    if slot==1:
        return mark<64 and bit_count(mark)<=3
    return within(values,1) and mark<4 and samples.size()<=1 and within(samples,1)


func rows() -> Array:
    var r:=[]
    if slot==0:
        for i in 5:
            r.append(["접점   %02d"%(i+1),PINS[values[i]]])
    elif slot==1:
        for i in 6:
            r.append([manual.original[i],manual.edited[i]+("    ◆" if mark&(1<<i) else "")])
    else:
        r=[["인쇄 원고","정정판" if values[0] else "부고판"],["인쇄소 동력","연결" if values[1] else "분리"],
            ["외부 구리 선","연결" if values[2] else "분리"]]
    return r


func chart() -> Dictionary:
    if slot==0:
        return {"kind":"wire","leads":WIRING,"pins":values,"footer":"왼쪽 가운데 떨림에서 출발    ·    교차점에서는 선을 바꾸지 않는다."}
    if slot==1:
        return {"kind":"correction","voice":manual.original,"print":manual.edited,"mark":mark,
            "footer":"표시한 마디   %d / 3"%bit_count(mark)}
    return {"kind":"impact","power":values,"inks":mark,"footer":"누름 자국   %d / 2     ·     안쪽 동력은 윤전기, 외부 선은 동판을 돌린다."%bit_count(mark)}


func verb() -> String:
    return "인쇄" if slot==2 else "검증"


func adjustment() -> String:
    return ["높이","핀","전환"][slot]


func turn(n:int) -> void:
    match slot:
        0: cycle(cursor,n,3)
        1: flag_test(cursor,3)
        _: toggle(cursor)


func verify() -> bool:
    if slot==0:
        var port:=1
        for i in 5:
            port=WIRING[i][port]
            if port!=values[i]:
                return reject("접점 %d에서 선이 바뀌었다. 직전 핀에서 교차로를 건너간다."%(i+1))
        sound="wire"
        return true
    if slot==1:
        if bit_count(mark)!=3:
            return reject("세 자리 모두 바뀌었다. 다르게 쓰인 곳에만 핀을 남긴다.")
        for i in 6:
            if mark & (1<<i) and manual.original[i]==manual.edited[i]:
                return reject("%d번째 마디는 글자가 그대로다. 종이와 낭독을 다시 견준다."%(i+1))
        return true
    if not values[1]:
        return reject("윤전기가 멎었다. 이대로는 어느 쪽이 잘못됐는지 알 수 없다.")
    sound="press"
    if values[2]:
        mark|=1<<int(values[0])
        samples=[values[0]]
        return note("두 장에 모두 같은 누름 자국이 찍혔다. 원고를 그대로 두고 외부 연결만 바꾼다." if mark==3 else
            "문장이 바뀌고 동판 자국이 찍혔다. 같은 조건에서 다른 판을 찍어 본다.",sound)
    if mark!=3:
        return reject("원문이 살아났다. 먼저 두 판에 같은 흔적이 찍혔는지 기록해야 한다.")
    if samples.is_empty() or samples[0]!=values[0]:
        return reject("원고까지 바뀌었다. 직전 원고로 바꾸고 다시 인쇄한다.")
    return true
