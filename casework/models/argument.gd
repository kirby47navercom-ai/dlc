extends RefCounted
## 새로 얻은 관찰, 가설, 이미 확인한 사실을 따로 대조한다. 보기 순서는 저장 뒤에도 같다.
var page: Resource
var reading: Resource
var proofs := PackedStringArray()
var row := 0
var selected := 0
var correct := 0
var warning := ""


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
    row=clampi(int(memory.get("claim",0)),0,1)
    warning=""


func move(dx: int,dy: int) -> void:
    if dx and not proofs.is_empty():
        selected=posmod(selected+dx,proofs.size())
    row=posmod(row+dy,2)
    warning=""


func valid() -> bool:
    if row!=correct:
        warning=reading.contradiction
        return false
    if not proofs.is_empty() and proofs[selected]!=reading.basis[0]:
        var index: int = reading.basis.find(proofs[selected])
        if index>=0 and index<reading.objections.size() and not reading.objections[index].is_empty():
            warning=reading.objections[index]
            return false
        warning="그 사실만으로는 두 설명을 구별하기 어렵다. 수첩에서 다른 근거를 꺼낸다."
        return false
    return true


func next_question() -> bool:
    if reading != page or not page.follow_up:
        return false
    prepare(page, {"follow_up":true})
    return true


func snapshot() -> Dictionary:
    var data := {"claim":row,"prior":selected}
    if reading != page:
        data.follow_up = true
    return data
