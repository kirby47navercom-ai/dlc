extends "res://reconstruction/devices/instrument.gd"
## 공유 도르래 → 주민이 남긴 기록 → 서명과 폐기 접수의 대응. 청원 여부와 반대의 흔적을 따로 읽는다.
const CORD := [3,7,14,12]
const PAPER := ["굴뚝 매연","빗길 보수","석탄 연기","젖은 철로"]
const THINGS := ["정시표","수리 쪽지","손등 메모","가족 편지"]
const MISSING := ["사라진 열 분","고치지 못한 장난감","손님 없는 방","지워진 이름"]
const OWNER := ["마르코","그레타","클라라","토비"]
const DATES := ["첫날","둘째 날","셋째 날","넷째 날"]
const FORMS := ["시장 지붕","철로 점검","매연과 빗길","철로 점검"]
const LOST := ["등잔 교체","사고 기록 복구 청원","사고 기록 복구 청원","매연과 빗길"]
const DIE := [2,5,3,4]
const LEDGER := [3,1,3,2]


func initial() -> Array:
    return [[0,0,0,0],[2,3,1,0],[0,3,1]][slot]


func valid() -> bool:
    if slot==0:
        return within(values,1)
    return permutation(4) if slot==1 else within(values,3) and values[2]<2


func opened() -> int:
    var lights:=5
    for i in 4:
        if values[i]:
            lights^=int(CORD[i])
    return lights


func rows() -> Array:
    var r:=[]
    if slot==0:
        for i in 4:
            var cords:=[]
            for j in 4:
                if CORD[i]&(1<<j):
                    cords.append(str(j+1))
            r.append(["%d번 줄    ·    %s번 창"%[i+1," · ".join(cords)],"당김" if values[i] else "놓음"])
    elif slot==1:
        for i in 4:
            r.append([MISSING[i],THINGS[values[i]]])
    else:
        var a:int=values[0]
        var b:int=values[1]
        r=[["서명지    ·    "+DATES[a],FORMS[a]],["폐기 장부    ·    "+DATES[b],LOST[b]],
            ["잉크 순서","도장 먼저" if values[2] else "서명 먼저"]]
    return r


func chart() -> Dictionary:
    if slot==0:
        return {"kind":"cloud","open":opened(),"link":CORD[cursor],"names":PAPER,
            "footer":"인장이 덮인 구름 천   ·   밑글 %d / 4"%bit_count(opened())}
    if slot==1:
        return {"kind":"memory","items":THINGS,"names":OWNER,"order":values,
            "footer":"필름을 되감아 생활 속 물건과 사라진 하루를 한 쌍으로 놓는다."}
    return {"kind":"seal","first":DIE[values[0]],"second":LEDGER[values[1]],"dates":[DATES[values[0]],DATES[values[1]]],
        "footer":"테두리의 톱니와 접수일을 맞춘다. 끊긴 쪽 잉크가 아래에 있다."}


func turn(n:int) -> void:
    match slot:
        0: toggle(cursor)
        1: exchange(cursor,n)
        _: cycle(cursor,n,2 if cursor==2 else 4)


func adjustment() -> String:
    return ["당기기","옮기기","대조"][slot]


func verify() -> bool:
    if slot==0:
        return opened()==15 or reject("한 번 닫힌 창도 다시 열 수 있다. 한 창을 지나간 줄이 짝수면 원래대로 돌아간다.")
    if slot==1:
        for i in 4:
            if values[i]!=i:
                return reject("%s의 기록과 ‘%s’의 주인이 다르다."%[OWNER[i],THINGS[values[i]]])
        return true
    if values[0]!=values[1]:
        return reject("두 문서가 서로 다른 날에 접수됐다. 같은 날의 기록을 살핀다.")
    if DIE[values[0]]!=LEDGER[values[1]]:
        return reject("날짜만 같은 다른 인장이다. 지운 자국의 톱니 수가 다르다.")
    if values[2]:
        return reject("필선은 중간에서 끊기지만 굵은 인장은 계속 이어진다. 위쪽은 나중에 찍혔다.")
    sound="press"
    return true
