extends Control
signal picked(index: int)
signal removal(index: int)

const Journal := preload("res://case/journal.gd")
const Status := Journal.Status
@export var views: Array[Texture2D]
var writing := false
var resume_at_gate := false
var selected := 0
var entries: Array = []
var cards: Array = []
var story: Node
var journal: RefCounted
@onready var filled_y: float = $Auto/Site.position.y


func _ready() -> void:
    # These are independent display copies of up to eight decoded saves.
    # The journal keeps its bounded previews for the next time we open.
    hidden.connect(_close_list)
    cards = [$Auto] + $List.get_children() + [$Quick]
    for i in cards.size():
        cards[i].pressed.connect(_pick.bind(i))
        cards[i].focus_entered.connect(_focus.bind(i))
    $Delete.pressed.connect(remove_selected)
    $List.sort_children.connect(_align_delete)


func _close_list() -> void:
    entries.clear()


func populate(source: RefCounted, chapters: Node, save_mode: bool, start := -1, automatic: Dictionary = {}) -> void:
    journal = source
    story = chapters
    writing = save_mode
    entries = journal.previews(automatic)
    var first_empty := -1
    for i in cards.size():
        var entry: Dictionary = entries[i]
        _fill(cards[i], entry, i)
        if first_empty < 0 and i in range(1, Journal.COUNT + 1) and entry.status == Status.EMPTY:
            first_empty = i
    $Quick.visible = not writing and entries[Journal.QUICK].status != Status.EMPTY
    for node in [$Note, $Divide]:
        node.visible = not $Quick.visible
    $Auto.size.x = $Quick.size.x if $Quick.visible else size.x
    var target := start
    if target < 0 or not cards[target].visible or cards[target].disabled:
        target = first_empty if writing else 0
        if target < 0 or cards[target].disabled or not writing and entries[0].state.is_empty():
            target = -1
            for i in range(1, cards.size()):
                if cards[i].disabled or not cards[i].visible:
                    continue
                if writing or not entries[i].state.is_empty():
                    target = i
                    break
                # A damaged manual or quick slot is selectable for deletion
                # only. Prefer a playable save further down the list.
                if target < 0:
                    target = i
    $Note.text = "수동 저장은 아래 여섯 칸에 남긴다." if writing else "조사가 진행될 때 자동으로 저장한다."
    if writing and resume_at_gate:
        $Note.text = "불러오면 구역 입구에서 시작한다."
    if target >= 0:
        cards[target].grab_focus()
        _focus(target)
    else:
        selected = -1
        $Delete.hide()
        $Playtime.hide()
        $Foot.write("새 버전의 기록이거나 접근할 수 없어 덮어쓰지 않는다.")
        get_parent().get_node("Back").grab_focus()


func refresh_saved(index: int, updated: Dictionary) -> void:
    # On this open page only the automatic and chosen records were written.
    # Reopening or refocusing refreshes all eight. Picking any other card
    # still compares its current contents with the displayed record.
    for id: int in [Journal.AUTO, index]:
        var entry: Dictionary = updated.get(id, {})
        if entry.is_empty() or entry.status != Status.READY:
            populate(journal, story, true, selected)
            return
        entries[id] = entry
        _fill(cards[id], entry, id)
    # Completion may arrive after a new hover, arrow, or press on Back.
    # Redraw the changed card without moving keyboard focus.
    if selected == index:
        _focus(index)


func move_card(code: int, focus: Control) -> bool:
    var index := selected if focus == $Delete else cards.find(focus)
    if index < 0:
        return false
    # The top row contains Auto and, if present, Quick. Skip holes in
    # sparse profiles without drifting into Delete or the wrong column.
    var row := 0 if index in [0, Journal.QUICK] else (index + 1) >> 1
    var col := int(index == Journal.QUICK or (row > 0 and index % 2 == 0))
    var dy := int(code in [KEY_DOWN,KEY_S]) - int(code in [KEY_UP,KEY_W])
    var dx := int(code in [KEY_RIGHT,KEY_D]) - int(code in [KEY_LEFT,KEY_A])
    if dy == 0 and dx == 0:
        return false
    if dx != 0 and col + dx not in [0,1]:
        return true
    row += dy
    while row in range(4):
        var pair := [0,Journal.QUICK] if row == 0 else [row*2-1,row*2]
        for column in ([col+dx] if dx else [col,1-col]):
            var candidate: Button = cards[pair[column]]
            if candidate.visible and not candidate.disabled:
                candidate.grab_focus()
                return true
        if not dy:
            break
        row += dy
    return true


func scroll(direction: int, from_edge := false) -> void:
    var order := [0,Journal.QUICK,1,2,3,4,5,6]
    var at := order.find(selected)
    if from_edge:
        at = -1 if direction > 0 else 0
    for offset in range(1,order.size()+1):
        var card: Button = cards[order[posmod(at + direction*offset, order.size())]]
        if card.visible and not card.disabled:
            card.grab_focus()
            return


