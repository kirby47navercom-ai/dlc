@tool
extends "res://casework/observations/inspection.gd"
## 첫 골목. 별도의 수치 암호 없이 손으로 건드린 물건의 상태를 보관한다.
const KINDS = ["magnet","lamps","address","joints","pulse"]


func _init(spec: Sample) -> void:
    super(spec)
    match sample.kind:
        "magnet","address": parts=PackedInt32Array([0,0]) # 현재 접촉, 살펴본 자리
        "lamps": parts=sample.rule.duplicate()
        "joints": parts=PackedInt32Array([0,0,0]) # 밸브가 열리면 0, 닫히면 1
        "pulse": parts=PackedInt32Array([0,0]) # 투입 여부, 지목한 접점(0은 미선택)


func _valid(p: PackedInt32Array, selection: int) -> bool:
    match sample.kind:
        "magnet","address":
            return p[0]<2 and p[1]<8 and (not p[0] or (p[1] & (1<<selection))!=0)
        "lamps": return p[0]<=4 and p[1]<=4
        "joints": return p[0]<2 and p[1]<2 and p[2]<2
        "pulse": return p[0]<2 and (p[1]==0 or (p[0]==1 and p[1]==selection+1))
    return false


func examine(index: int) -> void:
    if index==focus and parts[0]: return
    _keep()
    focus=index
    parts[0]=1
    parts[1]|=1<<index


func direct(index: int, position: int) -> void:
    position=clampi(position,0,4)
    if parts[index]!=position: _keep()
    focus=index
    parts[index]=position


func contact(index: int) -> void:
    var chosen := index+1 if parts[0] else 0
    if chosen!=parts[1]: _keep()
    focus=index
    parts[1]=chosen


func move(dx: int,dy: int) -> void:
    match sample.kind:
        "magnet","address":
            var step := dx if sample.kind=="magnet" else dx+dy
            if step:
                if parts[0]: _keep()
                parts[0]=0
                focus=posmod(focus+step,rows())
            elif dy>0:
                examine(focus)
            elif dy<0 and parts[0]:
                _keep()
                parts[0]=0
        "lamps":
            if dy: focus=1-focus
            if dx: direct(focus,parts[focus]+dx)
        "joints": focus=posmod(focus+dx+dy,rows())
        "pulse": contact(0 if dx+dy<0 else 1)


func mark() -> void:
    match sample.kind:
        "magnet","address": examine(focus)
        "joints":
            _keep()
            parts[focus]^=1
        "pulse":
            if not parts[0] or parts[1]: _keep()
            parts[0]=1
            parts[1]=0


func pressure() -> int:
    # 두 지관은 새고, 가운데는 본관이라 잠그면 계기가 움직이지 않는다.
    if parts[1]: return 0
    return parts[0]+parts[2]


func solved() -> bool:
    match sample.kind:
        "magnet","address": return parts[0]==1 and focus==sample.marks[0]
        "joints","lamps": return parts==sample.marks
        "pulse": return parts[0]==1 and parts[1]==sample.marks[0]+1
    return false


func feedback() -> String:
    match sample.kind:
        "magnet":
            if not parts[0]: return "자석을 가까이 대고 들리는 곳이 있는지 본다."
            if focus==0: return "천은 자석 쪽으로 움직이지 않는다."
            return "장식은 빛을 반사할 뿐 자석에 끌리지 않는다."
        "lamps":
            if parts[0]!=parts[1]: return "두 빛줄기가 서로 다른 곳을 비춘다. 종이 위의 빛을 한곳에 모은다."
            return "빛은 모였다. 인주가 가장 짙은 가운데로 두 빛을 옮긴다."
        "address":
            if not parts[0]: return "인쇄된 줄에 돋보기를 대고 밑글자를 읽는다."
            if focus==0: return "무게는 의뢰장과 같다. 짐이 어디로 가는지 적힌 줄을 찾는다."
            return "기밀은 화물 분류다. 보내는 곳의 이름을 찾는다."
        "joints":
            if parts[1]: return "본관이 막혀 바늘이 떨어졌다. 관이 그대로 이어진 곳은 연다."
            return "김이 새는 곳이 남았다. 가느다란 지관을 살핀다."
        "pulse":
            if not parts[0]: return "빈 캡슐을 넣어 압력 스위치를 누른다."
            if not parts[1]: return "신호가 닿은 접점을 하나 고른다."
            return "이 접점은 그대로다. 압력계에서 뻗은 배선을 끝까지 따라간다."
    return ""
