extends "res://reconstruction/devices/instrument.gd"
## 발이 향한 곳과 몸이 밀린 곳을 분리하고 파문이 처음 생긴 때까지 역산한다.
const SEDIMENT := [0,0,1,2,2,2,1,1,0,4,6,6,4,0,0]
const FRINGE := [4,3,1,2,5,1,4,2]


func initial() -> Array:
    return [[4,4,0],[0,0,1],[0,0,0]][slot]


func valid() -> bool:
    return values[0]<8 and values[1]<(2 if slot==2 else 8) and values[2]<2


func rows() -> Array:
    match slot:
        0: return [["앞코","%d칸"%values[0]],["뒤꿈치","%d칸"%values[1]],["이동 방향","하류 쪽" if values[2] else "상류 쪽"]]
        1: return [["작은 부츠","%d박 전"%values[0]],["큰 구두","%d박 전"%values[1]],["먼저 닿은 발","큰 구두" if values[2] else "작은 부츠"]]
        _: return [["찢긴 가죽","오른쪽 %d칸"%values[0]],["안감","뒤집음" if values[1] else "그대로"],["당긴 쪽","큰 구두" if values[2] else "작은 부츠"]]


func threads() -> Array:
    var out:=[]
    for i in 8:
        var from:=posmod(i-int(values[0]),8)
        out.append(FRINGE[7-from if values[1] else from])
    return out


func chart() -> Dictionary:
    if slot==0:
        return {"kind":"soil","surface":SEDIMENT,"measure":values,
            "footer":"상류   ←   발끝                                      뒤꿈치   →   하류"}
    if slot==1:
        return {"kind":"wavefront","time":values,"footer":"같은 시각의 파문   ·   중심에서 바깥으로 한 박에 한 칸"}
    return {"kind":"fibre","first":[3,2,4,2,5,1,4,5],"second":threads(),"pull":values[2],
        "footer":"왼쪽   작은 부츠    /    가죽 폭 6칸    /    오른쪽   큰 구두"}


func turn(n:int) -> void:
    cycle(cursor,n,2 if cursor==2 or slot==2 and cursor==1 else 8)


func verify() -> bool:
    match slot:
        0:
            if values[0]!=SEDIMENT[4] or values[1]!=SEDIMENT[11]:
                return reject("발끝과 뒤꿈치 아래의 가장 깊은 점까지 막대를 내린다.")
            return values[2]==1 or reject("앞코로 딛지 않고 뒤꿈치에 체중을 실었다. 흙이 솟은 쪽은 하류다.")
        1:
            sound="wake"
            if values[0]!=4 or values[1]!=3:
                return reject("두 물결을 되감으면 맨 안쪽 고리가 신발 아래에서 사라져야 한다.")
            return values[2]==0 or reject("더 오래 번진 쪽이 먼저 닿았다. 한 박자의 차이가 난다.")
        _:
            var evidence:Array=chart().first
            var seam:=threads()
            for i in 8:
                if evidence[i]+seam[i]!=6:
                    return reject("가죽의 %d번째 결에서 틈이 벌어지거나 겹쳤다. 뒤집어 살펴도 된다."%(i+1))
            return values[2]==1 or reject("보풀 끝이 뻗은 쪽에 작은 부츠가 없다. 큰 구두 자국을 살핀다.")
