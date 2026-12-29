extends CanvasLayer
const Bindings := preload("res://interface/keys/bindings.gd")
const Paragraph := preload("res://interface/press/paragraph.gd")
const Typeset := preload("res://interface/language/typeset.gd")
const Ledger := preload("res://city/book/ledger.gd")
const INSERT_LINKS := ["Action/Map", "Action/Desk", "Action/CaseLog", "Other/Badges", "Compare"]
## Route.tscn과 Notes.tscn에서 각 지면을 편집한다. 먼저 펼친 쪽만 준비한다.
## 삽화는 우체국부터 각 사건의 단서 A와 B 순으로 넣는다.

signal route_mounted
signal notes_opened
signal closed(destination: int)
signal freight_requested(destination: int)
signal badges_requested()
signal reference_requested(code: int)
signal sound(id: StringName)

@export var illustrations: Array[Texture2D]
@export var scenery: Array[Texture2D]
@export var cutout: Material
@export var ink: Material
@export var terms: PackedStringArray
@export var route_scene: PackedScene
@export var notes_scene: PackedScene
@export var ledger_scene: PackedScene
@export var details_scene: PackedScene
@export var archive_scene: PackedScene
var _exhibit: Control
var _accounts: Control
var _details: Control

var _notes: Control
var _route_sheet: Control
@onready var _prefs := get_tree().get_first_node_in_group(&"player_preferences")
@export_range(1,5) var clue_point_step := 3
var _objective := ""
var _thread: Line2D
var _path: PackedVector2Array
var _draw: Tween
var _state: RefCounted
@export_range(6.0, 18.0, 0.5) var reading_fps := 12.0
var _art: TextureRect
var _reader: Sprite2D
var _reading_time := 0.0

var _pins: Array[Node]
var _select_delay: Timer
var _depart_button: Button
var _hovered_stop := -1
var _wait_seconds := 0
var _slots: Array
var _page: Control
var _ledger: Control
var _link_width: float

var _story: Node
var _record: Node
var _challenge_zone := -1
var tracked := -1
var _at := 0
var _last := 0
var _cursor := 0
var _pair := 0
var _map := false
var _mapped_case := -1
var _found := [false, false]


func _ready() -> void:
    hide()
    set_process(false)
    visibility_changed.connect(_cancel_preview)
    if _prefs:
        _prefs.changed.connect(_refit_notes)


func _text_step() -> int:
    return _prefs.values.type_size if _prefs else 0


func _refit_notes() -> void:
    if visible and _notes and not _map and _story:
        _goal(_objective)
        _case(true)


func _bind_notes() -> void:
    _notes = notes_scene.instantiate()
    _notes.hide()
    add_child(_notes)
    move_child(_notes, $Turn.get_index())
    _page = $Notes/Case
    _ledger = $Notes/Record
    _thread = $Notes/Case/Thread
    _path = _thread.points
    _link_width = $Notes/Case/Connection.size.x
    _slots = [$Notes/Case/First, $Notes/Case/Second]
    _art = $Notes/Record/Marginalia
    _reader = $Notes/Record/Marginalia/Reading
    $PageMotion.bind_notes(_notes)
    _reader.frame_changed.connect($Turn.refresh)
    for prompt in [$Notes/Help/Page, $Notes/Help/Pick, $Notes/Help/Apply]:
        prompt.activated.connect(_command)
    for part in $Notes/Record/Plan.get_children():
        part.activated.connect(_reference)
    $Notes/Case/Archive.pressed.connect(_read_letter)
    for i in _slots.size():
        _slots[i].pressed.connect(_choose.bind(i))
    $Notes/Case/Prev.pressed.connect(_turn.bind(-1))
    $Notes/Case/Next.pressed.connect(_turn.bind(1))
    $Notes/Record/ToBadges.pressed.connect(badges_requested.emit)
    $Notes/Dispatch/Open.pressed.connect(_toggle_ledger)
    $Notes/Details.pressed.connect(_toggle_details)
    $Notes/Fold.pressed.connect(_close)
    $Notes/ToRoute.pressed.connect(_switch.bind(true))


