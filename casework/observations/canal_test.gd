@tool
extends "res://casework/observations/inspection.gd"
## The first sheet records gaps left by the ink pass. The second keeps both
## endpoint relays locked and sends the letter as far as the route allows.
const PLANKS := 0b01011
const DOORS := 0b10100
var routing: bool


func _init(spec: Sample) -> void:
    super(spec)
    routing = spec.kind=="mirror"
    # Compared layers and marks persist across both diagrams of sheet one.
    # Sheet two stores the middle relays separately (0 = pixels, 1 = ink).
    # Then the place where the last letter stopped (0 = never sent) and
    # whether it is still waiting, has stopped there, or stopped there again.
    parts = PackedInt32Array([0,1,0,0]) if routing else PackedInt32Array([0,0,0])


## A save from before the letter was sent by hand keeps both relays.
func restore(saved: Dictionary) -> bool:
    var raw=saved.get("values")
    if routing and raw is Array and raw.size()==2:
        saved=saved.duplicate()
        saved.values=raw+[0,0]
    return super(saved)


func rows() -> int:
    return 2 if routing else 5


func _valid(p: PackedInt32Array, _selected: int) -> bool:
    if routing: return p[0]<=1 and p[1]<=1 and p[2]<=6 and p[3]<=2 and (p[2]>0 or p[3]==0)
    return p[0]<=1 and p[1]<32 and p[0]<=p[2] and p[2]<=1


func move(dx: int, dy: int) -> void:
    if routing:
        focus=posmod(focus+dx+dy,rows())
    elif dx:
        focus=posmod(focus+dx,rows())
    elif dy and parts[0]!=int(dy>0):
        _keep()
        parts[0]=int(dy>0)
        parts[2]=1


func mark() -> void:
    _keep()
    if routing:
        parts[focus]^=1
        parts[3]=0
    else:
        parts[1]^=1<<focus


func marked(i: int) -> bool:
    return not routing and parts[1]&(1<<i)!=0


func layer(i: int) -> int:
    if not routing: return parts[0]
    if i<2: return 0
    if i==4: return 1
    return parts[i-2]


func stop() -> int:
    for i in 5:
        var door := (1<<i)&DOORS != 0
        if bool(layer(i))!=door: return i
    return 5


## Walk the letter from the first terminal. False when it has already arrived.
func send() -> bool:
    if not routing or solved(): return false
    _keep()
    var end:=stop()+1
    parts[3]=2 if parts[2]==end else 1
    parts[2]=end
    return true


## Where the letter lies now: -1 beside the first terminal.
func rests() -> int:
    return stop() if parts[3] else -1


func solved() -> bool:
    if routing: return parts[3]>0 and stop()==5
    return parts[2]==1 and parts[1]==PLANKS


func feedback() -> String:
    if routing:
        if not parts[3]: return "2·3번 단말기를 맞춘 뒤 1번에서 우편물을 보낸다."
        if stop()==2 and parts[3]==2: return "토비   “거긴 수문 자리예요. 막힌 쪽이라 저도 돌아갔습니다.”"
        return "첫 번째 문 앞에서 멎었다. 문 안쪽의 빗장을 살핀다." if stop()==2 else "물 위에서 길이 끊겼다. 긴 발판이 있던 자리를 살핀다."
    if parts[2]==0: return "두 도면을 모두 살핀 뒤, 사라지는 발판만 표시한다."
    if parts[1]&DOORS: return "문틀은 두 도면에 모두 남는다. 사라지는 발판을 찾는다."
    return "계단의 짧은 발판도 하나씩 표시한다."


func readout() -> PackedStringArray:
    if routing:
        return PackedStringArray(["A / D  단말기    F  화면 전환","단말기   %d"%(focus+2),
            "우편물이 보관소에 닿았다." if solved() else feedback(),"검증" if solved() else "보내기"])
    var count:=0
    for i in rows():
        count+=int(marked(i))
    return PackedStringArray(["A / D  위치    W / S  도면    F  표시·해제","발판 표시   %d / 3"%count,
        "표시한 발판을 따라 길이 이어진다." if solved() else "도면을 바꿔도 표시한 자리는 그대로 남는다."])
