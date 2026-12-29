@tool
extends "res://casework/observations/inspection.gd"
## The 8 kg standard is a test load. It never enters the evidence inventory.
func _init(spec: Sample) -> void:
    super(spec)
    parts=PackedInt32Array([0,0]) # tried loads or configurations, last result
    if _predicts(): parts.append(0) # one base-3 digit per load: none, lifts, stays


func _predicts() -> bool:
    return sample.kind=="balance"


## A save from before the predictions keeps every load it already tested.
func restore(saved: Dictionary) -> bool:
    var raw=saved.get("values")
    if _predicts() and raw is Array and raw.size()==2 and typeof(raw[0]) in [TYPE_INT,TYPE_FLOAT]:
        var notes:=0
        for i in rows():
            if int(raw[0])&(1<<i): notes+=result(i)*_digit(i)
        saved=saved.duplicate()
        saved.values=raw+[notes]
    return super(saved)


func rows() -> int:
    return 3 if sample.kind=="balance" else 2


func _valid(p: PackedInt32Array,_selected: int) -> bool:
    if _predicts():
        if p[2]>=27: return false
        for i in rows():
            if p[0]&(1<<i) and p[2]/_digit(i)%3==0: return false
    return p[0]<(1<<rows()) and p[1]<=rows() and (p[0]==0 if not p[1] else bool(p[0]&(1<<(p[1]-1))))


func move(dx: int,dy: int) -> void:
    if not _predicts():
        focus=posmod(focus+dx+dy,rows())
        return
    focus=posmod(focus+dx,rows())
    if dy: predict(1 if dy<0 else 2)


func _digit(index: int) -> int:
    return [1,3,9][index]


## 1 lifts, 2 stays.
func result(index: int) -> int:
    return 1 if sample.rule[index]==0 else 2


func predicted(index: int) -> int:
    return parts[2]/_digit(index)%3


## The note is final once the load has been hung.
func predict(side: int) -> void:
    if checked(focus) or predicted(focus)==side: return
    _keep()
    parts[2]+=(side-predicted(focus))*_digit(focus)


func test_with(index: int) -> void:
    focus=index
    if _predicts() and not predicted(index): return
    if parts[1]!=index+1: _keep()
    parts[0]|=1<<index
    parts[1]=index+1


func mark() -> void:
    test_with(focus)


func load_on(side: int) -> int:
    if not parts[1]: return 0
    return 1 if side==1 else 1+sample.rule[parts[1]-1]


func checked(index: int) -> bool:
    return (parts[0]&(1<<index))!=0


func solved() -> bool:
    return parts[0]==sample.marks[0]


func feedback() -> String:
    if _predicts() and not predicted(focus): return "걸기 전에 들릴지 남을지 먼저 적는다."
    if sample.kind=="pipe":
        if not parts[1]: return "압력을 보내 두 관에서 각각 무엇이 올라가는지 본다."
        return "관이 막혔을 수도 있다. 두 통의 자리를 바꾸고 다시 압력을 보낸다."
    if not checked(0): return "쇠판이 든 모자가 실제로 붙어 있어야 힘을 비교할 수 있다."
    if not checked(2): return "진짜 짐 대신 8kg 기준추를 걸어 본다."
    return "압력 없이 자석만으로 빈 캡슐이 뜨는지도 시험한다."


func readout() -> PackedStringArray:
    var done:=0
    for i in rows(): done+=int(checked(i))
    var counter:="시험   %d / %d"%[done,rows()]
    if sample.kind=="pipe":
        var report:="압력을 보내 어느 통이 뜨는지 본다."
        if parts[1]!=0: report="빈 통만 올랐다. 다른 관에서도 같은지 본다."
        if solved(): report="관을 바꿔도 기준추가 든 통은 움직이지 않는다."
        return PackedStringArray(["A / D  통 바꾸기    F  압력 보내기",counter,report])
    var logbook:="걸기 전에 들릴지 남을지 먼저 적는다."
    if checked(focus):
        var right: bool=predicted(focus)==result(focus)
        logbook=(["모자는 안에 든 쇠판과 함께 들린다.","빈 캡슐은 자석에 매달리지 않는다.","8kg 기준추를 걸자 받침에서 떨어지지 않는다."] if right
            else ["모자 챙 속 쇠판이 자석에 딱 붙었다.","빈 통은 가벼워도 자석에 붙지 않는다.","8kg도 못 든다. 사람이 딸려 올라갔을 리 없다."])[focus]
    elif predicted(focus): logbook="적은 대로 되는지 매달아 본다."
    return PackedStringArray(["A / D  시료    W / S  들린다·남는다    F  매달기",counter,logbook])
