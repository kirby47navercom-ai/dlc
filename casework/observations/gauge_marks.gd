@tool
extends "res://casework/observations/inspection.gd"
## The oblique lamp catches gouges. Direct light sorts fresh shavings from rust.
func readout() -> PackedStringArray:
    var notice: String=[
        "옆빛에서 흠집을, 정면 빛에서 입자를 관찰한다.",
        "홈이 길게 패인 표본을 기억하고 빛의 방향을 바꾼다.",
        "빛이 흩어지는 자리에서 옆빛으로 긁힌 결도 확인한다.",
        "두 흔적을 모두 갖춘 표본에 핀을 꽂는다."
    ][parts[2]]
    return PackedStringArray(["A / D  표본    W / S  조명    F  선택·해제","채취   %d / %d" % [pins(),pins(true)],notice])


func feedback() -> String:
    if parts[2]!=3: return "옆빛과 정면 빛을 한 번씩 비춰 갈린 결에 쇳가루가 남았는지 본다."
    if not parts[1]: return "긴 홈을 따라 새 쇳가루가 모인 자리 두 곳에 핀을 꽂는다."
    for i in 6:
        if not parts[1]&(1<<i): continue
        if not sample.marks[i]&1: return "매끈한 표본에도 가루가 묻었다. 제동을 걸었다면 선로가 함께 긁혔을 것이다."
        if not sample.marks[i]&2: return "긁힌 홈에 녹이 슬었다. 새로 갈린 가루는 반짝인다."
    return "같은 결에 쇳가루가 빛나는 자리가 더 있다."
