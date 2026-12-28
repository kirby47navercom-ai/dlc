extends Node
## 장면 안에서 해당 구역을 골라 편집한다. 한 줄마다 ‘화자|대사’ 한 쌍을 적는다.
## 검열로 바뀐 거짓말에는 ‘!토비|…’처럼 화자 앞에 !를 붙인다.

@export_group("구역과 사건")
@export var region: String
@export var title: String
@export var speaker: String

@export_group("조사")
@export_multiline var intro: String
@export_multiline var talk: String
## 마지막 인사는 첫 대화를 마친 뒤 손님이 다시 말을 걸 때 돌아온다.
@export var repeat_greeting := false
@export_multiline var ask: String
@export_multiline var solved: String
@export_multiline var restored: String
@export_multiline var after: String

@export_group("현장 단서")
## 이름, 발견 대사, 가방 메모의 순서를 일치시킨다.
@export var clue_names: PackedStringArray
@export var clues: PackedStringArray
@export var notes: PackedStringArray
## 두 단서의 관계를 보여 주는 가방 요약문.
@export var link: String
## 수첩에서 입증한 뒤에만 현장과 단서 카드의 이름과 기록을 함께 바꾼다.
@export var clue_proofs: PackedStringArray
@export var revealed_names: PackedStringArray
## 입증 전에는 이 물증의 질문만 보여 준다.
@export var link_proof: String
## 배달 완료 후 같은 단서를 다시 묶을 때 남긴 메모.
@export var after_link: String

@export_group("물증을 들고 다시 묻기")
@export var interview_proof: String
@export var interview_label: String
@export_multiline var interview: String
## 수로에서 배달부 생존과 탈취를 확인한 뒤 기자에게 건네는 답.
@export var interview_return_label: String
@export_multiline var interview_return: String

@export_group("증언 반박")
## 이 물증을 입증한 뒤, 다음 현장의 첫 필름을 보기 전까지 묻는다.
@export var challenge_proof: String
@export var challenge_until: String
@export var challenge_label: String
@export var challenge_claim: String
## 수첩의 물증 ID, 짧은 이름, 기각 대사를 순서대로 맞춘다. 정답 칸에는 기각 대사를 비운다.
@export var challenge_pages: PackedStringArray
@export var challenge_names: PackedStringArray
@export var challenge_notes: PackedStringArray
@export var challenge_wrong: PackedStringArray
@export_multiline var challenge_answer: String
@export_subgroup("더 센 물증")
## 먼저 밝혔다면 반박 고리의 마지막 칸을 이 물증으로 바꾼다. 원래 물증과 함께 정답으로 받는다.
@export var stronger_page: String
@export var stronger_name: String
@export var stronger_note: String
@export_multiline var stronger_answer: String
@export_subgroup("")
@export var challenge_lead: String

@export_group("재방문")
@export_multiline var bonus: String
@export_multiline var diary: String
@export_multiline var echo: String
@export_multiline var journal: String

@export_group("뒤늦게 찾은 수집품")
## 원래 대화에서 달라지는 한 줄만 화자와 함께 적는다.
## 중앙역·주조소에서 금고의 두 번째 번호를 찾았을 때.
@export var echo_pair: String
## 의뢰인을 알게 된 뒤의 턱끈. 탑의 금빛 신호는 반사 원리를 입증하기까지 감춘다.
@export var echo_known: String
@export_multiline var echo_pending: String
## 저자의 뜻을 확인한 뒤의 일지 답변. 온실은 노라의 마지막 말이다.
@export var diary_known: String
## 열감 투시로 이미 살핀 물증을 다시 읽는 지점(a 또는 b).
@export var journal_site: String
## 첫 화자의 판독과 다음 화자의 대조는 입증 시점이 다를 수 있다.
@export var journal_detail_proof: String
@export var journal_detail: String
@export var journal_reply_proof: String
@export var journal_known: String
## 시민 기록을 돌려준 뒤 수취인 이름을 찾았을 때.
@export var bonus_returned: String
## 인쇄소 필름에서 레오가 정정지를 펴겠다고 말한 뒤에만 듣는다.
@export_multiline var bonus_promised: String

@export_group("오토를 수리하러 가는 길")
@export_multiline var quiet_echo: String
@export_multiline var quiet_bonus: String
@export_multiline var quiet_journal: String
@export_multiline var quiet_diary: String


# The title uses only region names. Arrival warms the evidence pages and
# their animation sheets in the background before any investigation runs.
var files: Resource:
    get:
        if not files:
            files = load("res://casework/files.tres")
        return files


func case_title(research: RefCounted) -> String:
    return files.files[get_index()].heading(research)


func identified(slot: int, research: RefCounted) -> bool:
    return slot < clue_proofs.size() and research.proved(clue_proofs[slot])


func clue_name(slot: int, research: RefCounted) -> String:
    if identified(slot,research) and slot < revealed_names.size() and revealed_names[slot]:
        return revealed_names[slot]
    return clue_names[slot]


func clue_note(slot: int, research: RefCounted) -> String:
    if identified(slot,research):
        var item: Resource = files.page(clue_proofs[slot])
        return item.brief if item.brief else item.finding
    return notes[slot]


func connection(research: RefCounted, delivered: bool) -> String:
    if delivered and after_link:
        return after_link
    if link_proof and not research.proved(link_proof):
        return files.page(link_proof).question
    return link
