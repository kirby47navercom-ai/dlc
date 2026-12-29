@tool
extends RefCounted
## 장치는 수첩과 독립적으로 움직인다. 시간에 맞춰 눌러야 하는 단계는 없다.
const Sample=preload("res://casework/observations/sample.gd")
const COLUMNS=9
const FRAMES=6
const FILM=0
const FIRST=1
const SECOND=2
var sample: Sample
var focus:=0
var parts:=PackedInt32Array()
var running:=false
var history: Array[PackedInt32Array]=[]


func _init(spec: Sample) -> void:
    sample=spec
    match sample.kind:
        "watch": parts=PackedInt32Array([0,0,0]) # 시각, 원인, 0 앞면 · 1 뒷면 · 2 다시 앞면
        "stamp": parts=PackedInt32Array([0,0,0]) # 비추는 방향, 핀, 관찰한 면
        "stencil": parts=PackedInt32Array([0,0,0]) # 구멍판, 종이 맞춤, 찍기
        "sextant": parts=PackedInt32Array([0,0,0]) # 외벽과 돔 각도, 나사 고정 비트
        "spectrum": parts=PackedInt32Array([0,travel(1),0])
        "clock": parts=PackedInt32Array([0,1,2,3]) # 아래 두 비트는 조각, 셋째는 반전
        "film": parts=PackedInt32Array([FRAMES,FRAMES,0]) # 왼쪽부터 두 압정과 영사 위치
        "balance": parts.resize(sample.labels.size())


func rows() -> int:
    if sample.face=="handoff": return 3
    match sample.kind:
        "stamp": return 6
        "stencil": return 1
        "spectrum","film","watch","sextant": return 2
    return sample.labels.size()


func watch_choices(row: int) -> int:
    return sample.rule[0] if row==0 else sample.labels.size()-sample.rule[0]


func snapshot(slot: int) -> Dictionary:
    return {"step":slot,"plate":0,"focus":focus,"values":Array(parts),"sample":sample.kind,"paused":not running}


func restore(saved: Dictionary) -> bool:
    if saved.get("sample")!=sample.kind or saved.get("plate")!=0 or not saved.get("paused") is bool:
        return false
    var raw=saved.get("values")
    if not raw is Array or raw.size()!=parts.size() or typeof(saved.get("focus")) not in [TYPE_INT,TYPE_FLOAT]:
        return false
    if saved.focus<0 or saved.focus>=rows() or saved.focus!=int(saved.focus):
        return false
    if not saved.paused and sample.kind!="film":
        return false
    for v in raw:
        if typeof(v) not in [TYPE_INT,TYPE_FLOAT] or v<0 or v>63 or v!=int(v):
            return false
    var p:=PackedInt32Array(raw)
    if not _valid(p,int(saved.focus)): return false
    parts=p
    running=not saved.paused
    focus=int(saved.focus)
    history.clear()
    return true


func _valid(p: PackedInt32Array, _selection: int) -> bool:
    match sample.kind:
        "watch":
            if p[0]>=watch_choices(0) or p[1]>=watch_choices(1) or p[2]>2:
                return false
        "stamp":
            if p[0]>2 or p[2]>3 or (p[0]==0 and (p[2]!=0 or p[1]!=0)) or (p[0]!=0 and (p[0]&p[2])==0):
                return false
        "sextant":
            if p[0]>=sample.rule[0] or p[1]>=sample.rule[0] or p[2]>3: return false
        "spectrum":
            if p[0]>travel(0) or p[1]>travel(1) or p[2]>3:
                return false
        "stencil":
            if p[0]>1 or p[1]>2 or p[2]>1: return false
        "clock":
            var all_pieces:=0
            for item in p:
                if item>7: return false
                all_pieces|=1<<(item&3)
            if all_pieces!=15: return false
        "film":
            if p[0]>FRAMES or p[1]>FRAMES or p[2]>=FRAMES: return false
        "balance":
            for side in p:
                if side>2: return false
            if sample.rule[1]==1 and (p.has(1) or p.count(2)>1): return false
            if sample.rule[1]==2 and (p.count(1)>1 or p.count(2)>1): return false
    return true


func _keep() -> void:
    var before:=parts.duplicate()
    before.append(focus)
    history.append(before)
    if history.size()>128:
        history.pop_front()


func undo() -> void:
    running=false
    if not history.is_empty():
        parts=history.pop_back()
        focus=parts[-1]
        parts.resize(parts.size()-1)


