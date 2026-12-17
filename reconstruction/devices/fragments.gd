extends "res://reconstruction/devices/instrument.gd"
## 침묵과 절단을 구별하고 시각 쪽에 남은 틀의 모양과 대조한다.
const WET := [2,7,5,1,0,0,0,0,4,2,1,1,5,7,3,1]
const STOP := [7,4,1,1,4,7,6,3,0,0,0,0,1,1,7,2]
const EDGE := [0,0,0,0,4,4,4,0,2,0,0,0]
const MIRROR := [0,0,0,0,0,0,2,0,4,4,4,0]
const NAMES := ["하역장","중앙역","주조소","온실"]


func initial() -> Array:
    return [[1,3,1],[0,0,0,0],[7,3,10,1]][slot]


func valid() -> bool:
    match slot:
        0: return within(values,15) and values[2]<7
        1: return within(values,11) and values[0]<=1 and values[1]<=1 and values[3]<=1
        _: return within(values,11)


func rows() -> Array:
    if slot==0:
        return [["하역장    시작","%02d번"%(values[0]+1)],["중앙역    시작","%02d번"%(values[1]+1)],["공통 길이","%d칸"%(values[2]+1)]]
    if slot==1:
        return [["주조소의 앞막","걷힘" if values[0] else "덮임"],["온실의 앞막","걷힘" if values[1] else "덮임"],
            ["온실 필름","오른쪽 %d칸"%values[2]],["빛 방향","뒤집음" if values[3] else "그대로"]]
    var r:=[]
    for i in 4:
        r.append([NAMES[i],"%d시 방향"%(values[i] if values[i] else 12)])
    return r


func second_edge() -> Array:
    var edge:=[]
    for i in 12:
        var k:=posmod(i-int(values[2]),12)
        edge.append(MIRROR[11-k if values[3] else k])
    return edge


func chart() -> Dictionary:
    if slot==0:
        return {"kind":"ruler","tracks":[[NAMES[0],WET],[NAMES[1],STOP]],"range":7,"marks":values,
            "footer":"잡음이 남은 곳에는 점이 보인다. 지운 자리엔 가로선만 남는다."}
    if slot==1:
        return {"kind":"seam","tracks":[["주조소",EDGE],["온실",second_edge()]],"opened":values.slice(0,2),
            "footer":"원본에 찍힌 작은 홈은 네모 가장자리 바로 옆에 있다."}
    return {"kind":"rings","stops":values,"footer":"네 구역     ·     바깥 판에서 안쪽으로    /    절단선을 맨 위로"}


func turn(n:int) -> void:
    match slot:
        0: cycle(cursor,n,7 if cursor==2 else 16)
        1:
            if cursor==2:
                cycle(2,n,12)
            else:
                toggle(cursor)
        _:
            cycle(cursor,n,12)
            if cursor<3:
                cycle(cursor+1,-n,12)


func verify() -> bool:
    if slot==0:
        sound="mute"
        for i in 2:
            var row:Array=[WET,STOP][i]
            var head:int=values[i]
            var tail:int=head+values[2]+1
            if tail>16 or row[head]!=0 or (head and row[head-1]==0):
                return reject("%s에서 소리와 바닥 잡음이 처음 동시에 끊긴 눈금에 시작을 맞춘다." % NAMES[i])
            if row.slice(head,tail).count(0)!=tail-head or tail<16 and row[tail]==0:
                return reject("잡음이 돌아오는 곳 바로 앞까지 공통 길이를 잰다.")
        return true
    if slot==1:
        if not values[0] or not values[1]:
            return reject("앞막이 절단선을 가렸다. 두 장의 앞막부터 걷는다.")
        return second_edge()==EDGE or reject("큰 홈과 작은 홈 둘 다 겹쳐야 한다. 거꾸로 비친 그림일 수도 있다.")
    sound="phase"
    for i in 4:
        if values[i]!=0:
            return reject("%s 기록의 절단면이 열두 시에서 벗어났다. 이 판부터 안쪽으로 맞춘다." % NAMES[i])
    return true
