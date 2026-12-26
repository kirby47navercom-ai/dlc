@tool
extends "res://casework/observations/inspection.gd"
func readout() -> PackedStringArray:
    var memo: String=[
        "전표와 주문서를 한 장씩 포갠다. 결재 도장의 잘린 면을 대조한다.",
        "전표에 남은 반쪽짜리 붉은 원 위에 주문서를 얹는다.",
        "주문서 왼쪽이 탔다. 전표에도 같은 높이에 도장이 있는지 살핀다.",
        "두 도장 조각이 온전한 원을 이룬 칸만 남긴다."
    ][parts[2]]
    return PackedStringArray(["A / D  항목    W  전표    S  주문서    F  선택·해제","대조   %d / 4"%pins(),memo])


func feedback() -> String:
    if parts[2]!=3: return "남은 조각도 얹어 결재인 양쪽을 맞춘다."
    if parts[1]&~sample.rule[0]: return "도장이 반쪽만 찍힌 칸이 섞였다. 탄 자리를 다시 본다."
    return "두 줄에 각각 물건과 처리 지시가 하나씩 있어야 한다."
