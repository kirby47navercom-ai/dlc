extends CanvasLayer
## 에디터에서는 Route와 Notes의 눈 아이콘을 전환해 각 화면을 편집한다.
## 삽화는 우체국부터 각 사건의 단서 A와 B 순으로 넣는다.

signal closed(destination: int)
signal badges_requested()
signal sound(id: StringName)

@export var illustrations: Array[Texture2D]
@export var scenery: Array[Texture2D]
@export var cutout: Material
@export var ink: Material
@export var terms: PackedStringArray

@onready var _thread := $Notes/Case/Thread as Line2D
@onready var _path := _thread.points
var _draw: Tween
var _state: RefCounted

@onready var _pins := $Route/Stops.get_children()
@onready var _slots := [$Notes/Case/First, $Notes/Case/Second]
@onready var _page := $Notes/Case
@onready var _ledger := $Notes/Record

var _story: Node
var _record: Node
var _at := 0
var _last := 0
var _cursor := 0
var _pair := 0
var _map := false
var _found := [false, false]


func _ready() -> void:
    hide()
    for i in _pins.size():
        _pins[i].pressed.connect(_depart.bind(i))
        _pins[i].mouse_entered.connect(_hover.bind(i))
        var point: TextureButton = _pins[i].get_node("Point")
        point.pressed.connect(_depart.bind(i))
        point.mouse_entered.connect(_hover.bind(i))
    for i in _slots.size():
        _slots[i].pressed.connect(_choose.bind(i))
    $Notes/Case/Prev.pressed.connect(_turn.bind(-1))
    $Notes/Case/Next.pressed.connect(_turn.bind(1))
    $Notes/Record/ToBadges.pressed.connect(badges_requested.emit)
    $Notes/Fold.pressed.connect(_close)
    $Route/Fold.pressed.connect(_close)
    $Notes/ToRoute.pressed.connect(_switch.bind(true))
    $Route/ToPages.pressed.connect(_switch.bind(false))
    $Route/Depart.pressed.connect(func(): _depart(_at))


func open(is_map: bool, story: Node, record: Node, goal: String) -> void:
    if is_map and not record.growth.has("UI_MAP"):
        return
    _story = story
    _record = record
    _state = record.growth
    _last = mini(record.level, _pins.size() - 1)
    _at = record.zone
    _ledger.get_node("Goal").text = goal
    show()
    _switch(is_map)


func _close(destination := -1) -> void:
    if not visible:
        return
    hide()
    closed.emit(destination)


func handle_key(event: InputEventKey) -> void:
    if not visible or not event.pressed or event.echo:
        return
    var key := event.physical_keycode if event.physical_keycode else event.keycode
    match key:
        KEY_ESCAPE:
            _close()
        KEY_TAB:
            if _map:
                _switch(false)
            else:
                _close()
        KEY_M:
            if _map:
                _close()
            elif _state.has("UI_MAP"):
                _switch(true)
        KEY_A, KEY_LEFT:
            _turn(-1)
        KEY_D, KEY_RIGHT:
            _turn(1)
        KEY_W, KEY_UP, KEY_S, KEY_DOWN:
            if not _map and _state.has("UI_BOARD"):
                _cursor = 1 - _cursor
                sound.emit(&"select")
                _focus_slots()
        KEY_E, KEY_ENTER, KEY_KP_ENTER:
            if _map:
                _depart(_at)
            else:
                _choose(_cursor)


func _switch(to_map: bool) -> void:
    _map = to_map
    $Route.visible = _map
    $Notes.visible = not _map
    $Notes/ToRoute.visible = _state.has("UI_MAP")
    _turn(0)


func _turn(step: int) -> void:
    _at = posmod(_at + step, _last + 1)
    sound.emit(&"select")
    if _map:
        _route()
    else:
        _case()


func _hover(index: int) -> void:
    if visible and _map and index <= _last and index != _at:
        _at = index
        sound.emit(&"select")
        _route()


