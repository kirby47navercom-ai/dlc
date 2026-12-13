extends "res://reconstruction/devices/instrument.gd"
## 시간축의 기준음, 사광의 초점, 교체 활자의 물리적 영역을 비교한다.
const AIR := [0,2,2,0,0,9,0,0,0,0,0,0,0,0]
const INK := [0,0,0,0,0,0,9,0,0,0,0,0,2,2]
const ELBOW := [[Vector2i.RIGHT,Vector2i.DOWN],[Vector2i.DOWN,Vector2i.LEFT],
        [Vector2i.LEFT,Vector2i.UP],[Vector2i.UP,Vector2i.RIGHT]]
const PATCH := [2,8,9]


func initial() -> Array:
    return [[0,0,0],[0,0],[0,2,1]][slot]


func valid() -> bool:
    match slot:
        0: return within(values,13) and values[1]<2
        1: return values[0]<12 and values[1]<5 and mark<4
        _: return values[0]<6 and values[1]<3 and values[2]<4


func rows() -> Array:
    if slot==0:
        return [["활자 띠", "오른쪽  %d칸"%values[0]],["먼저 울린 쪽","기송관" if values[1] else "활자 교체"],
            ["큰 소리의 간격","%d칸"%values[2]]]
    if slot==1:
        return [["빛의 방향","%d시"%(values[0] if values[0] else 12)],["안쪽 초점","%d칸"%values[1]]]
    return [["좌우 위치","%d열"%(values[0]+1)],["상하 위치","%d행"%(values[1]+1)],
        ["틀의 두 팔",["오른쪽  ·  아래","아래  ·  왼쪽","왼쪽  ·  위","위  ·  오른쪽"][values[2]]]]


func shifted() -> Array:
    var line:=[]
    for i in INK.size():
        line.append(INK[posmod(i-int(values[0]),INK.size())])
    return line


func mask() -> Array:
    var points:=[]
    var hinge:=Vector2i(values[0],values[1])
    for v: Vector2i in [Vector2i.ZERO,ELBOW[values[2]][0],ELBOW[values[2]][1]]:
        var point:=hinge+v
        if point.x>=0 and point.x<6 and point.y>=0 and point.y<3:
            points.append(point.y*6+point.x)
    points.sort()
    return points


func chart() -> Dictionary:
    if slot==0:
        return {"kind":"graph","tracks":[["기송관",AIR],["활자",shifted()]],"range":9,
            "footer":"두 번씩 울린 작은 톱니 소리에 맞춘다. 긴 막대가 실제 동작이다."}
    if slot==1:
        return {"kind":"punch","angle":values[0],"focus":values[1],"found":mark,
            "footer":"잉크 단면    ·    왼쪽  %s    /    오른쪽  %s"%["채취" if mark&1 else "미확인","채취" if mark&2 else "미확인"]}
    return {"kind":"type","cells":manual.original,"target":manual.edited,"changes":PATCH,"mask":mask(),
        "footer":"마름모는 여백에만 남았다.  세 칸의 붉은 번짐을 한 번에 덮는다."}


func turn(n:int) -> void:
    cycle(cursor,n,[[14,2,14],[12,5],[6,3,4]][slot][cursor])


func verb() -> String:
    return "채취" if slot==1 else "검증"


func verify() -> bool:
    if slot==0:
        var moved:=shifted()
        if moved.find(2)!=AIR.find(2):
            return reject("기계 두 대에 같이 잡힌 짧은 두 소리가 아직 어긋난다.")
        if values[1]!=int(AIR.find(9)<moved.find(9)):
            return reject("큰 소리가 난 순서가 뒤바뀌었다. 시간은 왼쪽에서 오른쪽으로 흐른다.")
        sound="pressure"
        return values[2]==absi(moved.find(9)-AIR.find(9)) or reject("두 큰 봉우리 사이에 건너간 칸을 잰다.")
    if slot==1:
        if values[0] not in [3,9]:
            return reject("빛이 표면에 닿는다. 정면보다 옆쪽에서 비춘다.")
        if values[1]!=2:
            return reject("빛이 너무 얕다. 종이 속까지 초점을 민다." if values[1]<2 else "결을 지나 뒷장에 초점이 맺힌다.")
        var side:=1 if values[0]==9 else 2
        if mark&side:
            return reject("이쪽은 이미 살폈다. 맞은편을 비춘다.")
        mark|=side
        sound="glass"
        return mark==3 or note("잘린 종이의 안쪽까지 잉크가 배었다. 반대쪽도 같은지 확인한다.",sound)
    sound="press"
    var region:=mask()
    if region.size()!=3:
        return reject("틀이 본문을 벗어났다. 바깥 여백에는 바뀐 글자가 없다.")
    return region==PATCH or reject("교정지로 바뀐 자리 중 틀에 들지 않은 곳이 남아 있다.")
