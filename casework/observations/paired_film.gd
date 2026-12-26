@tool
extends "res://casework/observations/inspection.gd"
## A shared playhead synchronizes two independent strips, even when sound
## has not yet returned. Each click stops the film and sets one removable pin.
func readout() -> PackedStringArray:
    var count:="고정   %d / 2" % (int(parts[0]!=FRAMES)+int(parts[1]!=FRAMES))
    var keys:="A / D  한 장씩    W / S  띠    F  핀    R  "+("정지" if running else "재생")
    var memo:="같은 칸은 같은 순간이다. 소리는 파형으로도 읽을 수 있다."
    if sample.face=="treads": memo="아래 띠는 바퀴 자국의 단면이다. 깊게 눌릴수록 짐이 무겁다."
    return PackedStringArray([keys,count,memo])


func feedback() -> String:
    if parts[0]==FRAMES or parts[1]==FRAMES: return "두 필름에 핀을 하나씩 꽂는다."
    if sample.face=="treads":
        if parts[0]!=sample.marks[0]: return "납이 수레를 떠나 저울에 남은 때를 먼저 짚는다."
        if parts[1]<=parts[0]: return "납을 내린 뒤 바퀴 자국이 어떻게 달라졌는지 본다."
        return "들어올 때만큼 깊은 자국이 처음 다시 생긴 칸을 고른다."
    if parts[0]<sample.marks[0]: return "아직 역장의 모습이 필름에 남아 있다."
    if parts[0]>sample.marks[0]: return "손짓이 사라진 첫 칸으로 되감는다."
    return "무음이 이어진 뒤 다시 파형이 솟는 칸을 찾는다."