## An instrument may need one more act before its result can be judged.
func send() -> bool:
    return false


func aim(position: int) -> void:
    if parts[focus]==position: return
    _keep()
    parts[focus]=position
    parts[2]&=~(1<<focus)


func move(dx: int,dy: int) -> void:
    if paired_film():
        if dx:
            seek(posmod(parts[2]+dx,FRAMES))
        return
    if sample.kind=="sextant":
        if dx: focus=0 if dx<0 else 1
        if dy: aim(posmod(parts[focus]+dy,sample.rule[0]))
        return
    if sample.kind=="stamp":
        focus=posmod(focus+dx,6)
        if dy!=0:
            var lamp:=1 if dy<0 else 2
            if parts[0]!=lamp:
                _keep()
                parts[0]=lamp
                parts[2]|=lamp
        return
    if sample.kind=="stencil":
        var offset:=clampi(parts[1]+dy,0,2)
        if dx or offset!=parts[1]:
            _keep()
            parts[0]=posmod(parts[0]+dx,2)
            parts[1]=offset
            parts[2]=0
        return
    if sample.face=="circuit":
        if dx: focus=posmod(focus+dx,rows())
        if dy: place(1 if dy<0 else 2)
        return
    if sample.face=="handoff":
        if dy:
            running=false
            focus=posmod(focus+dy,3)
        elif dx:
            focus=FILM
            seek(posmod(parts[2]+dx,FRAMES))
        return
    if sample.face=="drum" and dy:
        focus = 0 if dy<0 else 1
        return
    focus=posmod(focus+dy,rows())
    if dx==0: return
    match sample.kind:
        "watch":
            _keep()
            parts[focus]=posmod(parts[focus]+dx,watch_choices(focus))
        "spectrum":
            var next:=clampi(parts[focus]+dx,0,travel(focus))
            if next!=parts[focus]:
                _keep()
                parts[focus]=next
        "clock":
            _keep()
            var to:=posmod(focus+dx,4)
            var temp:=parts[to]
            parts[to]=parts[focus]
            parts[focus]=temp
            focus=to
        "film":
            running=false
            _keep()
            advance(dx)
        "balance":
            place(1 if dx<0 else 2)


func mark() -> void:
    if sample.kind=="balance":
        place((parts[focus]+1)%3 if sample.face=="circuit" else 0)
        return
    if sample.kind=="stamp" and parts[0]==0:
        # The first click both lights the sample and marks the actual
        # target, regardless of which material this mount holds.
        _keep()
        parts[0]=1
        parts[2]=1
        parts[1]=1<<focus
        return
    # Repeating a print changes nothing, so it must not take an undo step.
    if sample.kind=="stencil" and parts[2]==1: return
    if sample.face=="drum" and not running and parts[0]==parts[2] and parts[1]==parts[2]: return
    _keep()
    match sample.kind:
        "watch": parts[2]=2 if parts[2]==1 else 1
        "stamp": parts[1]^=1<<focus
        "stencil": parts[2]=1
        "spectrum","sextant": parts[2]^=1<<focus
        "clock": parts[focus]^=4
        "film":
            running=false
            if paired_film():
                # A splice holds the last gesture and the following line. For
                # a shutter the two strips must be exposed simultaneously.
                if parts[0]!=FRAMES or parts[1]!=FRAMES:
                    parts[0]=FRAMES
                    parts[1]=FRAMES
                else:
                    parts[0]=parts[2]
                    parts[1]=paired_frame()
            elif sample.face=="handoff":
                # Keep the old pair of frame IDs in saves. The right-hand pin
                # selects a film frame and the left-hand pin selects a docket row.
                var pin := 1 if focus==FILM else 0
                var position := parts[2] if pin else sample.rule[focus-FIRST]
                parts[pin]=FRAMES if parts[pin]==position else position
            elif sample.face=="drum":
                parts[0]=parts[2]
                parts[1]=parts[2]
            else:
                parts[focus]=FRAMES if parts[focus]==parts[2] else parts[2]


func paired_film() -> bool:
    return sample.face in ["cut","sync"]


func paired_frame() -> int:
    return (parts[2]+1)%FRAMES if sample.face=="cut" else parts[2]


func slip() -> int:
    return sample.rule.find(parts[0])


## A recovered technique is a single action for undo and save purposes.
func overlay_pair(slips: PackedInt32Array) -> void:
    var combined := parts[1]
    for i in slips:
        combined |= 1 << i
    if combined == parts[1] and parts[2] & 1:
        return
    _keep()
    parts[1] = combined
    parts[2] |= 1
    if not parts[0]:
        parts[0] = 1


