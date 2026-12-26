extends RefCounted
## 물증의 조작 상태. 화면과 저장은 이 모델을 함께 쓰고, 시간 제한은 두지 않는다.
const Inspection=preload("res://casework/observations/inspection.gd")
const Postal=preload("res://casework/observations/postal.gd")
var study: Inspection
const Flow = preload("res://casework/models/flow.gd")
const TYPES := ["stamp","overlay","spectrum","order","pipe","balance","clock","film","mirror"]
var page: Resource
var slot := 0
var saved_slot := 0
var route: PackedStringArray
var kind := ""
var focus := 0
var plate := 0
var values := PackedInt32Array()
var reference := PackedInt32Array()
var period := 9
var history: Array[Dictionary] = []
var network
var cursor := 0
var paused := false
var laps := 0


func _instrument(sample: Resource) -> Inspection:
    if sample.device: return sample.device.new(sample)
    if sample.kind in Postal.KINDS: return Postal.new(sample)
    return Inspection.new(sample)


func configure(data: Resource, index: int, legacy := false, sequence := PackedStringArray()) -> void:
    page = data
    study = null
    network = null
    focus = 0
    plate = 0
    period = 9
    history.clear()
    values.clear()
    reference.clear()
    cursor = 0
    paused = false
    laps = 0
    slot = index
    route = page.instruments if sequence.is_empty() else sequence
    kind = route[slot]
    # Save IDs and the seeded layout stay stable when the visible order changes.
    saved_slot = page.saved_step(kind)
    if not legacy:
        for sample in page.samples:
            if sample.fits(kind):
                study=_instrument(sample)
                return
    var random := RandomNumberGenerator.new()
    random.seed = page.variation * 199 + 31 * saved_slot + 91
    if kind in ["pipe","mirror"]:
        network = Flow.new()
        network.configure(page,kind=="mirror",random)
        focus = network.path[0]
        return
    if kind == "order":
        reference = PackedInt32Array([0,1,2,3])
        values = reference.duplicate()
        for i in range(3,0,-1):
            swap(i,random.randi_range(0,i-1))
        return
    if kind == "overlay":
        period = 9
        for i in (2 if page.id in ["punch","toby","consent"] else 1):
            reference.append_array(PackedInt32Array([4,4,0]))
            values.append_array(PackedInt32Array([random.randi_range(1,7),random.randi_range(1,7),random.randi_range(1,3)]))
        return
    period = {"stamp":6, "balance":9, "clock":13, "film":12, "spectrum":12}[kind]
    for i in 4:
        var target: int = posmod(page.readings[i],period)
        reference.append(target)
        values.append(posmod(target + random.randi_range(1,period-1),period))


func swap(a: int, b: int) -> void:
    var old := values[a]
    values[a] = values[b]
    values[b] = old


func _keep() -> void:
    # A pointer gesture can change both axes or reorder several strips.
    # Preserve the short row of values as one edit, independent of mouse rate.
    if network:
        history.append({"focus":focus, "rotation":network.rotations[focus]})
    else:
        history.append({"focus":focus, "plate":plate, "values":values.duplicate()})
    if history.size() > 128:
        history.pop_front()


func place_strip(row: int) -> bool:
    if kind != "order" or row < 0 or row >= values.size() or row == focus:
        return false
    _keep()
    var strip := values[focus]
    values.remove_at(focus)
    values.insert(row, strip)
    focus = row
    return true


func slide_sheet(point: Vector2i, start: bool) -> bool:
    var at := plate * 3
    point = point.clampi(0, period - 1)
    if point == Vector2i(values[at], values[at + 1]):
        return false
    if start:
        _keep()
    values[at] = point.x
    values[at + 1] = point.y
    return true


func finish_slide() -> void:
    if kind == "overlay" and not history.is_empty() and history.back().values == values:
        history.pop_back()


func _update(index: int, value: int) -> void:
    if value == values[index]:
        return
    _keep()
    values[index] = value


func _turn(delta: int) -> void:
    if network.period(focus) == 1:
        return
    _keep()
    network.rotate(focus,delta)


func adjust(dx: int, dy: int) -> void:
    if study:
        study.move(dx,dy)
        return
    if network:
        var cell: Vector2i = network.cell(focus)
        focus = posmod(cell.x + dx,network.columns) + posmod(cell.y + dy,network.rows)*network.columns
    elif kind == "overlay":
        var index := plate * 3 + int(dy != 0)
        _update(index,clampi(values[index] + dx + dy,0,period-1))
    elif kind == "order":
        focus = posmod(focus + dy,4)
        if dx:
            var next := posmod(focus+dx,4)
            _keep()
            swap(focus,next)
            focus = next
    else:
        focus = posmod(focus+dy,4)
        if dx:
            _update(focus,posmod(values[focus]+dx,period))


func action(step := 1) -> void:
    if study:
        study.mark()
        return
    if network:
        _turn(step)
    elif kind == "overlay":
        var k := plate * 3 + 2
        _update(k,posmod(values[k]+step,4))
    elif kind == "film":
        paused = not paused


