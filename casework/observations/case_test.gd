@tool
extends "res://casework/observations/inspection.gd"
## Soot also stains unbroken metal. The test is whether the edge itself ran.
func readout() -> PackedStringArray:
    var note: String=[
        "솔로 재를 털고 옆빛으로 표면을 살핀다.",
        "재 밑에서 드러난 금속을 옆빛으로 비춘다.",
        "그을음이 쇠처럼 보인다. 솔로 털어 낸 뒤 굴곡을 살핀다.",
        "금속이 녹아 흘러내린 곳을 짚는다. 안쪽 바닥도 확인한다."
    ][parts[2]]
    return PackedStringArray(["A / D  부위    W  재 털기    S  옆빛    F  선택·해제","채취   %d / %d"%[pins(),pins(true)],note])


func feedback() -> String:
    if parts[2]!=3: return "그을음은 솔로 털린다. 남은 자국에 옆빛을 비춘다."
    if parts[1]&~sample.rule[0]: return "고른 부분에 평평한 금속이 섞였다. 흘러내려 굳은 가장자리를 찾는다."
    return "위에서 녹아내린 쇠가 어디까지 흘렀는지 훑어본다."
