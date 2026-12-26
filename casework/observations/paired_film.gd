@tool
extends "res://casework/observations/inspection.gd"
## A shared playhead synchronizes two independent strips, even when sound
## has not yet returned. Each click stops the film and sets one removable pin.
func readout() -> PackedStringArray:
    var count:="고정   %d / 2" % (int(parts[0]!=FRAMES)+int(parts[1]!=FRAMES))
    var keys:="A / D  한 장씩    W / S  띠    F  핀    R  "+("정지" if running else "재생")
    var memo:="같은 칸은 같은 순간이다. 소리는 파형으로도 읽을 수 있다."
    return PackedStringArray([keys,count,memo])


func feedback() -> String:
    if parts[0]==FRAMES or parts[1]==FRAMES: return "두 필름에 핀을 하나씩 꽂는다."
    if parts[0]<sample.marks[0]: return "아직 역장의 모습이 필름에 남아 있다."
    if parts[0]>sample.marks[0]: return "손짓이 사라진 첫 칸으로 되감는다."
    return "무음이 이어진 뒤 다시 파형이 솟는 칸을 찾는다."
