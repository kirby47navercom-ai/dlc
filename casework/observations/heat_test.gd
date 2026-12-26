@tool
extends "res://casework/observations/inspection.gd"
func _init(spec: Sample) -> void:
    super(spec)
    # probe in use, cast lifted, cast position, mirrored, cold contact
    parts=PackedInt32Array([0,0,0,0,0])


func rows() -> int:
    return sample.rule.size()


func _valid(p: PackedInt32Array, selected: int) -> bool:
    if p[0]>=rows() or p[2]>=rows(): return false
    if p[1]==0:
        return selected==p[0] and p[2]==0 and p[3]==0 and (p[4]==0 or (p[4]==1 and p[0]!=sample.marks[0]))
    return p[1]==1 and p[3]<=1 and p[4]==0 and selected==p[2] and p[0]==sample.marks[0]


func move(dx: int,dy: int) -> void:
    position_lens(posmod(focus+dx+dy,rows()))


func position_lens(index: int) -> void:
    if focus==index: return
    _keep()
    focus=index
    parts[2 if parts[1] else 0]=index
    parts[4]=0


func mark() -> void:
    if parts[4]: return
    _keep()
    if parts[1]:
        parts[3]^=1
    elif parts[0]==sample.marks[0]:
        parts[1]=1
        focus=parts[2]
    else: parts[4]=1


func solved() -> bool:
    return parts[1]==1 and parts[2]==sample.marks[1] and parts[3]==1


func feedback() -> String:
    if not parts[1]:
        if parts[0]==sample.marks[0]: return "열기가 남아 있다. 이 자리에서 문양을 본뜬다."
        return "금속 표면이 식었다. 열감 렌즈의 눈금이 가장 높아지는 곳을 찾는다."
    if parts[2]!=sample.marks[1]: return "본과 인주의 테두리가 어긋난다. 두 원을 포갠다."
    return "두 소용돌이가 반대로 감긴다. 종이에 찍히면 어느 쪽이 될까?"


func readout() -> PackedStringArray:
    if not parts[1]:
        return PackedStringArray(["A / D  열감 렌즈    F  본뜨기","잔열   %d / 5"%sample.rule[focus],feedback() if parts[4] else "주형에서 식지 않은 곳을 찾아 본을 뜬다."])
    return PackedStringArray(["A / D  본 이동    F  뒤집기","뒷면" if parts[3] else "앞면","송장의 붉은 자국과 푸른 본의 테두리와 소용돌이를 겹친다."])
