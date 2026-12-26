@tool
extends "res://casework/observations/inspection.gd"
## The 8 kg standard is a test load. It never enters the evidence inventory.
func _init(spec: Sample) -> void:
    super(spec)
    parts=PackedInt32Array([0,0]) # tried loads or configurations, last result


func rows() -> int:
    return 3 if sample.kind=="balance" else 2


func _valid(p: PackedInt32Array,_selected: int) -> bool:
    return p[0]<(1<<rows()) and p[1]<=rows() and (p[0]==0 if not p[1] else bool(p[0]&(1<<(p[1]-1))))


func move(dx: int,dy: int) -> void:
    focus=posmod(focus+dx+dy,rows())


func test_with(index: int) -> void:
    if parts[1]!=index+1: _keep()
    focus=index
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
    var logbook:="하나씩 걸어 본다. 8kg은 현장에서 쓰는 시험용 기준추다."
    if parts[1]: logbook=["모자는 안에 든 쇠판과 함께 들린다.","빈 캡슐은 자석에 매달리지 않는다.","8kg 기준추를 걸자 받침에서 떨어지지 않는다."][parts[1]-1]
    return PackedStringArray(["A / D  시료    F  매달기",counter,logbook])
