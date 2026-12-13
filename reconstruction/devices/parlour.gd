extends "res://reconstruction/devices/instrument.gd"
## 두 사람이 한 시각에 찍힌 두 위치를 각각 밟아야 한다. 거울은 광로에 따라 함께 움직인다.
const FOOTPRINTS := [[1,0,"넓은 굽"],[2,3,"얇은 굽"],[5,7,"겹친 자국"],[5,5,"겹친 자국"],[8,11,"흐린 자국"],[9,10,"넓은 굽"]]
const WORDS := ["첫인사","주문을 기다림","꽃을 산 사람","안내해 드렸…","첫인사","주문을 기다림"]
const PALM := ["앞치마","손을 거둠","오른손을 듦","벽을 짚음","벽을 짚음","손을 거둠"]


func initial() -> Array:
    return [[0,0,0,0,0,0],[],[0,4]][slot]


func valid() -> bool:
    if slot==0:
        return within(values,1)
    if slot==1:
        return mark<64 and bit_count(mark)<=2
    return within(values,8)


func rows() -> Array:
    var r:=[]
    match slot:
        0:
            for i in 6:
                var p:Array=FOOTPRINTS[i]
                r.append(["%d박    위치 %02d     %s"%[p[0],p[1],p[2]],"오른쪽" if values[i] else "왼쪽"])
        1:
            for i in 6:
                r.append(["%02d   %s"%[i+1,WORDS[i]],PALM[i]+("    ◆" if mark&(1<<i) else "")])
        _:
            r=[["큰 거울","%d칸"%values[0]],["작은 거울","%d칸"%values[1]]]
    return r


func offsets() -> Array:
    return [(int(values[0])+2)%9,(int(values[0])+int(values[1])+2)%9]


func chart() -> Dictionary:
    if slot==0:
        return {"kind":"foot","data":FOOTPRINTS,"marks":values,"footer":"왼쪽 출발   넓은 굽    /    오른쪽 출발   얇은 굽"}
    if slot==1:
        return {"kind":"voice","beats":[5,0,4,2,5,0],"palms":[0,0,1,2,2,0],"mark":mark,
            "footer":"위   말소리    /    아래   손의 높이    ·    핀  %d / 2"%bit_count(mark)}
    return {"kind":"glass","offsets":offsets(),"targets":[5,7],
        "footer":"한 번 꺾인 빛은 왼쪽, 두 번 꺾인 빛은 오른쪽 고리에 지운다."}


func indication() -> String:
    if not message and slot==1:
        return "“%s”"%manual.voices[cursor]
    return message


func adjustment() -> String:
    return ["가르기","핀","각도"][slot]


func turn(n:int) -> void:
    match slot:
        0: toggle(cursor)
        1: flag_test(cursor,2)
        _: cycle(cursor,n,9)


func verify() -> bool:
    if slot==0:
        sound="steps"
        if values.count(0)!=3:
            return reject("사람마다 세 걸음이다. 한쪽에 자국이 몰려 있다.")
        if values[0] or values[5]:
            return reject("넓은 굽 자국은 왼쪽에서 났다.")
        if values[2]==values[3]:
            return reject("한 사람이 5박에 두 곳을 밟을 수 없다.")
        for side in 2:
            var line:=[]
            for i in 6:
                if values[i]==side:
                    line.append(FOOTPRINTS[i])
            for axis in 2:
                if line[0][axis]+line[2][axis]!=2*line[1][axis]:
                    return reject(["발을 떼는 박자가 중간에서 달라진다.","걸음의 폭이 일정하지 않다. 같은 박의 두 자국을 살핀다."][axis])
        return true
    if slot==1:
        if bit_count(mark)!=2:
            return reject("말끝 하나와 그다음 마디에 핀을 하나씩 놓는다.")
        if mark & 0b100010:
            return reject("쉬는 동안 손까지 거뒀다. 클라라는 어느 순간에도 벽을 짚고 있었나?")
        return mark==0b011000 or reject("첫 인사 때는 손이 비어 있었다. 돌아간 인사를 찾는다.")
    sound="glass"
    if offsets()[0]!=5:
        return reject("큰 거울의 빛부터 빈 고리에 둔다.")
    if offsets()[1]!=7:
        return reject("작은 거울에 아직 손이 겹쳐 있다.")
    return true