func _bind_route() -> void:
    _route_sheet = route_scene.instantiate()
    _route_sheet.hide()
    add_child(_route_sheet)
    move_child(_route_sheet, 0)
    _pins = $Route/Stops.get_children()
    _select_delay = $Route/SelectDelay
    _depart_button = $Route/Depart
    $PageMotion.bind_route(_route_sheet)
    _select_delay.timeout.connect(_preview_stop)
    $Route/Keys.activated.connect(_command)
    for i in _pins.size():
        for target in [_pins[i], _pins[i].get_node("Point")]:
            target.pressed.connect(_depart.bind(i))
            target.gui_input.connect(_aim_stop.bind(i))
    $Route/Fold.pressed.connect(_close)
    $Route/ToPages.pressed.connect(_switch.bind(false))
    for button in [_depart_button,$Route/Freight]:
        button.mouse_entered.connect(_cancel_preview)
    _depart_button.pressed.connect(func(): _depart(_at))
    $Route/Freight.pressed.connect(_freight)
    route_mounted.emit()


func open(is_map: bool, story: Node, record: Node, goal: String, challenge := false, example := false) -> void:
    _challenge_zone = record.zone if challenge else -1
    if is_map and not record.growth.has("UI_MAP"):
        return
    _close_letter()
    _story = story
    _record = record
    _state = record.growth
    _last = mini(record.level, story.get_child_count() - 1)
    var show_pair: bool = not is_map and (example or _state.runs.erase("try_UI_BOARD")) and _state.has("UI_BOARD")
    _at = 0 if show_pair else record.zone
    _objective = goal
    show()
    _switch(is_map, true)
    if show_pair:
        _choose(0)
        _choose(1)


func _prepare_notes() -> void:
    if not _notes:
        _bind_notes()
    _reader.visible = _state.motion_stage() == 4 and _state.owl_moving()
    _art.self_modulate.a = 0.0 if _reader.visible else 1.0
    _reading_time = 0.0
    _reader.frame = 0
    var grade: int = _state.count_branch("GFX")
    $Notes/Album.material.set_shader_parameter("pigment", clampf(grade / 7.0, 0.0, 1.0))
    $Notes/Case/Snapshot/Tape.visible = _state.has("UI_GUIDE")
    $Notes/Case/Washi.visible = _state.has("UI_BOARD")
    _goal(_objective)
    _ledger_page(false)


func _goal(goal: String) -> void:
    var lead: Label = _ledger.get_node("Goal")
    var objective := goal.trim_suffix("Tab   수첩").strip_edges().trim_suffix("·").strip_edges()
    var step := _text_step()
    lead.set_meta(&"paragraph_point_size",Typeset.reading_point(lead,step,2))
    lead.text = Paragraph.balance(lead, objective,0.0,true)
    var plan := $Notes/Record/Plan
    plan.display(objective, 28+2*step, int(lead.size.x) - 4, lead.get_theme_font("font"))
    # Only link destinations. An instruction to question someone must not
    # press E on whatever happens to be standing behind the book.
    for part in plan.get_children():
        part.clickable = part.visible and _is_link(part.keys)
    lead.visible = not plan.visible
    $Notes/Record/Arrow.visible = (not plan.visible and lead.get_line_count() <= 3) or (plan.visible and plan.get_combined_minimum_size().y <= 138)


func _is_link(keys: String) -> bool:
    match keys:
        "B": return not badges_requested.get_connections().is_empty()
        "M": return _state.has("UI_MAP")
        "C": return _state.has("ECO_CALL") and not reference_requested.get_connections().is_empty()
        "P": return _state.resonance() == 3 and not reference_requested.get_connections().is_empty()
        "N": return not reference_requested.get_connections().is_empty()
    return false


func _reference(code: int) -> void:
    if not visible or _map or _accounts_open() or exhibit_open():
        return
    match code:
        KEY_M: _command(KEY_M)
        KEY_B: badges_requested.emit()
        KEY_N, KEY_C, KEY_P: reference_requested.emit(code)


func comparison_available() -> bool:
    return _details != null and _details.get_node("Compare").is_visible_in_tree()


func suspend() -> void:
    _cancel_preview()
    $Turn.cancel()
    hide()


