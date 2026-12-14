extends RefCounted
## 두 지면의 기록을 나란히 대조한다. 첫 메모를 고쳐야만 사건을 보고할 수 있다.
enum Stage { PENDING, OLD, CUT, PAIRED }
var folder: Resource
var stage:=Stage.PENDING
var left:=PackedStringArray()
var right:=PackedStringArray()
var first:=0
var second:=0
var side:=0
var note:=""


func _deal(ids: PackedStringArray, random: RandomNumberGenerator) -> PackedStringArray:
    var deck:=ids.duplicate()
    for i in range(deck.size()-1,0,-1):
        var j:=random.randi_range(0,i)
        var old:=deck[i]
        deck[i]=deck[j]
        deck[j]=old
    return deck


func prepare(book: Resource, saved: Dictionary, valid: bool) -> void:
    folder=book
    var random:=RandomNumberGenerator.new()
    random.seed=folder.pages[0].variation*329+2721
    left=_deal(folder.old_records,random)
    right=_deal(folder.new_records,random)
    var cards: Array=saved.get("correction",[])
    if valid and cards.size()==4:
        stage=clampi(int(cards[0]),0,Stage.PAIRED)
        first=clampi(int(cards[1]),0,2)
        second=clampi(int(cards[2]),0,2)
        side=clampi(int(cards[3]),0,1)
        if stage==Stage.PAIRED and not supported():
            stage=Stage.CUT


func review() -> void:
    first=left.find(folder.origin)
    second=right.find(folder.evidence)
    stage=Stage.PAIRED


func snapshot() -> Array:
    return [stage,first,second,side]


func supported() -> bool:
    return left[first]==folder.origin and right[second]==folder.evidence


func move(dx: int, dy: int) -> void:
    if stage!=Stage.CUT:
        return
    note=""
    if dx:
        side=int(dx>0)
    elif side==0:
        first=posmod(first+dy,left.size())
    else:
        second=posmod(second+dy,right.size())


func compare() -> void:
    if stage!=Stage.CUT:
        return
    if side==0:
        side=1
        note=""
    elif supported():
        stage=Stage.PAIRED
        note=""
    else:
        if left[first]!=folder.origin:
            note="처음 짚은 기록으로는 이 의문이 풀리지 않는다."
            side=0
        else:
            note="새 물증이 첫 기록을 뒷받침하지 않는다."
