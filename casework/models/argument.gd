extends RefCounted
## 새로 얻은 관찰, 가설, 이미 확인한 사실을 따로 대조한다. 보기 순서는 저장 뒤에도 같다.
var page: Resource
var reading: Resource
var proofs := PackedStringArray()
var row := -1
var selected := 0
var correct := 0
var warning := ""
var rejected_claim := false
var set_aside := PackedStringArray()


func prepare(item: Resource, memory: Dictionary) -> void:
    page=item
    reading = page.follow_up if page.follow_up and memory.get("follow_up", false) else page
    var rng:=RandomNumberGenerator.new()
    rng.seed=9133+page.variation*107+int(reading!=page)
    correct=rng.randi_range(0,1)
    proofs=reading.basis.duplicate()
    for i in range(proofs.size()-1,0,-1):
        var k:=rng.randi_range(0,i)
        var id:=proofs[i]
        proofs[i]=proofs[k]
        proofs[k]=id
    selected=clampi(int(memory.get("prior",0)),0,maxi(proofs.size()-1,0))
    # claim 자체는 판단 지면의 저장 표식이다. 예전 저장은 고르던 쪽을 그대로 연다.
    row = -1 if memory.get("unpicked",false) else clampi(int(memory.get("claim",-1)),-1,1)
    # A shuffled display index is not an evidence ID. Never cross out a
    # valid source if an earlier edition used a different set of records.
    rejected_claim = memory.get("ruled_out", false) == true
    set_aside.clear()
    var marks = memory.get("insufficient", [])
    if marks is Array:
        for id in marks:
            if id is String and id in proofs and id != reading.basis[0] and id not in set_aside:
                set_aside.append(id)
    warning = annotation()


func move(dx: int,dy: int) -> void:
    if dx and not proofs.is_empty():
        selected=posmod(selected+dx,proofs.size())
    if dy:
        row = int(dy > 0) if row < 0 else posmod(row+dy,2)
    warning = annotation()


func annotation() -> String:
    if rejected_claim and row >= 0 and row != correct:
        return reading.contradiction
    if not proofs.is_empty() and proofs[selected] in set_aside:
        return _objection()
    return ""


func _objection() -> String:
    var index: int = reading.basis.find(proofs[selected])
    if index >= 0 and index < reading.objections.size() and reading.objections[index]:
        return reading.objections[index]
    return "그 사실만으로는 두 설명을 구별하기 어렵다. 수첩에서 다른 근거를 꺼낸다."


func valid() -> bool:
    if row < 0:
        warning = "두 설명 중 하나를 먼저 고른다."
        return false
    if row!=correct:
        rejected_claim = true
        warning=reading.contradiction
        return false
    if not proofs.is_empty() and proofs[selected]!=reading.basis[0]:
        if proofs[selected] not in set_aside:
            set_aside.append(proofs[selected])
        warning = _objection()
        return false
    warning = ""
    return true


func next_question() -> bool:
    if reading != page or not page.follow_up:
        return false
    prepare(page, {"follow_up":true})
    return true


func snapshot() -> Dictionary:
    var data := {"claim":maxi(0,row),"prior":selected}
    if row < 0:
        data.unpicked = true
    if reading != page:
        data.follow_up = true
    if rejected_claim:
        data.ruled_out = true
    if not set_aside.is_empty():
        data.insufficient = Array(set_aside)
    return data
