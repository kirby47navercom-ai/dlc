@tool
extends "res://casework/observations/inspection.gd"
## The two punch holes share a pitch but only the right tip is clipped.
func _init(spec: Sample) -> void:
    super(spec)
    parts=sample.rule.duplicate()


func rows() -> int:
    return 1


func _valid(p: PackedInt32Array,_selected: int) -> bool:
    return p[0]<=4 and p[1]<=2 and p[2]<=1


func slide(point: Vector2i,start: bool) -> bool:
    var chosen:=point.clamp(Vector2i.ZERO,Vector2i(4,2))
    if chosen==Vector2i(parts[0],parts[1]): return false
    if start: _keep()
    parts[0]=chosen.x
    parts[1]=chosen.y
    return true


func finish_slide() -> void:
    if not history.is_empty() and history.back().slice(0,3)==parts: history.pop_back()


func move(dx: int,dy: int) -> void:
    slide(Vector2i(parts[0]+dx,parts[1]+dy),true)


func mark() -> void:
    _keep()
    parts[2]=1-parts[2]


func solved() -> bool:
    return parts==sample.marks


func readout() -> PackedStringArray:
    return PackedStringArray(["A / D  좌우    W / S  상하    F  뒤집기","뒷면" if parts[2] else "앞면","턱끈을 끌거나 화살표를 누른다. 구멍이 같은 간격이어도 모서리가 다를 수 있다."])


func feedback() -> String:
    if parts[0]!=sample.marks[0] or parts[1]!=sample.marks[1]:
        return "종이와 턱끈의 마름모가 어긋난다. 아래쪽 꼭짓점을 맞춘다."
    return "윗귀가 잘린 구멍이 서로 반대쪽에 있다. 턱끈을 뒤집어 비교한다."
