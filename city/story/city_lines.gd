extends Node
## 자식 노드는 하역 골목부터 의회 탑까지 사건 순서대로 둔다.
## 화자 이름과 대사를 | 로 나눠 한 줄에 한 마디씩 적는다.

@export_group("우체국에 남은 기록")
@export_multiline var delivery: String
@export_multiline var weigh_first: String
## 펀치 자국이 신호임을 밝혔을 때 게시판 쪽지에 대한 오토의 반응.
@export var delivery_signal: String
@export_multiline var safe: String
@export var delivery_closed: String
@export var safe_closed: String
@export var safe_note: String
@export var cart_return: String
@export var fetch_type: String

@export_group("마지막 도장 이후")
## finale 안에서 노라가 떨어진 태엽을 받는 줄. 0이면 금속음을 끈다.
@export_range(0, 32) var spring_line := 7
## 토비가 찾은 이름과 오토의 태엽 소리에 집중하는 대사 수.
@export_range(0, 16) var archive_lines := 3
## 광장에서 클라라가 구름 사이를 가리키는 줄. 도착 인사는 세지 않는다.
@export_range(1, 32) var clara_line := 4
## 편집기가 멎은 뒤 원본 지시서를 회수하는 지점. 0이면 생략한다.
@export_range(0, 32) var dispatch_after := 2
@export_multiline var finale: String
@export_multiline var arrival: String
@export_multiline var square: String
@export var winding: PackedStringArray
@export_multiline var repair: String
## 중앙역부터 지하 수로까지, 주민에게 직접 건넬 기록을 순서대로 둔다.
@export var copies: PackedStringArray
## 받을 사람의 이름 대신 적는 단서. copies와 같은 순서다.
@export var addresses: PackedStringArray
@export var delivered: String
@export_multiline var bench: String
@export_multiline var quiet_bench: String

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
    var lines := _collectible(record, district, id)
    if not carrying_otto(record):
        return lines
    # 노라가 직접 읽어야 하는 물증은 별도 원고를 쓴다. 원래 대화와 회상은 보존한다.
    match id:
        "chest":
            if chapter.quiet_bonus:
                return chapter.quiet_bonus
        "echo":
            if chapter.quiet_echo:
                return chapter.quiet_echo
        "heat":
            if chapter.quiet_journal and (not chapter.journal_reply_proof or record.growth.research.proved(chapter.journal_reply_proof)):
                return chapter.quiet_journal
        "diary":
            if chapter.quiet_diary:
                return chapter.quiet_diary
    return without_otto(lines)


func carrying_otto(record: Node) -> bool:
    return record.has("6:won") and record.level < 7


func without_otto(lines: String) -> String:
    var remaining := PackedStringArray()
    for line in lines.split("\n", false):
        if line.get_slice("|",0) != "부엉이":
            remaining.append(line)
    return "\n".join(remaining)


func _collectible(record: Node, district: int, id: String) -> String:
    var chapter := get_child(district)
    var evidence = record.growth.research
    var returned: bool = record.has("6:won") or record.level == 7
    match id:
        "echo":
            if district == 0 and conclusion(record) >= 2:
                return _reply(chapter.echo, chapter.echo_known)
            if district == 6 and not evidence.proved("reverse") and not returned:
                return chapter.echo_pending
            var other := "2:echo" if district == 1 else "1:echo"
            return _reply(chapter.echo, chapter.echo_pair) if record.has(other) else chapter.echo
        "diary":
            var known: bool = evidence.proved("diary") or record.has("5:won")
            if district == 0 and (known or record.has("2:diary")):
                return _reply(chapter.diary, chapter.diary_known)
            if district in [1, 2] and known:
                return _reply(chapter.diary, chapter.diary_known)
            if district == 3 and record.has("5:won"):
                return _reply(chapter.diary, chapter.diary_known, 2)
            return chapter.diary
        "delivery":
            var notice := _reply(delivery, delivery_signal, 2) if conclusion(record) > 0 else delivery
            return _reply(notice, delivery_closed, 3) if record.level == 7 else notice
        "safe":
            return _reply(safe, safe_closed, 3) if record.level == 7 else safe
        "heat":
            var reading: String = chapter.journal
            if chapter.journal_detail_proof and evidence.proved(chapter.journal_detail_proof):
                reading = _reply(reading, chapter.journal_detail, 0)
            if (district == 1 and returned) or (chapter.journal_reply_proof and evidence.proved(chapter.journal_reply_proof)):
                reading = _reply(reading, chapter.journal_known)
            return reading
        "chest":
            if chapter.bonus_promised and not evidence.negatives.pending("paper"):
                return chapter.bonus_promised
            if district == 0 and returned:
                return _reply(chapter.bonus, chapter.bonus_returned)
            return chapter.bonus
    return ""
