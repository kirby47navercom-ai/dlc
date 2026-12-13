extends RefCounted
## 가설과 개별 반증을 분리한다. 여섯 줄의 양쪽 순서를 따로 섞는다.
## 선은 주장 번호에 물증 번호+1을 저장한다. 0은 빈 압정이다.
const Revision=preload("res://casework/models/revision.gd")
var revision:=Revision.new()
var book: Resource
var claims := PackedInt32Array()
var findings := PackedInt32Array()
var versions := PackedInt32Array()
var theory := 0
var pins := PackedInt32Array()
var row := 0
var replacing := false
var target := 0:
    set(value):
        if target!=value:
            replacing=false
        target=value
var inking := false
var reviewed := false
var history: Array[PackedInt32Array] = []


func _scatter(random: RandomNumberGenerator, size: int) -> PackedInt32Array:
    var array := PackedInt32Array(range(size))
    for i in range(size-1,0,-1):
        var j := random.randi_range(0,i)
        var old := array[i]
        array[i] = array[j]
        array[j] = old
    return array


func configure(folder: Resource, saved := {}) -> void:
    book = folder
    var random := RandomNumberGenerator.new()
    random.seed = book.pages[0].variation * 727 + 941
    claims = _scatter(random,book.pages.size())
    findings = _scatter(random,book.pages.size())
    versions = _scatter(random,book.hypotheses.size())
    pins = PackedInt32Array()
    pins.resize(claims.size())
    var prior = saved.get("pins",[])
    if prior is Array and prior.size()==pins.size():
        for i in pins.size():
            var pinned := int(prior[i])
            if pinned>=1 and pinned<=pins.size() and not pins.has(pinned):
                pins[i] = pinned
    theory = clampi(int(saved.get("theory",0)),0,versions.size()-1)
    row = 0
    target = 0
    replacing = false
    inking = false
    reviewed = false
    history.clear()
    revision=Revision.new()
    revision.prepare(book,saved,solved())


func snapshot() -> Dictionary:
    return {"theory":theory, "pins":Array(pins), "correction":revision.snapshot()}


func select_theory(index: int) -> void:
    theory = posmod(index,versions.size())
    reviewed = false


func anchor(index: int) -> void:
    row = index
    # 실을 새로 집을 때마다 오른쪽 첫 줄에서 시작한다.
    target = 0
    replacing = false
    inking = true


func occupied() -> bool:
    return inking and target!=wire(row) and pins.has(findings[target]+1)


func confirm_pin() -> bool:
    if occupied() and not replacing:
        replacing = true
        return false
    connect_to(target)
    return true


func wire(index: int) -> int:
    var value := pins[claims[index]]
    return findings.find(value-1) if value>0 else -1


func connect_to(index: int) -> void:
    if not inking:
        return
    var item := findings[index]+1
    var other := pins.find(item)
    var source := claims[row]
    if other != source:
        history.append(pins.duplicate())
        if history.size()>48:
            history.pop_front()
        if other>=0:
            pins[other] = pins[source]
        pins[source] = item
    target = index
    replacing = false
    inking = false
    reviewed = false
    for step in range(1,pins.size()+1):
        if wire((row+step)%pins.size()) < 0:
            row = (row+step)%pins.size()
            return
    row = posmod(row+1,pins.size())


func undo() -> void:
    replacing = false
    if inking:
        inking = false
    elif not history.is_empty():
        pins = history.pop_back()
    elif wire(row)>=0:
        pins[claims[row]]=0
    reviewed = false


func correct(index: int) -> bool:
    return pins[claims[index]] == claims[index]+1


func matches() -> int:
    var n := 0
    for i in pins.size():
        n += int(correct(i))
    return n


func linked() -> int:
    return pins.size()-pins.count(0)


func solved() -> bool:
    return versions[theory]==book.supported and matches()==pins.size()


func first_gap() -> int:
    for i in pins.size():
        if not correct(i):
            return i
    return -1
