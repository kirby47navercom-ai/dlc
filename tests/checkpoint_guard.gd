extends RefCounted
## 일반 입력 검사는 저장 경고가 한 번이라도 발생하면 실패한다.
## 손상·백업 복구를 유도하는 검사는 별도의 SceneTree에서 실행한다.


static func watch(slot: Node) -> void:
    if slot.has_signal(&"save_failed"):
        slot.connect(&"save_failed", reject.bind(slot), CONNECT_ONE_SHOT)


static func reject(slot: Node) -> void:
    push_error("Unexpected save failure at "+str(slot.get_path()))
    slot.get_tree().quit(1)
