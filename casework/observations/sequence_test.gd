@tool
extends "res://casework/observations/inspection.gd"
## A trail can be retraced in any order. Removing an earlier pin slides the
## remaining pins together instead of discarding the whole reconstruction.
func _init(spec: Sample) -> void:
    super(spec)
    parts.resize(rows())
    parts.fill(rows())


func _valid(p: PackedInt32Array, _selected: int) -> bool:
    var end:=false
    for i in p:
        if i==rows(): end=true
        elif i>rows() or end or p.count(i)>1: return false
    return true


func move(dx: int,dy: int) -> void:
    focus=posmod(focus+dx+dy,rows())


func place(index: int) -> void:
    _keep()
    focus=index
    var prior:=parts.find(index)
    if prior<0:
        parts[parts.find(rows())]=index
    else:
        parts.remove_at(prior)
        parts.append(rows())


func mark() -> void:
    place(focus)


func solved() -> bool:
    return parts==sample.marks


func readout() -> PackedStringArray:
    var count:=rows()-parts.count(rows())
    return PackedStringArray(["A / D  장면 선택    F  선택·해제","기록   %d / %d"%[count,rows()],"한 번 더 누른 장면은 빠진다. 아래 띠에 놓인 장면도 뺄 수 있다."])


func feedback() -> String:
    if parts.has(rows()): return "남은 조각도 띠에 올려 네 장면을 잇는다."
    if parts[0]!=sample.marks[0]: return "열차가 서기 전에는 승강장에 수레가 들어올 수 없다."
    if parts[3]!=sample.marks[3]: return "열차가 떠난 뒤에는 수레를 안내할 이유가 없다."
    return "수레를 들이기도 전에 수레 안내가 끊길 수 없다."
