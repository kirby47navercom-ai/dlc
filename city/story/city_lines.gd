extends Node
## 자식 노드는 하역 골목부터 의회 탑까지 사건 순서대로 둔다.
## 화자 이름과 대사를 | 로 나눠 한 줄에 한 마디씩 적는다.

@export_group("우체국에 남은 기록")
@export_multiline var delivery: String
## 펀치 자국이 신호임을 밝혔을 때 게시판 쪽지에 대한 오토의 반응.
@export var delivery_signal: String
@export_multiline var safe: String

@export_group("마지막 도장 이후")
@export_multiline var finale: String
@export_multiline var square: String
@export_multiline var repair: String
@export_multiline var bench: String

@export_group("반송 의뢰")
@export var archive: String
@export var hypothesis: PackedStringArray
@export var findings: PackedStringArray
@export_multiline var understood: String
@export_group("첫 현장의 물증")
@export var proof_prompt: String
@export var proof_question: String
@export var proof_names: PackedStringArray
@export var proof_wrong: PackedStringArray


func conclusion(record: Node) -> int:
    if record.level == 7:
        return 3
    if record.has("5:asked"):
        return 2
    return 1 if record.has("4:won") or record.growth.research.proved("punch") else 0


func _reply(original: String, reply: String, at := 1) -> String:
    var lines := original.split("\n")
    if not reply.is_empty() and at < lines.size():
        lines[at] = reply
    return "\n".join(lines)


## 수집 순서와 사건 진행은 서로 다를 수 있다. 이미 입증한 사실로만 반응을 고른다.
func collectible(record: Node, district: int, id: String) -> String:
    var chapter := get_child(district)
    var evidence = record.growth.research
    var returned: bool = record.has("6:won") or record.level == 7
    match id:
        "echo":
            var other := "2:echo" if district == 1 else "1:echo"
            return _reply(chapter.echo, chapter.echo_pair) if record.has(other) else chapter.echo
        "diary":
            var known: bool = evidence.proved("diary") or record.has("5:won")
            if district == 0 and (known or record.has("2:diary")):
                return _reply(chapter.diary, chapter.diary_known)
            if district == 2 and known:
                return _reply(chapter.diary, chapter.diary_known)
            if district == 3 and record.has("5:won"):
                return _reply(chapter.diary, chapter.diary_known, 2)
            return chapter.diary
        "delivery":
            return _reply(delivery, delivery_signal, 2) if conclusion(record) > 0 else delivery
        "safe":
            return safe
        "heat":
            if (district == 1 and returned) or (district == 2 and evidence.proved("cart")):
                return _reply(chapter.journal, chapter.journal_known)
            return chapter.journal
        "chest":
            if district == 0 and returned:
                return _reply(chapter.bonus, chapter.bonus_returned)
            return chapter.bonus
    return ""
