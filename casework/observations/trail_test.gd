@tool
extends "res://casework/observations/sequence_test.gd"
func move(dx: int,dy: int) -> void:
    if dy: focus=focus^2
    if dx: focus=posmod(focus+dx,rows())


func readout() -> PackedStringArray:
    var count:=rows()-parts.count(rows())
    return PackedStringArray(["A / D  흔적    W / S  줄 이동    F  선택·해제","발길   %d / 4"%count,"짚은 순서가 지도에 남는다. 잘못 짚은 흔적은 한 번 더 눌러 뺀다."])


func feedback() -> String:
    if parts.has(rows()): return "지도에 남은 흔적을 빠짐없이 짚는다."
    if parts[0]!=sample.marks[0]: return "젖은 흙을 처음 밟은 곳에서 자국이 가장 진하다."
    if parts[3]!=sample.marks[3]: return "발끝은 안쪽으로 향한다. 밖으로 나온 자국이 없다."
    return "파란 천이 걸리기 전에 구두가 바닥에 남긴 흔적을 살핀다."