func _route() -> void:
    for i in _pins.size():
        var pin: Button = _pins[i]
        pin.disabled = i > _last
        pin.text = ("    " if pin.disabled else "") + _story.get_child(i).region
        pin.get_node("Lock").visible = pin.disabled
        pin.get_node("Rim").visible = not pin.disabled
        pin.mouse_default_cursor_shape = Control.CURSOR_ARROW if pin.disabled else Control.CURSOR_POINTING_HAND
        pin.set_pressed_no_signal(i == _at)
        pin.get_node("Point").visible = not pin.disabled
    var on_site: bool = _at == _record.zone
    $Route/Origin.text = "현재 위치" if on_site else "출발  ·  " + _story.get_child(_record.zone).region
    $Route/Target.text = _story.get_child(_at).region
    $Route/Depart.text = "E   지도 접기" if on_site else "E   전차 타기"
    $Route/Limited.text = "운행 중   %d / %d" % [_last + 1, _pins.size()]
    _plot_route(on_site)
    var area: Dictionary = _state.archive.get(str(_at), {})
    var mask := int(area.get("mask", 0))
    var eligible := 3
    if _state.has("ECO_STAMP"):
        eligible |= 4
    if _state.has("ECO_ARCHIVE"):
        eligible |= 8
    var left := 0
    for bit in [1, 2, 4, 8]:
        if (eligible & bit) and not (mask & bit):
            left += 1
    var missing := 0
    for tag in _record.RARE:
        if tag.begins_with("%d:" % _at) and not _record.has(tag):
            missing += 1
    $Route/Remaining.text = "미수집  %d개      남은 균열  %d개" % [missing, left]


func _plot_route(on_site: bool) -> void:
    var track: Line2D = $Route/Track
    track.visible = not on_site
    if on_site:
        return
    # 출발지와 행선지 표찰을 옮겨도 두 핀의 연결이 유지된다.
    var start: Vector2 = _pins[_record.zone].get_node("Point").get_global_rect().get_center()
    var end: Vector2 = _pins[_at].get_node("Point").get_global_rect().get_center()
    start = track.to_local(start)
    end = track.to_local(end)
    var midpoint := (start + end) / 2.0
    var lift := minf(200.0, start.distance_to(end) * 0.28)
    if absf(start.x - end.x) > absf(start.y - end.y):
        midpoint.y -= lift
    else:
        midpoint.x += lift if start.x < $Route.size.x / 2.0 else -lift
    track.clear_points()
    for i in 33:
        var t := i / 32.0
        track.add_point(start.lerp(midpoint, t).lerp(midpoint.lerp(end, t), t))


func _depart(index: int) -> void:
    if index > _last:
        return
    if index == _record.zone:
        _close()
    else:
        _close(index)


func _marked(tag: String) -> bool:
    return _record.has("%d:%s" % [_at, tag])


func _case() -> void:
    var chapter := _story.get_child(_at)
    var complete := _at == 0 or _marked("won")
    _page.get_node("Index").text = "사건 수첩    %02d / %02d" % [_at + 1, _last + 1]
    _page.get_node("Scenery").texture = scenery[_at]
    _page.get_node("Title").text = chapter.title
    _page.get_node("Place").text = chapter.region
    if _at > 0 and _marked("npc"):
        _page.get_node("Place").text += "   /   " + chapter.speaker
    _page.get_node("Status").text = "해결" if complete else "조사 중"
    _pair = 0
    for i in 2:
        _found[i] = _at == 0 or _marked("a" if i == 0 else "b")
        var card: Button = _slots[i]
        card.disabled = not _found[i] or not _state.has("UI_BOARD")
        card.mouse_default_cursor_shape = Control.CURSOR_ARROW if card.disabled else Control.CURSOR_POINTING_HAND
        var icon: TextureRect = card.get_node("Object")
        icon.texture = illustrations[2 * _at + i]
        icon.material = cutout if _at == 0 or (_at == 3 and i == 1) else ink
        icon.visible = _found[i]
        card.get_node("Unknown").visible = not _found[i]
        card.get_node("Heading").text = chapter.clue_names[i] if _found[i] else "단서  %02d" % (i+1)
        var note: String = chapter.notes[i] if _found[i] else "미발견"
        if _found[i] and _state.has("ACH_READ"):
            for term in terms:
                if not term.is_empty():
                    note = note.replace(term, "[color=#895300][b]" + term + "[/b][/color]")
        card.get_node("Note").text = note
    _cursor = 1 if _found[1] and not _found[0] else 0
    _focus_slots()
    _record_page()


func _focus_slots() -> void:
    var unlocked: bool = _state.has("UI_BOARD")
    for i in 2:
        var picked := (_pair & (1 << i)) != 0
        _slots[i].set_pressed_no_signal(picked)
        var mark := ""
        if picked:
            mark = "연결"
        elif unlocked and _cursor == i and _found[i]:
            mark = "선택"
        _slots[i].get_node("Mark").text = mark
    $Notes/Help.text = "A / D   사건 넘기기"
    if unlocked and (_found[0] or _found[1]):
        $Notes/Help.text += "       W / S   단서 선택       E   맞춰 보기"
    $Notes/Case/Deduction.text = "추리 기록" if _pair == 3 else "단서 조합"
    if _pair != 3:
        _thread.hide()
    var message := "작업대   /   편의 계열에서 ‘단서 조합과 탐지’ 복원 필요"
    if _pair == 3:
        message = _story.get_child(_at).link
    elif unlocked and not (_found[0] and _found[1]):
        message = "단서 수집   %d / 2" % _found.count(true)
    elif unlocked:
        message = "두 번째 단서 선택" if _pair else "조합할 단서 두 개를 차례로 선택"
    $Notes/Case/Connection.text = message


