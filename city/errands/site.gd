extends Node2D
## 한 구역에서 주민이 맡긴 부탁. 본편 사건을 마친 뒤에만 열리고, 하지 않아도 이야기는 이어진다.
## 단서와 작업 자리의 위치는 이 씬에서 옮긴다.
const Board := preload("res://city/errands/Board.tscn")
const ASKED := 1
const SOLVED := 64
const TOLD := 128
@export var account: Resource
@export_range(0, 5) var district := 1
@export_group("보상")
@export_range(0, 10) var postage := 4
@export_range(0, 200, 5) var points := 80
@export_group("부탁 표시")
@export_range(0.0, 20.0, 1.0, "suffix:px") var bob := 7.0
@export_range(0.5, 4.0, 0.1, "suffix:s") var bob_time := 1.8
var city: Node
var board: CanvasLayer
var _key: String
var _clock := 0.0
@onready var _mail_home: float = $Mail.position.y


## 거리의 조사 지점과 같은 목록에 넣어, 가까운 곳 하나만 E를 받게 한다.
func enter(owner_city: Node) -> Array[Node2D]:
    city = owner_city
    _key = "errand%d" % district
    var out: Array[Node2D] = [$Desk, $After]
    out.append_array(_clues())
    return out


func _clues() -> Array[Node2D]:
    var out: Array[Node2D] = []
    for i in account.found.size():
        out.append(get_node("Clue%d" % i))
    return out


func bits() -> int:
    return int(city.state.runs.get(_key, 0))


func _open() -> bool:
    if district == 0:
        return city.record.level == 7 and city.record.returned_count() == 5
    # 오토를 수리하러 돌아가는 길에는 함께 대답할 부엉이가 없다.
    return city.has("won") and not (city.record.has("6:won") and city.record.level < 7)


func offers() -> bool:
    # 사건에 관한 새 질문과 되찾은 기록 이야기를 먼저 듣는다.
    return _open() and bits() == 0 and city.record.recipient_at(district) < 0 \
            and not city._new_interview() and (city.record.level < 7 or city.has("after"))


func reports() -> bool:
    return _open() and bits() & SOLVED != 0 and bits() & TOLD == 0


func active() -> bool:
    return _open() and bits() & ASKED != 0 and bits() & TOLD == 0


func seen(note: int) -> bool:
    return account.spots[note] < 0 or bits() & (2 << account.spots[note]) != 0


func refresh() -> void:
    var live := _open()
    var state := bits()
    $Mail.visible = offers() or reports()
    $Mail.position.x = city.points.get_node("NPC").position.x
    $Desk.visible = live and state & TOLD == 0
    $After.visible = live and state & TOLD != 0
    var clues := _clues()
    for i in clues.size():
        clues[i].visible = live and state & ASKED != 0 and state & SOLVED == 0 and state & (2 << i) == 0
    set_process($Mail.visible)


func _process(delta: float) -> void:
    if not city:  # 거리 씬만 따로 열었을 때
        return
    _clock += delta
    var still: bool = city.hud.preferences and city.hud.preferences.values.motion
    $Mail.position.y = _mail_home - (0.0 if still else bob * (0.5 + 0.5 * sin(_clock * TAU / bob_time)))


func owns(spot: Node2D) -> bool:
    return spot.get_parent() == self


func _tool(spot: Node2D) -> String:
    match spot.get_meta("tool", ""):
        "thermal":
            return "" if city.thermal else "Q   열감 투시"
        "pixel":
            return "" if city.pixel else "T   도트로 바꿔 읽기"
    return ""


func prompt(spot: Node2D) -> String:
    if spot == $Desk and (bits() & ASKED == 0 or bits() & SOLVED != 0):
        return ""
    var need := _tool(spot)
    return need if need else "E   " + spot.caption


func goal() -> String:
    if reports():
        return account.notice + "    ·    결과 알리기"
    var total: int = account.found.size()
    var count := 0
    for i in total:
        count += int(bits() & (2 << i) != 0)
    if count == total:
        return account.notice + "    ·    모은 단서로 자리 맞추기"
    return account.notice + "    ·    " + "단서 %d / %d" % [count, total]


func _mark(bit: int) -> void:
    city.state.runs[_key] = bits() | bit


func interact(spot: Node2D) -> void:
    if prompt(spot).is_empty():
        city.hud.hint(city.goal(), 4)
    elif _tool(spot):
        city.hud.hint(_tool(spot))
    elif spot == $Desk:
        _open_board()
    elif spot == $After:
        city._say(account.after, _show_method)
    else:
        var index := _clues().find(spot)
        _mark(2 << index)
        city.music.cue(&"reveal")
        city.save_now()
        refresh()
        city._say(account.found[index])


## 주민에게 말을 걸었을 때. 부탁을 처음 듣거나 결과를 알린다.
func talk() -> void:
    if offers():
        _mark(ASKED)
        city.save_now()
        city._visuals()
        city._say(account.request)
        return
    var before := [city.state.stamps, city.state.xp, city.state.rank()]
    _mark(TOLD)
    city.state.earn(postage, points)
    city.state.runs.erase(_key + "_order")
    city.growth.refresh()
    city.apply_growth()
    city.save_now()
    city._say(account.thanks, _show_method)
    city.music.cue(&"success")
    city.growth.announce(city.state.bonus_notice(before[0], before[1], before[2]))


func _show_method() -> void:
    city._field()
    var pencil: Resource = city.state.PENCIL
    city.hud.hint(pencil.rewards[pencil.DISTRICTS[district]], 5.0, false, city.goal())


func _open_board() -> void:
    if not board:
        board = Board.instantiate()
        add_child(board)
        board.closed.connect(_close_board)
        board.solved.connect(_solve)
        board.sound.connect(city.music.cue)
    city._mode(city.Mode.ERRAND)
    board.open(self, _saved_order())


## 놓아 둔 자리는 한 자리씩 붙여 정수로 저장한다. 맞지 않는 값이면 처음 배열로 시작한다.
func _saved_order() -> PackedInt32Array:
    var out := PackedInt32Array()
    for digit in str(int(city.state.runs.get(_key + "_order", 0))):
        out.append(int(digit) - 1)
    for i in account.items.size():
        if out.size() != account.items.size() or i not in out:
            return account.opening.duplicate()
    return out


func _close_board() -> void:
    var number := 0
    for item in board.order:
        number = number * 10 + item + 1
    city.state.runs[_key + "_order"] = number
    board.hide()
    city._field(city.goal())
    city.save_now()


func _solve() -> void:
    board.hide()
    _mark(SOLVED)
    city._visuals()
    city.music.cue(&"success")
    city._say(account.solved)
    city.record.save_game()
