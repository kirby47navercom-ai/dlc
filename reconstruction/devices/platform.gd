extends "res://reconstruction/devices/instrument.gd"
## 반복 가능한 시험 주행. 실어 보지 않은 추는 미리 결과를 보여 주지 않는다.
const MASS := [2,4,8]
const STRIPS := [["젖은 발소리",5,7,3],["수레바퀴",6,2,2],["바퀴 두 번",7,4,2],["증기 빠짐",2,5,3]]
const RAILS := [[3,4],[2,3],[6,5]]
const TRACK := [4,2,5]


func initial() -> Array:
    return [[0,0,0],[0,1,2,3],[0,1,0]][slot]


func valid() -> bool:
    if slot==0:
        return within(values,1) and samples.size()<=32 and within(samples,14) and phase==int(0 in samples)
    return permutation(4) if slot==1 else within(values,1)


func weight() -> int:
    return int(values[0])*2+int(values[1])*4+int(values[2])*8


func rows() -> Array:
    var r:=[]
    if slot==0:
        for i in 3:
            r.append(["시험추  %d kg"%MASS[i],"수레" if values[i] else "선반"])
    elif slot==1:
        for i in values:
            var strip: Array=STRIPS[i]
            r.append([strip[0],"%d칸   →   %d칸     ·     %d분"%[strip[1],strip[2],strip[3]]])
    else:
        for i in 3:
            r.append([["바퀴의 폭","첫 이음매","둘째 이음매"][i],"%s     ·     %d칸"%["아래" if values[i] else "위",RAILS[i][values[i]]]])
    return r


func adjustment() -> String:
    return ["싣기","옮기기","분기"][slot]


func verb() -> String:
    return ["밀기","잇기","운행"][slot]


func _wave(kg:int) -> Array:
    var out:=[]
    for i in 34:
        var height:=maxf(0,1-float(i)/(13+kg*1.48))
        out.append(sin(float(i)*TAU/(3.1+kg*.34))*height)
    return out


func chart() -> Dictionary:
    match slot:
        0:
            var last: int=-1 if samples.is_empty() else int(samples[-1])
            return {"kind":"wave","series":[["현장 녹음",_wave(8)],["시험 전" if last<0 else "+ %d kg"%last,
                    [] if last<0 else _wave(last)]],"footer":"빈 통  +  %d kg    /    시험 주행  %d회"%[weight(),samples.size()]}
        1:
            var strips:=[]
            for i in values:
                strips.append(STRIPS[i])
            return {"kind":"strips","segments":strips,"left":6,"right":4,
                "footer":"10시 20분   제동  ·  6칸                               4칸  ·  출발 종   10시 30분"}
        _:
            return {"kind":"rail","choices":RAILS,"wanted":TRACK,"actual":values,"footer":"추가 하중 8kg     ·     바퀴 폭 4칸     ·     이음매 2칸, 5칸"}


func turn(n:int) -> void:
    if slot==1:
        exchange(cursor,n)
    else:
        toggle(cursor)


func verify() -> bool:
    if slot==0:
        var kg:=weight()
        if samples.size()>=32:
            # 빈 통을 뒤늦게 검사한 경우에도 기준 시료는 한 개 보존한다.
            samples.remove_at(1 if samples[0]==0 else 0)
        samples.append(kg)
        sound="weight"+str(kg)
        if kg==0:
            phase=1
            return note("빈 통은 높게 울리고 금세 멎는다. 이제 추를 싣고 달라지는 폭을 잰다.",sound)
        if phase==0:
            return reject("수레 자체의 울림을 아직 모른다. 추를 전부 선반에 놓고 빈 통을 민다.")
        if kg!=8:
            return reject("시험음이 높고 짧다. 하중이 더 필요하다." if kg<8 else "시험음이 너무 낮고 길다. 추를 덜어 낸다.")
        return true
    elif slot==1:
        var edge:=6
        for i in 4:
            var strip: Array=STRIPS[values[i]]
            if edge!=strip[1]:
                return reject("%d번째 띠 앞에서 떨림이 %d칸에서 %d칸으로 뛴다."%[i+1,edge,strip[1]])
            edge=strip[2]
        sound="wet_boots"
        return edge==4
    else:
        sound="roll"
        for i in 3:
            if RAILS[i][values[i]]!=TRACK[i]:
                return reject(["첫 바퀴가 긁힌 홈 밖으로 빠진다.","첫 이음매의 울림이 한 박자 늦다.","종이 울리기 전에 다음 이음매를 넘지 못한다."][i])
        return true