func pin_interval() -> void:
    running = false
    _keep()
    parts[0] = parts[2]
    parts[1] = mini(parts[2] + 1, FRAMES - 1)


func pin_sound(row: int, frame: int) -> void:
    running=false
    _keep()
    focus=row
    parts[2]=frame
    parts[row]=FRAMES if parts[row]==frame else frame


func seek(frame: int) -> void:
    running=false
    if frame==parts[2]: return
    _keep()
    parts[2]=frame


func advance(step: int) -> void:
    parts[2]=posmod(parts[2]+step,FRAMES)


func pins(target := false) -> int:
    var mask := sample.rule[0] if target else parts[1]
    var count:=0
    for i in 6:
        count+=int((mask&(1<<i))!=0)
    return count


func mask_print() -> int:
    var stencil:=sample.marks[parts[0]]
    var offset:=parts[1]-1
    return (stencil << offset) & 63 if offset>=0 else stencil >> -offset


func travel(row: int) -> int:
    var mask:=sample.marks[row]
    var room:=COLUMNS
    while mask>0:
        room-=1
        mask>>=1
    return room


func holes(row: int) -> int:
    var mask:=sample.marks[row]
    if parts[2]&(1<<row):
        var flipped:=0
        for i in COLUMNS-travel(row):
            flipped=(flipped<<1)|((mask>>i)&1)
        mask=flipped
    return mask<<parts[row]


func exposed() -> int:
    var first:=holes(0)
    var second:=holes(1)
    match sample.rule[0]:
        1: return first^second
        2: return first&~second
    return first&second


func joint(i: int, right: bool) -> int:
    var piece:=parts[i]
    var flip: bool=(piece&4)!=0
    return sample.marks[(piece&3)*2+int(flip!=right)]


func aligned(seam: int) -> bool:
    var incoming:=sample.rule[0] if seam==0 else joint(seam-1,true)
    var outgoing:=sample.rule[1] if seam==4 else joint(seam,false)
    return incoming==outgoing


func place(side: int) -> void:
    if parts[focus]==side or (sample.rule[1]==1 and side==1): return
    _keep()
    if side!=0 and sample.rule[1]<3:
        var old:=parts.find(side)
        if old>=0:
            parts[old]=0
    parts[focus]=side


func load_on(side: int) -> int:
    var total:=sample.rule[0] if side==1 else 0
    for i in parts.size():
        if parts[i]==side: total+=sample.marks[i]
    return total


func solved() -> bool:
    match sample.kind:
        "watch": return parts[2]!=0 and parts[0]==sample.marks[0] and parts[1]==sample.marks[1]
        "stamp": return parts[1]==sample.rule[0] and parts[2]==3
        "stencil": return parts[2]==1 and mask_print()==sample.marks[2]
        "sextant": return parts[2]==3 and parts[0]==sample.marks[0] and parts[1]==sample.marks[1]
        "spectrum": return exposed()==sample.marks[2]
        "clock":
            for i in 5:
                if not aligned(i): return false
            return true
        "film": return parts[0]==sample.marks[0] and parts[1]==sample.marks[1]
        "balance": return parts.size()-parts.count(0)==sample.rule[1] and load_on(1)==load_on(2)
    return false