func _choose(i: int) -> void:
    if not _state.has("UI_BOARD") or not _found[i]:
        return
    if _pair == 3:
        _pair = 0
    _pair ^= 1 << i
    _cursor = 1 - i
    sound.emit(&"reveal" if _pair == 3 else &"select")
    _focus_slots()
    if _pair == 3:
        if _draw:
            _draw.kill()
        _thread.show()
        _trace(0.0)
        _draw = create_tween().set_trans(Tween.TRANS_SINE)
        _draw.tween_method(_trace, 0.0, float(_path.size() - 1), 0.32)


func _trace(step: float) -> void:
    var index := clampi(floori(step), 0, _path.size() - 2)
    var partial := _path.slice(0, index + 1)
    partial.append(_path[index].lerp(_path[index + 1], step - index))
    _thread.points = partial
    _thread.get_node("SecondPin").visible = step >= _path.size() - 1


func _record_page() -> void:
    var can_open_badges := not badges_requested.get_connections().is_empty()
    $Notes/Record/ToBadges.visible = can_open_badges
    $Notes/Record/Achievements.visible = not can_open_badges
    $Notes/Record/Stamps.text = "우표  %d" % _record.stamps()
    $Notes/Record/Xp.text = "XP  %d" % _record.xp()
    var solved := 1
    for i in range(1, 7):
        solved += int(_record.has("%d:won" % i))
    $Notes/Record/Total.text = "수집  %d / 15    ·    해결  %d / 7" % [_record.count_rare(), solved]
    var local := {}
    if _at <= 3:
        local["diary"] = "설계자 일지"
    if _at <= 4:
        local["chest"] = "검열 상자"
    if _at == 0:
        local["delivery"] = "쪽지"
        local["safe"] = "금고"
    elif _at in [1, 2]:
        local["heat"] = "열감 서류"
        local["echo"] = "금고 번호"
        if _marked("echo"):
            local["echo"] = "왼쪽 2" if _at == 1 else "오른쪽 8"
    var entries := PackedStringArray()
    for key: String in local:
        entries.append(("● " if _marked(key) else "○ ") + str(local[key]))
    $Notes/Record/Current.text = "   ".join(entries) if entries else "이 구역에는 수집품 없음"
    var earned := PackedStringArray()
    for badge in _state.badges:
        if _state.has(badge.id):
            earned.append(badge.title)
    var latest := "미달성" if earned.is_empty() else earned[-1]
    $Notes/Record/Medals.text = "%d / %d    ·    %s" % [earned.size(), _state.badges.size(), latest]
    $Notes/Record/Controls.text = "%s   ·   Lv. %d" % [_state.version(), _state.rank()]
    var move := "A / D   이동     E   조사"
    if _state.has("ACH_TRAIN"):
        move += "     H   목표"
    var actions := PackedStringArray()
    var tools := PackedStringArray()
    if _state.has("MOV_BASE"):
        move += "     S   앉기     Space   점프"
        actions.append("Shift   대시" if _state.has("MOV_DASH") else "Shift   달리기")
    if _state.has("MOV_DASH"):
        actions.append("Space   벽 도약")
    if _state.has("UI_MAP"):
        actions.append("M   지도")
    if _state.has("ECO_CALL"):
        actions.append("C   작업대")
    if _state.has("SYS_INTER") and _record.zone in range(1, 6):
        actions.append("V   제보")
    for item in [["SYS_THERM","Q   열감"], ["SYS_ECHO","R   잔상"], ["MOV_WIRE","F   와이어"],
            ["SYS_REVERT","X   역전"], ["ACH_DEEP","T   원격 전환"], ["ACH_FINAL","V   재도전"]]:
        if _state.has(item[0]) and (item[0] != "ACH_DEEP" or _record.zone == 5):
            tools.append(item[1])
    $Notes/Record/Move.text = move
    $Notes/Record/Action.text = "    ".join(actions)
    $Notes/Record/Tools.text = "    ".join(tools)
