extends "res://reconstruction/devices/instrument.gd"
## 반송 도장을 문 앞에 놓은 다음 기록이 작동할 때만 낀 반 박자를 뺀다.
const EYE := [0,0,2,6,3,0,0,0,2,7,1,0,0,0]
const WET := ["문고리","전달 도장","렌즈 정지","날갯짓","어깨 자국"]
const SOUND := ["빗소리 속 첫 금속음","문턱에 남은 마지막 지시","한쪽 눈만 늦게 멎음","두 눈이 뜬 뒤","날개가 접히며 옷깃에 닿음"]


func initial() -> Array:
    return [[1,1,0],[2,3],[2,4,0,3,1]][slot]


func valid() -> bool:
    if slot==0:
        return values[0]<8 and values[1]<4 and values[2]<2
    return within(values,4) if slot==1 else permutation(5)


func rows() -> Array:
    if slot==0:
        return [["우편 구획","%d열"%(values[0]+1)],["돌계단","%d행"%(values[1]+1)],["물에 비친 막","걷힘" if values[2] else "덮임"]]
    if slot==1:
        return [["평소    ·    보정","%d칸"%values[0]],["기록 중    ·    보정","%d칸"%values[1]]]
    var r:=[]
    for i in 5:
        var v:int=values[i]
        r.append(["%d     %s"%[i+1,WET[v]],SOUND[v]])
    return r


func optical(test:int) -> Array:
    var result:=[]
    for i in EYE.size():
        result.append(EYE[posmod(i+int(values[test])-test,EYE.size())])
    return result


func chart() -> Dictionary:
    match slot:
        0: return {"kind":"rain","position":values,"footer":"우산꽂이와 우체통 사이    /    비에 번진 인계 도장"}
        1: return {"kind":"blink","normal":EYE,"test":optical(cursor),"correction":values[cursor],
                "footer":"윗줄은 평소 눈    ·    아랫줄은 테이프 눈    /    한 칸은 반 박자"}
        _: return {"kind":"time","stack":values,"keys":WET,
                "footer":"석 달 전     ·     반송 지시와 어깨의 발톱 자국 사이"}


func turn(n:int) -> void:
    match slot:
        0: cycle(cursor,n,[8,4,2][cursor])
        1: cycle(cursor,n,5)
        _: exchange(cursor,n)


func adjustment() -> String:
    return ["조절","당기기","옮기기"][slot]


func verify() -> bool:
    if slot==0:
        if not values[2]:
            return reject("물에 비친 지금의 풍경이 가리고 있다. 막부터 걷는다.")
        if values[0]!=4:
            return reject("우산꽂이와 우체통 두 곳에서 거리를 세어 본다.")
        if values[1]!=2:
            return reject("마지막 돌계단 바로 위 한 칸에 잉크가 남았다.")
        sound="rain"
        return true
    if slot==1:
        sound="blink"
        if optical(0)!=EYE:
            return reject("기록을 끄고도 박자가 다른지 평소 눈부터 살핀다.")
        return optical(1)==EYE or reject("봉우리가 완전히 겹쳐야 한다. 한 박보다 짧은 차이다.")
    for i in 4:
        if values.find(i)>values.find(i+1):
            return reject(["문고리가 젖은 뒤에야 인장이 찍혔다.","마지막 도장을 기록한 뒤에 눈이 멎었다.",
                "기록이 멎은 뒤에도 빗속에 날갯짓이 남았다.","발톱이 옷깃에 닿기 전에 날갯짓이 있었다."][i])
    return true