func resume(goal: String, challenge := false) -> void:
    # Refresh progress while preserving the open spread, chosen clue,
    # unfinished comparison, open insert, and selected tram stop.
    _challenge_zone = _record.zone if challenge else -1
    _objective = goal
    if not _map:
        var ledger_open := _accounts_open()
        _prepare_notes()
        _case(true)
        if ledger_open:
            _ledger_page(true)
    show()
    if _map:
        _route()
    set_process(_wait_seconds > 0 if _map else _reader.visible)


# 한글 음절 단위의 자동 줄바꿈을 피하고 어절 사이에서 줄을 바꾼다.
func _lines(value: String, font: Font, size: int, width: float) -> String:
    var rows := PackedStringArray()
    var line := ""
    for part in value.split(" ", false):
        var next := part if line.is_empty() else line + " " + part
        if not line.is_empty() and font.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
            rows.append(line)
            line = part
        else:
            line = next
    rows.append(line)
    return "\n".join(rows)


func _close(destination := -1) -> void:
    if not visible:
        return
    _set_details(false)
    _close_letter()
    set_process(false)
    hide()
    closed.emit(destination)


func _process(delta: float) -> void:
    if not visible:
        return
    if _map:
        # Field time stops in the book. Only the next tram continues to count down.
        _state.tick_tram(delta)
        var left: int = _state.tram_wait()
        if left != _wait_seconds:
            _ticket(left)
        if not left:
            set_process(false)
        return
    if $Turn.visible or _accounts_open() or $Notes/Insert.visible or exhibit_open():
        return
    var count := _reader.hframes * _reader.vframes
    _reading_time = fmod(_reading_time + delta*reading_fps,count)
    _reader.frame = int(_reading_time)


func exhibit_open() -> bool:
    return _exhibit != null and _exhibit.visible


func _close_letter() -> void:
    if _exhibit:
        _exhibit.cancel()


func _read_letter() -> void:
    if _at != 0 or _map or $Notes/Insert.visible or _accounts_open():
        return
    $Turn.cancel()
    if not _exhibit:
        _exhibit = archive_scene.instantiate()
        # Keep the original letter scene. In the notebook it owns the
        # click and stays off the two page-printing viewports.
        _exhibit.visibility_layer = $Turn.visibility_layer
        _exhibit.mouse_filter = Control.MOUSE_FILTER_STOP
        add_child(_exhibit)
        _exhibit.gui_input.connect(_letter_click)
    _exhibit.archive(_record.level == 7, _state)