func feedback() -> String:
    match sample.kind:
        "watch":
            if parts[2]==0: return "뒷판을 열어 태엽이 어떤 상태인지 먼저 확인한다."
            if parts[0]!=sample.marks[0]: return "짧은 바늘로 시를, 긴 바늘로 분을 읽는다."
            return "태엽의 간격과 분침 위 유리의 금을 대조한다."
        "stamp":
            if sample.face=="side_light":
                if parts[2]!=3: return "옆빛과 정면 빛을 모두 비춰 감춰진 획을 살핀다."
                return "비나 기온처럼 날씨를 적은 줄이 섞였거나, 밑글씨가 더 남아 있다."
            if sample.face=="punch":
                if parts[2]!=3: return "겉과 뒤에서 한 번씩 비춘다. 잉크는 뒷빛을 막는다."
                if pins()!=3: return "시험지와 대조할 여백을 세 장 고른다."
                return "겹친 여백 중에 빛이 막히거나 모서리가 어긋난 자리가 있다."
            if sample.face=="notches":
                return "두 빛을 모두 비춰 반원과 쐐기를 겹쳐 본다." if parts[2]!=3 else "반원이 두 줄이고 쐐기가 남은 자리만 채취한다."
            if sample.face=="perforations":
                return "빛을 양쪽에서 비춰 구멍과 인쇄 자국을 확인한다." if parts[2]!=3 else "견본의 구멍 세 개와 도착 표기가 모두 맞아야 한다."
            if parts[2]!=3: return "빛을 양쪽에서 비춰 홈과 밑글자를 모두 살핀다."
            return "다른 종류의 흔적이 섞였거나 빠진 칸이 있다."
        "stencil":
            if not parts[2]: return "먼저 도장을 찍어 어떤 줄이 가려지는지 본다."
            return "×가 남은 줄의 위치를 본다. 도장의 간격과 첫 줄을 대조한다."
        "sextant":
            if parts[2]!=3: return "두 관측창에서 거울 팔을 하나씩 고정한다."
            return "화살촉이 빛의 위쪽 끝을 가리키는지 살핀다."
        "spectrum":
            if exposed()&~sample.marks[2]: return "홈 밖에도 빛이 샌다. 두 판의 끝을 살핀다."
            return "아직 어두운 홈이 있다. 판을 뒤집어 구멍의 간격을 본다."
        "clock":
            if sample.face=="timetable": return "빈칸에 맞지 않는 조각이 있다. 양옆 모양을 다시 살핀다."
            if not aligned(0): return "시작 홈에 첫 조각이 맞지 않는다."
            return "엇갈린 이음새가 있다. 조각의 양끝을 대조한다."
        "film":
            if sample.face=="cut":
                if parts[0]==FRAMES: return "첫인사 직전의 손짓과 그다음 말을 한 번에 묶는다."
                return "손짓 다음에 무슨 말이 이어졌는지 본다. 고정을 풀고 다시 짚는다."
            if sample.face=="sync":
                if parts[0]==FRAMES: return "빛과 압력판을 한 번에 고정한다."
                return "빛과 압력판 중 하나가 어긋났다. 고정을 풀고 두 띠를 함께 본다."
            if sample.face=="signal":
                if parts[0]==FRAMES or parts[1]==FRAMES: return "끊긴 자리와 다시 소리가 난 자리에 핀을 하나씩 꽂는다."
                if parts[0]<sample.marks[0]: return "여기서는 안내가 아직 이어진다. 파형이 끊긴 칸을 찾는다."
                if parts[0]>sample.marks[0]: return "이 칸에선 이미 조용하다. 소리가 끊기는 순간으로 되감는다."
                return "출발 종이 울리기 시작한 칸을 찾는다. 바로 앞은 고요해야 한다."
            if sample.face=="handoff":
                if parts[1]!=sample.marks[1]: return "필름에 시각이 남은 장면을 찾아 핀을 꽂는다."
                if slip()<0: return "필름에 남은 시각과 역 전표의 한 줄을 짝지어 고정한다."
                return "두 기록의 시각이 다르다. 수레에 짐이 더 실린 시점도 대조한다."
            if sample.face=="drum":
                if parts[0]==FRAMES or parts[0]!=parts[1]:
                    return "시쇄 한 장을 먼저 찍는다. 멈춘 채로도 롤러를 돌릴 수 있다."
                if parts[0]<sample.marks[0]: return "활자가 덜 찍혔다. 한 칸 더 돌려 본다."
                return "테두리가 두 겹이다. 인주가 겹치기 전으로 돌려 본다."
            if parts[0]==FRAMES or parts[1]==FRAMES: return "두 필름에 핀을 하나씩 꽂는다."
            if parts[0]==sample.marks[0]: return "위쪽 핀은 맞다. 아래쪽 핀이 현장 기록과 어긋난다."
            if parts[1]==sample.marks[1]: return "아래쪽 핀은 맞다. 위쪽 핀이 현장 기록과 어긋난다."
            return "두 핀이 가리킨 순간과 현장 기록이 맞지 않는다."
        "balance":
            if sample.face=="circuit":
                if parts.has(0): return "세 플러그를 모두 꽂아 두 회로에 전력을 보낸다."
                return "바늘이 가리키는 값이 다르다. 오토의 고정 한 칸도 계산에 넣는다."
            if parts.size()-parts.count(0)!=sample.rule[1]: return "아직 접시에 올릴 시료가 남아 있다."
            return "기울어진 쪽의 값이 더 크다. 접시에 놓인 시료를 바꾼다."
    return ""
