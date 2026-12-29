@tool
extends "res://casework/observations/inspection.gd"
## Only adjacent trace heights matter. A record cannot be turned upside down.
const EMPTY:=4


func _init(spec: Sample) -> void:
    super(spec)
    parts=PackedInt32Array([0,1,2,3,EMPTY])


func rows() -> int:
    return 4


func keep_rise() -> void:
    # The thermal rubbing is the strip climbing from 1 to 6. The other
    # pieces still have to fit at both ends. X restores an untouched table.
    _keep()
    parts[0]=2
    parts[2]=0
    focus=2


func _valid(p: PackedInt32Array,_selection: int) -> bool:
    if p[4]>EMPTY: return false
    for value in 4:
        if value not in p.slice(0,4): return false
    return true


func move(dx: int,dy: int) -> void:
    focus=posmod(focus+dx+dy,rows())


func pick(index: int) -> void:
    _keep()
    focus=index
    var hand:=parts[4]
    if hand==EMPTY:
        parts[4]=index
    else:
        var other:=parts[index]
        parts[index]=parts[hand]
        parts[hand]=other
        parts[4]=EMPTY


func mark() -> void:
    pick(focus)


func connected_end(i: int) -> bool:
    var left:=sample.marks[0] if i==0 else sample.rule[parts[i-1]*2+1]
    var right:=sample.marks[1] if i==4 else sample.rule[parts[i]*2]
    return left==right


func solved() -> bool:
    if parts[4]!=EMPTY: return false
    for i in 5:
        if not connected_end(i): return false
    return true


func readout() -> PackedStringArray:
    var joins:=0
    for i in 5: joins+=int(connected_end(i))
    return PackedStringArray(["A / D  조각    F  집기·놓기","이음새   %d / 5"%joins,"바꿀 조각을 두 장 고른다. 같은 조각을 다시 짚으면 내려놓는다." if parts[4]==EMPTY else "두 번째 조각을 골라 자리를 바꾼다."])


func feedback() -> String:
    if parts[4]!=EMPTY: return "손에 든 조각을 먼저 내려놓는다."
    if not connected_end(4): return "지금의 잔열은 맨 오른쪽 화살표에 찍혀 있다. 같은 높이의 끝을 찾는다."
    if not connected_end(0): return "첫 기록이 어제 저녁 눈금에서 시작하지 않는다."
    return "선이 수직으로 끊긴 곳이 있다. 경사가 달라도 맞닿은 끝은 같은 높이다."
