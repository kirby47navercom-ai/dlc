extends "res://casework/interpretation.gd"
## 한 사건 안의 실제 물증 한 점. 도구 요구와 조작은 다른 사건으로 옮겨도 함께 다닌다.
@export var id: String
@export var title: String
@export var art: Texture2D
@export var other: Texture2D
@export var reel: Texture2D
@export var cells := Vector2i.ONE
@export_multiline var opening: String
@export_multiline var result: String
## 현장에서 직접 입증했다면 수첩에서도 그때의 대화를 되살린다.
@export_multiline var field_result: String
@export var captions: PackedStringArray
@export_multiline var relationship: String
@export var observations: PackedStringArray
@export var finding: String
## 입증 후 목록에 쓰는 짧은 결론. 비우면 원문을 쓴다.
@export var brief: String
@export var disputed: String
## 물증을 바로 지목하지 않고, 먼저 따져 볼 점과 관찰할 흔적을 차례로 제시한다.
@export var thread_clues: PackedStringArray
@export_group("현장")
## 다룰 수 있는 도구와 직접 확인해야 하는 앞선 사실.
@export var tools: PackedStringArray
@export var prior: PackedStringArray
## 현장 플래그(원본 소지), 고지대 자료라면 해당 거리 번호.
@export var source: String
## 두 자료를 함께 대조하는 쪽은 아직 찾지 못한 현장 단서도 추적한다.
@export var corroboration: String
@export_range(-1,6) var rooftop := -1
@export var approach: String
@export var exhibit: String
## 각 단계는 직전 실험 결과에 이어진다. 종류별로 다른 수사 도구를 쓴다.
@export var instruments: PackedStringArray
## 이미 진행 중인 수첩에 기록된 순번이다. 새 수첩에는 instruments만 보인다.
@export var original_sequence: PackedStringArray
## The first sheet is already in order, so the page opens at its reading.
@export var arranged := false
## 기초 조작을 익힌 뒤 같은 도구에 장착하는 현물. 종류가 맞는 단계에만 적용한다.
@export var samples: Array[Resource] = []
@export_range(1,4) var difficulty := 1
@export var variation := 0
## 간선은 인접한 칸 번호를 왼쪽부터 읽는다. 첫 칸은 맨 왼쪽, 마지막 칸은 맨 오른쪽이다.
@export var columns := 5
@export var path: PackedInt32Array
## 시계, 기록계, 저울에서 유일해를 만드는 기준 눈금.
@export var readings: PackedInt32Array
## 되찾은 기능의 이름은 수사 수첩에도 남는다.
@export var restoration: String
## What the player can try after proving this, without disclosing the answer.
@export var promise: String
@export_multiline var ability: String
@export var shortcut: String
@export_multiline var on_restore: String
@export_group("해석과 논증")
## 첫 판단을 끝낸 뒤에만 펼치는 두 번째 물음. 새 장치를 풀거나 보상을 중복 지급하지 않는다.
@export var follow_up: Resource
@export_multiline var joint: String


func saved_step(tool: String) -> int:
    return (instruments if original_sequence.is_empty() else original_sequence).find(tool)


func route_for(step: int) -> PackedStringArray:
    if original_sequence.is_empty() or step<0 or step>=original_sequence.size():
        return instruments
    var active:=original_sequence[step]
    if instruments.has(active): return instruments
    # Finish just the tool actually on the desk. Neither repeat completed
    # work nor add a later retired tool when an old slot is opened.
    var route:=PackedStringArray([active])
    for tool in instruments:
        if saved_step(tool)>step: route.append(tool)
    return route


func visible_step(step: int) -> int:
    if original_sequence.is_empty(): return clampi(step,0,instruments.size()-1)
    if step<0 or step>=original_sequence.size(): return 0
    return maxi(0,instruments.find(original_sequence[step]))