func undo() -> void:
    if study:
        study.undo()
        return
    if history.is_empty():
        return
    var last: Dictionary = history.pop_back()
    focus = last.focus
    if network:
        network.rotations[focus] = last.rotation
        network.trace()
    else:
        plate = last.plate
        values = last.values


func layer_ready() -> bool:
    var n := 3 * plate
    return values.slice(n,n+3) == reference.slice(n,n+3)


func next_layer() -> bool:
    if kind == "overlay" and layer_ready() and plate * 3 + 3 < values.size():
        plate += 1
        return true
    return false


## 표준추는 차례로 둘씩 달고, 끝 쌍 대신 단독 추 하나를 재어 풀 수 있다.
## 시각 기록은 첫 기준점에서 시작해 인접한 사건 사이의 실제 간격을 맞춘다.
func reading(index: int, original := false) -> int:
    if study and kind=="balance":
        return study.load_on(1 if original else 2)
    var x := reference if original else values
    match kind:
        "balance":
            if index == 0:
                return x[0] if page.difficulty <= 2 else x[0]+x[1]+x[2]
            return x[index-1]+x[index]
        "clock":
            return x[0] if index == 0 else x[index]-x[index-1]
        "film":
            return posmod(x[index] + cursor,period)
        "spectrum":
            return posmod(x[index] + (x[index-1] if index > 0 else 0),period)
    return x[index]


## 현미경의 네 인주 표본. 다른 틀은 최대 두 칸만 다르고, 색 없이 절단 방향으로도 구분한다.
func impression(lane: int, sample_index: int) -> int:
    var pattern: int = 0x1fff & (page.variation * 719 + lane * 217 + 1495)
    var diff := posmod(sample_index - reference[lane], period)
    if diff == 0:
        return pattern
    var shift := posmod(page.variation + 5 * diff + lane,13)
    return pattern ^ (1 << shift) ^ (1 << ((shift+7)%13))


func solved() -> bool:
    if study:
        return study.solved()
    if network:
        return network.solved()
    if kind in ["order","overlay"]:
        return reference == values
    for index in 4:
        if reading(index) != reading(index,true):
            return false
    return true


func snapshot() -> Dictionary:
    if study:
        return study.snapshot(saved_slot)
    var saved: Array = Array(network.rotations if network else values)
    var snapshot_data := {"step":saved_slot,"values":saved,"plate":plate,"focus":focus}
    if kind=="film":
        snapshot_data.merge({"frame":cursor,"paused":paused})
    return snapshot_data


func resume(saved: Dictionary) -> bool:
    if typeof(saved.get("focus")) not in [TYPE_INT,TYPE_FLOAT] or typeof(saved.get("plate")) not in [TYPE_INT,TYPE_FLOAT]:
        return false
    if saved.get("step") != saved_slot:
        return false
    if saved.has("sample"):
        if not study: return false
        if saved.sample==study.sample.kind:
            return study.restore(saved)
        # Only swap instruments after the archived model has validated the
        # complete measurement. Unrelated or damaged snapshots change nothing.
        for spec in page.samples:
            if not spec.fits(kind): continue
            var candidate: Resource = spec if spec.kind==saved.sample else spec.previous
            if not candidate or candidate.kind!=saved.sample: continue
            var resumed := _instrument(candidate)
            if not resumed.restore(saved): return false
            study=resumed
            return true
        return false
    if study:
        # 이미 조작한 옛 계측기는 그 단계까지만 보존한다.
        var old=get_script().new()
        old.configure(page,slot,true,route)
        if not old.resume(saved):
            return false
        configure(page,slot,true,route)
    var vals = saved.get("values")
    var size: int = network.rotations.size() if network else values.size()
    if not vals is Array or vals.size() != size:
        return false
    var candidates := PackedInt32Array()
    for i in size:
        var bound := period
        if network:
            bound = network.period(i)
        if kind=="overlay" and i % 3 == 2:
            bound = 4
        if kind=="order":
            bound = 4
        if typeof(vals[i]) not in [TYPE_FLOAT,TYPE_INT] or vals[i]!=int(vals[i]) or vals[i]<0 or vals[i]>=bound:
            return false
        if kind=="order" and int(vals[i]) in candidates:
            return false
        candidates.append(int(vals[i]))
    if kind=="film":
        var saved_frame: Variant = saved.get("frame",0)
        if typeof(saved_frame) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(saved_frame) or saved_frame!=int(saved_frame):
            return false
        if saved_frame<0 or saved_frame>=period or not saved.get("paused",false) is bool:
            return false
        cursor=int(saved_frame)
        paused=saved.get("paused",false)
    if network:
        network.rotations = candidates
        network.trace()
    else:
        values = candidates
    focus = clampi(int(saved.focus),0,size-1)
    if kind=="overlay":
        focus = 0
        if saved.plate == 1 and values.size() == 6 and layer_ready():
            plate = 1
    return true
