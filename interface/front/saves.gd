extends Control
signal picked(index: int)
signal removal(index: int)

const Journal := preload("res://case/journal.gd")
const Status := Journal.Status
@export var views: Array[Texture2D]
var writing := false
var selected := 0
var entries: Array = []
var cards: Array = []
var story: Node
var journal: RefCounted


func _ready() -> void:
    cards = [$Auto] + $List.get_children() + [$Quick]
    for i in cards.size():
        cards[i].pressed.connect(_pick.bind(i))
        cards[i].focus_entered.connect(_focus.bind(i))
    $Delete.pressed.connect(remove_selected)


func populate(source: RefCounted, chapters: Node, save_mode: bool, start := -1) -> void:
    journal = source
    story = chapters
    writing = save_mode
    entries.clear()
    var first_empty := -1
    for i in cards.size():
        var entry: Dictionary = journal.inspect(i)
        entries.append(entry)
        _fill(cards[i], entry, i)
        if first_empty < 0 and i in range(1, Journal.COUNT + 1) and entry.status == Status.EMPTY:
            first_empty = i
    $Quick.visible = not writing and entries[Journal.QUICK].status != Status.EMPTY
    for node in [$Note, $Playtime, $Divide]:
        node.visible = not $Quick.visible
    $Auto.size.x = $Quick.size.x if $Quick.visible else size.x
    $Auto.disabled = writing
    $Auto.mouse_default_cursor_shape = Control.CURSOR_ARROW if writing else Control.CURSOR_POINTING_HAND
    $Auto.focus_mode = Control.FOCUS_NONE if writing else Control.FOCUS_ALL
    var target := start
    if target == -1 or not cards[target].visible:
        target = maxi(1, first_empty) if writing else 0
        if not writing and entries[0].state.is_empty():
            for i in range(1, cards.size()):
                if not entries[i].state.is_empty():
                    target = i
                    break
    $Note.text = "수동 저장은 아래 여섯 칸에 남긴다." if writing else "조사가 진행될 때 자동으로 저장한다."
    var elapsed: int = int(entries[0].state.get("seconds",0))
    $Playtime.text = duration(elapsed) if elapsed else ""
    cards[target].grab_focus()
    _focus(target)


func duration(elapsed: int) -> String:
    if elapsed < 60:
        return "플레이 시간   1분 미만"
    return "플레이 시간   %d시간 %02d분" % [elapsed / 3600, elapsed / 60 % 60]


func _fill(card: Button, entry: Dictionary, index: int) -> void:
    var valid: bool = not entry.state.is_empty()
    card.get_node("Highlight").hide()
    card.get_node("Index").text = "빠른" if index == Journal.QUICK else ("%02d" % index if index else "자동")
    card.get_node("Photo").visible = valid
    card.get_node("Letter").visible = not valid
    var site := card.get_node("Site")
    site.position.y = 8 if valid else 37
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
    card.get_node("Date").write(("빠른 저장   " if index == Journal.QUICK else "") + info.date.replace(" ", "  "))


func _focus(index: int) -> void:
    selected = index
    for i in cards.size():
        cards[i].get_node("Highlight").visible = i == index
    var entry: Dictionary = entries[selected]
    $Delete.visible = index > 0 and entry.status not in [Status.EMPTY, Status.BLOCKED]
    match entry.status:
        Status.BLOCKED:
            $Foot.text = "새 버전의 기록이거나 접근할 수 없어 덮어쓰지 않는다."
        Status.DAMAGED:
            $Foot.text = "손상된 기록이다. 덮어쓰려면 한 번 더 확인한다." if writing else "복구할 수 있는 백업이 없다."
        Status.EMPTY:
            $Foot.text = "이 칸에 현재 조사를 저장한다." if writing else "이 칸에는 저장한 기록이 없다."
        Status.BACKUP:
            $Foot.text = "백업이 남아 있는 칸이다." if writing else "이전 백업에서 이어 간다."
        _:
            if writing:
                $Foot.text = "이 칸에 덮어쓰려면 한 번 더 확인한다."
            elif not entry.state.city.is_empty():
                var clock := duration(int(entry.state.seconds)) + "   ·   " if entry.state.seconds else ""
                $Foot.text = clock + "이 구역 입구에서 이어 간다."
            else:
                if entry.state.first.is_empty():
                    $Foot.text = "처음 받은 의뢰부터 이어 간다."
                elif entry.state.first.stage == Journal.Book.Stage.SOLVED:
                    $Foot.text = "첫 사건을 마치고 중앙역으로 향한다."
                else:
                    $Foot.text = "우체국 골목에서 이어 간다."


func _pick(index: int) -> void:
    if not cards[index].visible or cards[index].disabled:
        return
    _focus(index)
    var entry: Dictionary = entries[index]
    if entry.status == Status.BLOCKED or (not writing and entry.state.is_empty()):
        return
    picked.emit(index)


func remove_selected() -> void:
    if $Delete.visible:
        removal.emit(selected)
