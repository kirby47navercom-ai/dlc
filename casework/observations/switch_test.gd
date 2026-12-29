@tool
extends "res://casework/observations/inspection.gd"
var _traced := false


func retain_times() -> void:
    _traced=true


## A wheel track leads to a slip. The saved selection on the paper is
## independent of the lever detent, including when undo reopens the points.
func _init(spec: Sample) -> void:
    super(spec)
    parts=PackedInt32Array([0,0,0,0]) # switch, slip unfolded, columns selected, lever caught


func rows() -> int:
    return 3


func _valid(p: PackedInt32Array, selected: int) -> bool:
    if p[1]==0: return p[0]==selected and p[2]==0 and (not p[3] or (p[3]==1 and selected!=sample.marks[0]))
    return p[1]==1 and p[0]==sample.marks[0] and p[2]<8 and not p[3]


func move(dx: int, dy: int) -> void:
    select(posmod(focus+dx+dy,rows()))


func select(index: int) -> void:
    if focus==index: return
    if not parts[1]:
        _keep()
        parts[0]=index
        parts[3]=0
    focus=index


func mark() -> void:
    if not parts[1]:
        if parts[0]!=sample.marks[0]:
            if not parts[3]: _keep()
            parts[3]=1
            return
        _keep()
        parts[1]=1
        if _traced:
            # Nora compared the two times, not the handwriting or the seals.
            parts[2]=1
            focus=1
        else:
            focus=0
    else:
        _keep()
        parts[2]^=1<<focus


func solved() -> bool:
    return parts[1]==1 and parts[2]==sample.marks[1]


func feedback() -> String:
    if not parts[1]:
        if parts[0]==sample.marks[0]: return "두 줄이 이어졌다. 전환기를 내려 바퀴에 걸린 종이를 꺼낸다."
        return "바퀴 하나가 먼지 자국을 벗어난다. 바깥쪽 자국도 함께 살핀다."
    if parts[2]&4: return "두 도장의 흠집은 같은 자리에 있다. 손으로 쓴 획을 대조한다."
    return "추가로 짐을 실은 줄에서 첫 줄과 필체가 다른 칸을 모두 짚는다."


func readout() -> PackedStringArray:
    if not parts[1]:
        return PackedStringArray(["A / D  분기    F  전환기 내리기","출구   %s"%["가","나","다"][focus],feedback() if parts[3] else "수레 바퀴 두 줄이 나란히 이어지는 출구를 찾아 전환기를 내린다."])
    return PackedStringArray(["A / D  항목    F  선택·해제","하차 전표 대조","둘째 줄에서 첫 줄과 필체가 달라진 칸을 전부 표시한다."])
