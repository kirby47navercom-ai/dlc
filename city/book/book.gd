extends CanvasLayer
## 에디터에서는 Route와 Notes의 눈 아이콘을 전환해 각 화면을 편집한다.
## 삽화는 우체국부터 각 사건의 단서 A와 B 순으로 넣는다.

signal closed(destination: int)
signal sound(id: StringName)

@export var illustrations: Array[Texture2D]
@export var cutout: Material
@export var ink: Material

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
    for i in _slots.size():
        _slots[i].pressed.connect(_choose.bind(i))
    $Notes/Case/Prev.pressed.connect(_turn.bind(-1))
    $Notes/Case/Next.pressed.connect(_turn.bind(1))
    $Notes/Fold.pressed.connect(_close)
    $Route/Fold.pressed.connect(_close)
    $Notes/ToRoute.pressed.connect(_switch.bind(true))
    $Route/ToPages.pressed.connect(_switch.bind(false))
    $Route/Depart.pressed.connect(func(): _depart(_at))


func open(is_map: bool, story: Node, record: Node, goal: String) -> void:
    if is_map and record.level < 2:
        return
    _story = story
    _record = record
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
            elif _record.level >= 2:
                _switch(true)
        KEY_A, KEY_LEFT:
            _turn(-1)
        KEY_D, KEY_RIGHT:
            _turn(1)
        KEY_W, KEY_UP, KEY_S, KEY_DOWN:
            if not _map and _record.level >= 4:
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
    $Notes/ToRoute.visible = _record.level >= 2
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
        pin.text = _story.get_child(i).region
        pin.disabled = i > _last
        pin.mouse_default_cursor_shape = Control.CURSOR_ARROW if pin.disabled else Control.CURSOR_POINTING_HAND
        pin.set_pressed_no_signal(i == _at)
        pin.get_node("Point").modulate = Color("98948d") if pin.disabled else Color.WHITE
    var on_site: bool = _at == _record.zone
    $Route/Origin.text = "현재 위치" if on_site else "출발  ·  " + _story.get_child(_record.zone).region
    $Route/Target.text = _story.get_child(_at).region
    $Route/Depart.text = "E   지도 접기" if on_site else "E   전차 타기"
    $Route/Limited.visible = _last < 6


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
    _page.get_node("Index").text = "사건 수첩    /    %02d" % (_at + 1)
    _page.get_node("Title").text = chapter.title
    _page.get_node("Place").text = chapter.region
    if _at > 0 and _marked("npc"):
        _page.get_node("Place").text += "   /   " + chapter.speaker
    _page.get_node("Status").text = "해결" if complete else "조사 중"
    _pair = 0
    for i in 2:
        _found[i] = _at == 0 or _marked("a" if i == 0 else "b")
        var card: Button = _slots[i]
        card.disabled = not _found[i] or _record.level < 4
        card.mouse_default_cursor_shape = Control.CURSOR_ARROW if card.disabled else Control.CURSOR_POINTING_HAND
        var icon: TextureRect = card.get_node("Object")
        icon.texture = illustrations[2 * _at + i]
        icon.material = cutout if _at == 0 or (_at == 3 and i == 1) else ink
        icon.visible = _found[i]
        card.get_node("Unknown").visible = not _found[i]
        card.get_node("Heading").text = chapter.clue_names[i] if _found[i] else "단서  %02d" % (i+1)
        card.get_node("Note").text = chapter.notes[i] if _found[i] else "아직 발견하지 못했어."
    _cursor = 1 if _found[1] and not _found[0] else 0
    _focus_slots()
    _record_page()


func _focus_slots() -> void:
    var unlocked: bool = _record.level >= 4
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
    if unlocked:
        $Notes/Help.text += "       W / S   단서 선택       E   맞춰 보기"
    $Notes/Case/Deduction.text = "추리 기록" if _pair == 3 else "단서 조합"
    var message := "온실에서 기능을 복구하면 단서를 조합할 수 있어."
    if _pair == 3:
        message = _story.get_child(_at).link
    elif unlocked and not (_found[0] and _found[1]):
        message = "이 사건의 단서를 두 개 다 모아야 해."
    elif unlocked:
        message = "남은 단서를 이어 봐." if _pair else "두 단서를 차례대로 골라 봐."
    $Notes/Case/Connection.text = message


func _choose(i: int) -> void:
    if _record.level < 4 or not _found[i]:
        return
    if _pair == 3:
        _pair = 0
    _pair ^= 1 << i
    _cursor = 1 - i
    sound.emit(&"reveal" if _pair == 3 else &"select")
    _focus_slots()


func _record_page() -> void:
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
    $Notes/Record/Current.text = "    ".join(entries) if entries else "이 구역은 별도로 수집할 기록이 없어."
    var medals := PackedStringArray()
    if _record.has("0:safe"):
        medals.append("금고 해독")
    if _complete_series("diary", 4):
        medals.append("일지 완독")
    if _complete_series("chest", 5):
        medals.append("검열 상자 전부 해제")
    if _record.level >= 7:
        medals.append("도시 복원")
    if _record.count_rare() == 15:
        medals.append("완전한 해상도")
    var caption := "  ·  ".join(medals.slice(0, 3)) if medals else "하역 골목 사건 해결"
    if medals.size() > 3:
        caption += "\n" + "  ·  ".join(medals.slice(3))
    $Notes/Record/Medals.text = caption
    var action := "Shift   달리기      E   조사"
    if _record.level >= 2:
        action += "      M   노선도"
    if _record.level >= 3:
        action = action.replace("달리기", "대시") + "      Space   벽 도약"
    $Notes/Record/Action.text = action
    var actions := ["Q   열감 투시", "R   잔상", "F   와이어", "X   검열 역전"]
    $Notes/Record/Tools.text = "      ".join(actions.slice(0, clampi(_record.level - 2, 0, actions.size())))


func _complete_series(tag: String, count: int) -> bool:
    for zone in count:
        if not _record.has("%d:%s" % [zone, tag]):
            return false
    return true