func duration(elapsed: int) -> String:
    if elapsed < 60:
        return "플레이 시간   1분 미만"
    if elapsed < 3600:
        return "플레이 시간   %d분" % (elapsed / 60)
    return "플레이 시간   %d시간 %02d분" % [elapsed / 3600, elapsed / 60 % 60]


func _fill(card: Button, entry: Dictionary, index: int) -> void:
    var valid: bool = not entry.state.is_empty()
    # A damaged manual record still has a Delete action. Empty slots
    # can be written, but cannot be destinations on the Load page.
    card.disabled = entry.status == Status.BLOCKED or (writing and index == Journal.AUTO) or (
            not writing and not valid and (index == Journal.AUTO or entry.status != Status.DAMAGED))
    card.focus_mode = Control.FOCUS_NONE if card.disabled else Control.FOCUS_ALL
    card.mouse_default_cursor_shape = Control.CURSOR_ARROW if card.disabled else Control.CURSOR_POINTING_HAND
    card.modulate.a = 0.58 if card.disabled and entry.status == Status.EMPTY else 1.0
    card.get_node("Highlight").hide()
    card.get_node("Index").text = "빠른" if index == Journal.QUICK else ("%02d" % index if index else "자동")
    card.get_node("Photo").visible = valid
    card.get_node("Letter").visible = not valid
    var site := card.get_node("Site")
    site.position.y = filled_y if valid else 37.0
    card.get_node("Date").visible = valid
    card.get_node("Progress").visible = valid
    if not valid:
        site.write({Status.EMPTY:"빈 기록",Status.DAMAGED:"손상된 기록",Status.BLOCKED:"보호된 기록"}[entry.status])
        return
    var info: Dictionary = journal.summary(entry)
    var photo: TextureRect = card.get_node("Photo/Image")
    photo.texture = views[info.zone]
    photo.material.set_shader_parameter("block",float(info.block))
    photo.material.set_shader_parameter("color_ink",info.color)
    site.write("%d장   %s" % [info.chapter,story.get_child(info.zone).region])
    var progress := "게임 Lv. %d     복원  %d / %d" % [info.rank,info.features,info.total]
    if info.prologue:
        progress = "첫 의뢰   ·   검열 전"
    elif info.features == 0:
        progress = "검열 후   ·   복원  0 / %d" % info.total
    card.get_node("Progress").write("%s   ·   백업" % progress if entry.status == Status.BACKUP else progress)
    card.get_node("Date").write(info.date)


func _align_delete() -> void:
    # Moving to a footer button would focus every card the mouse crosses.
    # Keep one tab stop and put it beside the selected record's date.
    if selected > 0 and $Delete.visible:
        $Delete.global_position = cards[selected].get_node("RemoveHere").global_position


func _focus(index: int) -> void:
    selected = index
    for i in cards.size():
        cards[i].get_node("Highlight").visible = i == index
    var entry: Dictionary = entries[selected]
    $Delete.visible = index > 0 and entry.status not in [Status.EMPTY, Status.BLOCKED]
    _align_delete()
    # The time belongs to the record under the cursor, even on the Save
    # page. Old single-file saves had no clock.
    $Playtime.visible = not entry.state.is_empty() and not entry.get("legacy", false)
    if $Playtime.visible:
        $Playtime.write(duration(int(entry.state.seconds)))
    $Foot.write(_hint(entry))


func _hint(entry: Dictionary) -> String:
    match entry.status:
        Status.BLOCKED:
            return "새 버전의 기록이거나 접근할 수 없어 덮어쓰지 않는다."
        Status.DAMAGED:
            return "손상된 기록이다. 덮어쓰려면 한 번 더 확인한다." if writing else "복구할 백업이 없다. 삭제하려면 ‘지우기’를 누른다."
        Status.EMPTY:
            return "이 칸에 현재 조사를 저장한다." if writing else "이 칸에는 저장한 기록이 없다."
        Status.BACKUP:
            return "백업이 남아 있는 칸이다." if writing else "이전 백업에서 이어 간다."
    if writing:
        return "이 칸에 덮어쓰려면 한 번 더 확인한다."
    if not entry.state.city.is_empty():
        var point := Journal.City.street_point(entry.state.city)
        return "이 구역 입구에서 이어 간다." if point.is_empty() else "저장한 위치에서 이어 간다."
    if entry.state.first.is_empty():
        return "처음 받은 의뢰부터 이어 간다."
    if entry.state.first.stage == Journal.Book.Stage.SOLVED:
        return "첫 사건을 마치고 중앙역으로 향한다."
    return "우체국 골목에서 이어 간다."


func _pick(index: int) -> void:
    if not cards[index].visible or cards[index].disabled:
        return
    _focus(index)
    var entry: Dictionary = entries[index]
    if entry.status == Status.BLOCKED or (not writing and entry.state.is_empty()):
        return
    picked.emit(index)


func remove_selected() -> void:
    if $Delete.visible and selected > 0:
        removal.emit(selected)
