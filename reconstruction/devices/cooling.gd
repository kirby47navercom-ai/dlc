extends "res://reconstruction/devices/instrument.gd"
## 두 눈금은 지나가며 확보한다. 임의로 중간까지 덜거나 물을 보충할 수 없다.
const SIZE := [8,5,3]
const JARS := ["수조","큰 통","작은 통"]
const TEMP := [1,1,1,1,4,7,5,3,2,5,7,4,2,1]
const LAYERS := ["집게 홈","냉각 기포","줄 가루","작은 추"]
const MARKS := ["넓은 눌림 끝","집게의 틈 안","마른 거품 위","가루에 박힌 모서리"]


func initial() -> Array:
    return [[8,0,0],[7,4,9],[3,1,0,2]][slot]


func valid() -> bool:
    if slot==0:
        return indices(3) and phase<=1 and values[0]+values[1]+values[2]==8 and values[1]<=5 and values[2]<=3
    if slot==1:
        return within(values,13)
    return permutation(4)


func rows() -> Array:
    var r:=[]
    for i in values.size():
        var v:int=values[i]
        match slot:
            0: r.append([JARS[i],"%d / %d칸    %s"%[v,SIZE[i],"붓는 쪽" if selected==i else ""]])
            1: r.append([["출발 종","첫 밸브","둘째 밸브"][i],"%02d 번째 눈금"%(v+1)])
            _: r.append([LAYERS[v],MARKS[v]])
    return r


func adjustment() -> String:
    return ["방향","이동","옮기기"][slot]


func verb() -> String:
    return ("들기" if selected==-1 else "붓기") if slot==0 else "검증"


func chart() -> Dictionary:
    if slot==0:
        return {"kind":"water","levels":values,"capacity":SIZE,"from":selected,
            "footer":"첫 경계   3칸      /      다음 경계   4칸" if phase==0 else "넓은 자국 확보    ·    수조에 4칸 남겨 좁은 홈 확인"}
    if slot==1:
        return {"kind":"graph","tracks":[["수온",TEMP]],"marks":values,"range":7,"footer":"첫 열기 두 칸 전에는 출발 종   /   온도가 꺾이는 순간마다 냉각"}
    return {"kind":"layers","stack":values,"keys":LAYERS,"footer":"아래에서 위로    ·    처음 닿은 것부터 올린다."}


func turn(n:int) -> void:
    if slot==0:
        if selected<0 and values[cursor]>0:
            selected=cursor
        cursor=posmod(cursor+n,3)
    elif slot==1:
        cycle(cursor,n,TEMP.size())
    else:
        exchange(cursor,n)


func _pour() -> bool:
    if selected<0:
        if values[cursor]==0:
            return reject("빈 통이다. 물이 있는 쪽을 먼저 든다.")
        selected=cursor
        return note("물을 받을 곳을 고른다. 같은 통을 다시 누르면 내려놓는다.")
    var start:=selected
    selected=-1
    if start==cursor:
        return note("통을 내려놓았다.")
    var amt:=mini(values[start],SIZE[cursor]-values[cursor])
    if amt<=0:
        return reject("더 들어갈 공간이 없다.")
    values[start]-=amt
    values[cursor]+=amt
    sound="water"
    if phase==0 and values[0]==3:
        phase=1
        return note("수면을 따라 넓은 눌림이 나타났다. 바로 위 한 칸에 다른 자국도 있다.",sound)
    if phase==1 and values[0]==4:
        return true
    return note("%s에서 %s 쪽으로 %d칸 옮겼다."%[JARS[start],JARS[cursor],amt],sound)


func verify() -> bool:
    match slot:
        0:
            return _pour()
        1:
            sound="bell"
            var top:=TEMP.find(4)
            if int(values[0])+2!=top:
                return reject("처음 오르는 칸과 출발 종 사이엔 빈 눈금 하나가 있어야 한다.")
            var drops:=[]
            for i in range(2,TEMP.size()):
                if TEMP[i-2]<TEMP[i-1] and TEMP[i]<TEMP[i-1]:
                    drops.append(i)
            if values.slice(1)!=drops:
                return reject("기포가 뿜어지면 처음으로 온도가 낮아진다. 내리막마다 시작점을 짚는다.")
            return true
        _:
            for i in 3:
                if values.find(i)>values.find(i+1):
                    return reject(["집게가 지나가야 홈 안에 물이 찬다.","기포가 남긴 얼룩 위에 줄 가루가 붙었다.","작은 추가 가루를 눌렀다. 가루 쪽이 더 아래다."][i])
            return true