func _letter_click(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        _close_letter()
        get_viewport().set_input_as_handled()


func handle_key(event: InputEventKey) -> void:
    if not visible or not event.pressed or event.echo:
        return
    _command(Bindings.code(event))


func _command(key: int) -> void:
    if exhibit_open():
        if key in [KEY_E,KEY_ESCAPE,KEY_TAB,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_F]:
            _close_letter()
        return
    if key == KEY_F and _map:
        _freight()
        return
    if key == KEY_F and _at == 0 and not _map:
        _read_letter()
        return
    if _accounts_open():
        if key in [KEY_F2, KEY_ESCAPE, KEY_TAB]:
            _toggle_ledger()
        return
    if key == KEY_F2 and not _map and not $Notes/Insert.visible:
        _toggle_ledger()
        return
    if key == KEY_F1 and not _map:
        _toggle_details()
        return
    if not _map and $Notes/Insert.visible:
        if key in [KEY_TAB, KEY_ESCAPE]:
            _toggle_details()
        elif key == KEY_M and _state.has("UI_MAP"):
            _switch(true)
        return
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
                $Turn.cancel()
                _cursor = 1 - _cursor
                sound.emit(&"select")
                _focus_slots()
        KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
            if _map:
                _depart(_at)
            else:
                _choose(_cursor)


func _accounts_open() -> bool:
    return _accounts != null and _accounts.visible


func _toggle_ledger() -> void:
    var opening := not _accounts_open()
    if not $PageMotion.turn(1 if opening else -1, true):
        sound.emit(&"select")
    _ledger_page(opening)


func _ledger_page(active: bool) -> void:
    for item in [_page,_ledger,$Notes/Dispatch,$Notes/Help,$Notes/Details,$Notes/Fold]:
        item.visible = not active
    $Notes/ToRoute.visible = not active and _state.has("UI_MAP")
    if active:
        if not _accounts:
            _accounts = ledger_scene.instantiate()
            $Notes.add_child(_accounts)
            $Notes.move_child(_accounts, $Notes/Help.get_index())
            _accounts.get_node("Back").pressed.connect(_toggle_ledger)
        _accounts.display(_state)
    elif _accounts:
        _accounts.hide()


func _toggle_details() -> void:
    sound.emit(&"select")
    _set_details(not $Notes/Insert.visible)


func _set_details(active: bool) -> void:
    if not _notes:
        return
    if active:
        if not _details:
            _details = details_scene.instantiate()
            $Notes/Insert.add_child(_details)
            _details.get_node("Back").pressed.connect(_toggle_details)
            for path in INSERT_LINKS:
                _details.get_node(path).activated.connect(_reference)
        _fill_details()
    $Notes/Curtain.visible = active
    $Notes/Insert.visible = active
    $PageMotion.details(active)


func _switch(to_map: bool, initial := false) -> void:
    _set_details(false)
    _map = to_map
    if _map:
        _mapped_case = -1 if initial else _at
        if not _route_sheet:
            _bind_route()
        if _accounts_open():
            _ledger_page(false)
    else:
        _prepare_notes()
    if _route_sheet:
        _route_sheet.visible = _map
    if _notes:
        _notes.visible = not _map
    # Looking at a route need not undo a half-finished clue pairing. A new
    # destination still opens its own page, with its own evidence.
    _turn(0, not initial and not _map and _at == _mapped_case)
    set_process(_wait_seconds > 0 if _map else _reader.visible)
    var pin: Control = _pins[_record.zone].get_node("Point") if _map else null
    $PageMotion.open_page(_map, _state.has("UI_GUIDE"), pin)
    if not _map:
        notes_opened.emit()


func _turn(step: int, keep_selection := false) -> void:
    _cancel_preview()
    if _map or not step or not _last or not $PageMotion.turn(step):
        sound.emit(&"select")
    _at = posmod(_at + step, _last + 1)
    if _map:
        _route()
    else:
        _case(keep_selection)


func _cancel_preview() -> void:
    _hovered_stop = -1
    if _select_delay:
        _select_delay.stop()


func _aim_stop(event: InputEvent, index: int) -> void:
    # The way to the fare buttons crosses other stops. Only preview after
    # the pointer rests on a stop. A direct click still departs immediately.
    if not event is InputEventMouseMotion or event.relative.is_zero_approx():
        return
    if not _map or index > _last or index == _at or event.button_mask:
        _cancel_preview()
        return
    _hovered_stop = index
    _select_delay.start()


func _preview_stop() -> void:
    var index := _hovered_stop
    _hovered_stop = -1
    if not visible or not _map or index < 0 or index > _last or index == _at:
        return
    var hit := get_viewport().gui_get_hovered_control()
    if not hit or (hit != _pins[index] and not _pins[index].is_ancestor_of(hit)):
        return
    _select_stop(index)


func _select_stop(index: int) -> void:
    if index == _at:
        return
    _at = index
    sound.emit(&"select")
    _route()


func _ticket(seconds: int) -> void:
    _wait_seconds = seconds
    var here: bool = _at == _record.zone
    var waiting := not here and seconds > 0
    var caption := "지금 여기" if here else "전차 타기"
    if waiting:
        caption = "다음 전차까지 %d초" % seconds
    _depart_button.disabled = waiting or here
    _depart_button.mouse_default_cursor_shape = Control.CURSOR_ARROW if waiting or here else Control.CURSOR_POINTING_HAND
    _depart_button.accessibility_name = caption
    $Route/Depart/Guide.assign("" if waiting else "E", caption)


func _route() -> void:
    for i in _pins.size():
        var pin: Button = _pins[i]
        pin.disabled = i > _last
        pin.text = ("    " if pin.disabled else "") + _story.get_child(i).region
        pin.get_node("Lock").visible = pin.disabled
        pin.mouse_default_cursor_shape = Control.CURSOR_ARROW if pin.disabled else Control.CURSOR_POINTING_HAND
        pin.set_pressed_no_signal(i == _at)
        pin.get_node("Point").visible = not pin.disabled
        pin.get_node("Point").self_modulate=Color("82f1ff") if i==tracked else Color.WHITE
        if i==tracked and not pin.disabled:
            pin.text="● "+pin.text
        var slip := pin.get_node_or_null("Point/ReturnSlip")
        if slip:
            slip.visible = _record.recipient_at(i) > 0 and not _record.hides_addresses()
        pin.get_node("Point/Notch").visible = not pin.disabled and not _record.seal_on_map(i).is_empty()
    var on_site: bool = _at == _record.zone
    $Route/Origin.text = "현재 위치" if on_site else "출발  ·  " + _story.get_child(_record.zone).region
    $Route/Target.text = _story.get_child(_at).region
    _ticket(_state.tram_wait())
    var stamped: String=_record.seal_on_map(_at)
    $Route/Freight.visible=_record.freight(_at)
    $Route/Limited.visible=not $Route/Freight.visible
    $Route/Limited.text = "운행 중   %d / %d" % [_last + 1, _pins.size()] if not stamped else "마름모   ·   "+stamped
    if _at==tracked:
        $Route/Limited.text="현장 물증 추적 중"
    elif _record.recipient_at(_at) > 0 and not _record.hides_addresses():
        $Route/Limited.text = "%s에게 건네기" % _story.get_child(_at).speaker
    elif _at == 0 and _record.waiting_at_bench():
        $Route/Limited.text = "우체국 벤치"
    _plot_route(on_site)
    var area: Dictionary = _state.archive.get(str(_at), {})
    var mask := int(area.get("mask", 0))
    var eligible := 3
    if _state.has("ECO_STAMP"):
        eligible |= 4
    if _state.has("ECO_ARCHIVE"):
        eligible |= 8
    if _state.reopens(area, eligible):
        mask = 0
    var left := 0
    for bit in [1, 2, 4, 8]:
        if (eligible & bit) and not (mask & bit):
            left += 1
    var missing := 0
    for tag in _record.RARE:
        if tag.begins_with("%d:" % _at) and not _record.has(tag):
            missing += 1
    $Route/Remaining.text = "미수집  %d개      남은 균열  %d개" % [missing, left]
    if _at <= 4 and _state.PENCIL.learned(_state.runs,"post"):
        if not missing:
            $Route/Remaining.text = tr("기록 회수 완료   ·   균열 %d개") % left
        elif _at in [1,2] and not _record.has("%d:echo" % _at):
            $Route/Remaining.text = tr("미수집 %d개 (잔상 포함)   ·   균열 %d개") % [missing,left]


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


func _freight() -> void:
    if not visible or not _map or not _record.freight(_at):
        return
    _set_details(false)
    _close_letter()
    set_process(false)
    hide()
    freight_requested.emit(_at)


func _depart(index: int) -> void:
    if index > _last:
        return
    _cancel_preview()
    if index == _record.zone:
        _close()
    elif _state.tram_wait() > 0:
        _select_stop(index)
    else:
        _close(index)


func _marked(tag: String) -> bool:
    return _record.has("%d:%s" % [_at, tag])


func _case(keep_selection := false) -> void:
    var chapter := _story.get_child(_at)
    # 첫 사건은 중앙역에서 메모를 고친 뒤에야 끝난다.
    var complete: bool = _state.research.closed(0) if _at == 0 else _marked("won")
    _page.get_node("Index").text = "사건 수첩    %02d / %02d" % [_at + 1, _last + 1]
    Typeset.line($Notes/Case/Index)
    _page.get_node("Snapshot/Scenery").texture = scenery[_at]
    _page.get_node("Title").text = chapter.case_title(_state.research)
    $Notes/Case/Archive.visible = _at == 0
    $Notes/Case/Archive.tooltip_text = _story.archive
    $Notes/Case/Theory.visible = _at == 0
    if _at == 0:
        $Notes/Case/Theory.text = _story.hypothesis[0]
        $Notes/Case/Theory/Correction.visible = _story.conclusion(_record) > 0
    _page.get_node("Snapshot/Place").text = chapter.region
    if _at > 0 and _marked("npc"):
        _page.get_node("Snapshot/Place").text += "   /   " + chapter.speaker
    if _at == _challenge_zone:
        _page.get_node("Snapshot/Place").text = tr("%s  ·  증언 반박 가능") % tr(chapter.speaker)
    _page.get_node("Stamp/Status").text = "해결" if complete else "조사 중"
    if not keep_selection:
        _pair = 0
    for i in 2:
        _found[i] = _at == 0 or _marked("a" if i == 0 else "b")
        var card: Button = _slots[i]
        card.disabled = not _found[i] or not _state.has("UI_BOARD")
        card.mouse_default_cursor_shape = Control.CURSOR_ARROW if card.disabled else Control.CURSOR_POINTING_HAND
        var icon: TextureRect = card.get_node("Object")
        var watch: bool = _at == 1 and i == 0
        icon.texture = null if watch else illustrations[2 * _at + i]
        if i == 0:
            icon.get_node("Watch").visible = watch
        icon.material = cutout if _at == 0 or (_at == 3 and i == 1) else ink
        icon.visible = _found[i]
        card.get_node("Unknown").visible = not _found[i]
        card.get_node("Heading").text = chapter.clue_name(i,_state.research) if _found[i] else "단서  %02d" % (i+1)
        Typeset.reading_line(card.get_node("Heading"),_text_step(),2)
        var note: String = chapter.clue_note(i,_state.research) if _found[i] else "미발견"
        var text: RichTextLabel = card.get_node("Note")
        # 시각과 사물 이름처럼 함께 강조될 어절은 한 줄에 붙인다.
        for term in terms:
            if " " in term:
                note = note.replace(term, term.replace(" ", "\u00a0"))
        var original_size := Typeset.reading_point(text,0,clue_point_step,&"normal_font_size")
        note = _lines(note, text.get_theme_font("normal_font"), original_size, text.size.x - 16.0).replace("\u00a0", " ")
        if _found[i] and _state.has("ACH_READ"):
            for term in terms:
                if not term.is_empty():
                    note = note.replace(term, "[color=#895300][b]" + term + "[/b][/color]")
        text.text = note
        Typeset.reading_note(text,_text_step(),clue_point_step)
        card.get_node("Tape").visible = _found[i]
    # Two cards side by side share the smaller size.
    var common := 99
    for card: Button in _slots:
        common = mini(common,card.get_node("Note").get_theme_font_size("normal_font_size"))
    for card: Button in _slots:
        card.get_node("Note").add_theme_font_size_override("normal_font_size",common)
        card.get_node("Note").add_theme_font_size_override("bold_font_size",common)
    if not keep_selection:
        _cursor = 1 if _found[1] and not _found[0] else 0
    _focus_slots()
    _record_page()


func _focus_slots() -> void:
    $Turn.refresh()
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
        _slots[i].get_node("Emphasis").visible = not mark.is_empty()
    var selectable: bool = unlocked and (_found[0] or _found[1])
    $Notes/Help/Pick.visible = selectable
    $Notes/Help/Apply.visible = selectable
    $Notes/Case/Deduction.text = "추리 기록" if _pair == 3 else "단서 조합"
    if _pair != 3:
        _thread.hide()
    var message := "작업대에서 ‘단서 조합과 탐지’ 복원 필요"
    var revision: int = _story.conclusion(_record) if _at == 0 else 0
    if _pair == 3:
        message = _story.findings[revision] if _at == 0 else _story.get_child(_at).connection(_state.research, _record.level == 7)
    elif _at == 0 and revision and not _pair:
        $Notes/Case/Deduction.text = "추리 기록"
        message = _story.hypothesis[revision]
    elif unlocked and not (_found[0] and _found[1]):
        message = "단서 수집   %d / 2" % _found.count(true)
    elif unlocked:
        message = "두 번째 단서 선택" if _pair else "조합할 단서 두 개를 차례로 선택"
    var link: Label = $Notes/Case/Connection
    link.text = message
    link.size.x = _link_width
    Typeset.reading_block(link,_text_step(),2)
    var face := link.get_theme_font("font")
    var size := link.get_theme_font_size("font_size")
    var width := face.get_string_size(tr(message), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
    if width > _link_width:
        # 원문은 그대로 두고 두 행의 길이가 비슷하도록 쪽지 폭을 맞춘다.
        var rows := _lines(tr(message), face, size, minf(_link_width, width * 0.58))
        if rows.count("\n") == 1:
            var longest := 0.0
            for row in rows.split("\n"):
                longest = maxf(longest, face.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
            link.size.x = minf(_link_width, longest + 10.0)
            Typeset.reading_block(link,_text_step(),2)


func _choose(i: int) -> void:
    $Turn.cancel()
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
    $Turn.refresh()
    _thread.get_node("SecondPin").visible = step >= _path.size() - 1


func _record_page() -> void:
    Ledger.summary(_state, $Notes/Dispatch)
    var can_open_badges := not badges_requested.get_connections().is_empty()
    $Notes/Record/ToBadges.visible = can_open_badges
    $Notes/Record/Achievements.visible = not can_open_badges
    if $Notes/Insert.visible:
        _fill_details()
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
    $Notes/Record/Current.visible = local.is_empty()
    for i in 4:
        var item := _ledger.get_node("Found%d" % i)
        item.visible = i < local.size()
        if item.visible:
            var key: String = local.keys()[i]
            item.get_node("Box").texture = preload("res://city/book/check.svg") if _marked(key) else preload("res://city/book/box.svg")
            item.get_node("Text").write(local[key])
            Typeset.reading_line(item.get_node("Text"),_text_step(),2)
    $Notes/Record/Wash.visible = local.size() > 1
    var earned := PackedStringArray()
    for badge in _state.badges:
        if _state.has(badge.id):
            earned.append(badge.title)
    var latest := "미달성" if earned.is_empty() else earned[-1]
    $Notes/Record/Medals.text = "%d / %d    ·    %s" % [earned.size(), _state.badges.size(), latest]
    Typeset.reading_line($Notes/Record/Medals,_text_step(),2)


func _fill_details() -> void:
    for path in INSERT_LINKS:
        var link := _details.get_node(path)
        link.clickable = _is_link(link.keys)
    _details.get_node("Stamps").text = "우표  %d" % _record.stamps()
    _details.get_node("Xp").text = "XP  %d" % _record.xp()
    var solved := int(_state.research.closed(0))
    for i in range(1, 7):
        solved += int(_record.has("%d:won" % i))
    _details.get_node("Total").text = "수집  %d / 15    ·    해결  %d / 7" % [_record.count_rare(), solved]
    _details.get_node("Controls").text = "%s   ·   Lv. %d" % [_state.version(), _state.rank()]
    var move := _details.get_node("Move")
    var action := _details.get_node("Action")
    var tools := _details.get_node("Tools")
    var other := _details.get_node("Other")
    _details.get_node("Compare").visible = _state.resonance() == 3
    move.get_node("Goal").visible = _state.has("ACH_TRAIN")
    for key in [move.get_node("Crouch"), move.get_node("Jump"), action.get_node("Sprint")]:
        key.visible = _state.has("MOV_BASE")
    action.get_node("Sprint").caption = "대시" if _state.has("MOV_DASH") else "달리기"
    action.get_node("Wall").visible = _state.has("MOV_DASH")
    action.get_node("Map").visible = _state.has("UI_MAP")
    action.get_node("Desk").visible = _state.has("ECO_CALL")
    tools.get_node("Heat").visible = _state.has("SYS_THERM")
    tools.get_node("Echo").visible = _state.has("SYS_ECHO")
    tools.get_node("Wire").visible = _state.has("MOV_WIRE")
    tools.get_node("Reverse").visible = _state.has("SYS_REVERT")
    tools.get_node("Gate").visible = _state.can_switch_layers(_record.zone)
    other.get_node("Observe").visible = not _state.research.negatives.entries.is_empty()
    other.get_node("Reports").visible = _state.has("SYS_INTER") and _record.zone in range(1,6)
    other.get_node("Relay").visible = _record.zone == 6 and _record.level == 7 and _state.relay_open()
    other.get_node("Rematch").visible = _state.has("ACH_FINAL")
