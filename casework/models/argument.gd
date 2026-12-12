extends RefCounted
## 새로 얻은 관찰, 가설, 이미 확인한 사실을 따로 대조한다. 보기 순서는 저장 뒤에도 같다.
var page: Resource
var proofs := PackedStringArray()
var row := 0
var selected := 0
var correct := 0
var warning := ""


func prepare(item: Resource, memory: Dictionary) -> void:
    page=item
    var rng:=RandomNumberGenerator.new()
    rng.seed=9133+page.variation*107
    correct=rng.randi_range(0,1)
    proofs=page.basis.duplicate()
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
        warning=page.contradiction
        return false
    if not proofs.is_empty() and proofs[selected]!=page.basis[0]:
        warning="그 사실만으로는 두 설명을 구별하기 어렵다. 수첩에서 다른 근거를 꺼낸다."
        return false
    return true


func snapshot() -> Dictionary:
    return {"claim":row,"prior":selected}
