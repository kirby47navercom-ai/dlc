@tool
extends "res://casework/observations/inspection.gd"
func _init(spec: Sample) -> void:
    super(spec)
    # Standard on the tray, legend chosen to complete the surviving ledger column.
    parts=PackedInt32Array([0,0])


func rows() -> int:
    return sample.rule.size()


func _valid(p: PackedInt32Array,_selection: int) -> bool:
    return p[0]<rows() and p[1]<=sample.labels.size()


func weigh(index: int) -> void:
    if parts[0]==index: return
    _keep()
    parts[0]=index


func column(index: int) -> void:
    _keep()
    focus=index
    parts[1]=0 if parts[1]==index+1 else index+1


func move(dx: int,dy: int) -> void:
    if dx: weigh(posmod(parts[0]+dx,rows()))
    if dy: focus=posmod(focus+dy,sample.labels.size())


func mark() -> void:
    column(focus)


func load_on(side: int) -> int:
    return sample.rule[parts[0]] if side==1 else sample.marks[0]


func solved() -> bool:
    return load_on(1)==load_on(2) and parts[1]==sample.marks[1]+1


func feedback() -> String:
    if load_on(1)>load_on(2): return "표준추 쪽이 낮다. 더 가벼운 추를 올린다."
    if load_on(2)>load_on(1): return "납이 있는 쪽이 무겁다. 더 무거운 추를 올린다."
    if not parts[1]: return "수평이 맞았다. 장부에 남은 단위로 항목 이름을 복원한다."
    return "kg이 어떤 값을 적을 때 쓰는 단위인지 생각한다."


func readout() -> PackedStringArray:
    var level:="수평" if load_on(1)==load_on(2) else "표준추가 무겁다" if load_on(1)>load_on(2) else "납이 무겁다"
    return PackedStringArray(["A / D  표준추    W / S  항목    F  선택·해제",level,"장부에는 한 칸밖에 없다. 납덩이와 원래 짐의 무엇만 같으면 됐을까?"])
