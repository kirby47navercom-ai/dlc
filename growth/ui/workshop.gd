extends CanvasLayer
const Bindings := preload("res://interface/keys/bindings.gd")
const Pointer := preload("res://interface/keys/pointer.gd")
const Typeset := preload("res://interface/language/typeset.gd")
const Paragraph := preload("res://interface/press/paragraph.gd")
## Invest.tscn과 Badges.tscn에서 각 지면을 편집한다.
## 투자와 업적 문구는 growth/catalog.tres를 참조한다. 결제와 저장은 호출 쪽에서 한다.

signal request_buy(id: String)
signal request_page(id: String)
signal part_seated(id: String)
signal closed()
signal sound(id: StringName)
signal settings_changed()
signal preview(id: String)

@export_group("복원 미리보기")
@export var route_map: Texture2D
@export_range(.5,3,.1,"suffix:s") var city_reveal_time := 2.0
@export_range(.5,3,.1,"suffix:s") var reply_time := 1.4

@export_group("복원 레버")
@export_range(0.14, 0.38, 0.005, "suffix:s") var handle_time := 0.22
@export_range(0.02, 0.12, 0.005, "suffix:s") var catch_time := 0.055

const FILES:=preload("res://casework/files.tres")
const CATALOG := preload("res://growth/catalog.tres")
const INK := Color("3c3029")
const MUTED := Color("73533d")
const MINT := Color("d9e8f1")
const GOLD := Color("ffe478")
const CREAM := Color("fff5db")
const VERMILION := Color("a4382c")
const BADGE_COLUMNS := 5
const FILM_TAB := 5
const TUNING_TAB := 6

@export_group("작업대 지면")
@export var invest_scene: PackedScene
@export var badges_scene: PackedScene

var _invest_page: Control
var _badge_album: Control
var _tabs: Array[Node]
var _layouts: Array[Node]
var _handle: TextureRect
var _buy_key: Control
var _rows: Array[Node]
var _choice: Control
var _graphics: Control
var _faces: Control
var _photo: ShaderMaterial
var _medals: Array[Node]
var _reward: Control
var _options: Array
var _slider: HSlider
var _sliding := false
var _prepare_view: Callable

var _state: RefCounted
var _groups: Array[Array] = []
var _titles := {}
var _recommended := ""
var observed: Node2D
var _registry
var _linked_part := ""
var _next_part := ""
var _page_id := ""
var _need_margin: float
var allow_link := true
var _read_only := false
var _show_badges := false
var otto_still := false
var _branch := 0
var _row := 0
var _tab_rows := {}
var _locations := {}
var _trail: Array[Vector2i] = []
var _badge := 0
var _option := -1
var _pending := ""
var _pulse: Tween
var _world: Tween
var _pending_tune := 0
var _pending_fame := 0


func _ready() -> void:
    hide()
    for prompt in $Desk/Keys.get_children():
        prompt.activated.connect(_command)
    $Desk/Switch.pressed.connect(_switch)
    $Desk/Close.pressed.connect(_close)
    $EntryGuard.timeout.connect(_arm_purchase)
    get_window().focus_exited.connect(_cancel_slide)


func _mount(scene: PackedScene) -> Control:
    var sheet: Control = scene.instantiate()
    sheet.hide()
    $Desk.add_child(sheet)
    $Desk.move_child(sheet, $Desk/Rivet0.get_index())
    $Print.register_sheet(sheet)
    return sheet


func _bind_investment() -> void:
    _invest_page = _mount(invest_scene)
    _tabs = $Desk/Invest/Branches.get_children()
    _layouts = $Desk/Invest/Layouts.get_children()
    _rows = $Desk/Invest/List.get_children()
    _choice = $Desk/Invest/Choice
    _need_margin = _choice.get_node("Need").offset_left
    _handle = $Desk/Invest/Choice/Restore/Handle
    _buy_key = $Desk/Invest/Choice/Restore/Guide/Caps/First
    _graphics = $Desk/Invest/Choice/Graphics
    _faces = $Desk/Invest/Choice/Faces
    _photo = $Desk/Invest/Choice/Scene.material
    $Motion.bind_blueprint(_invest_page)
    for prompt in $Desk/Invest/Keys.get_children():
        prompt.activated.connect(_command)
    for i in _tabs.size():
        _tabs[i].pressed.connect(_pick_branch.bind(i))
    for i in _rows.size():
        _rows[i].pressed.connect(_pick_row.bind(i))
    $Desk/Invest/Choice/Restore.pressed.connect(_buy)
    $Desk/Invest/Choice/Need/Follow.pressed.connect(_follow_requirement)
    if _prepare_view.is_valid():
        _prepare_view.call()
        _prepare_view = Callable()


func _bind_badges() -> void:
    _badge_album = _mount(badges_scene)
    _medals = $Desk/Badges/List.get_children()
    _reward = $Desk/Badges/Reward
    _options = [$Desk/Badges/Options/Skip, $Desk/Badges/Options/Dusk, $Desk/Badges/Options/Pixel]
    _slider = $Desk/Badges/Options/Size
    $Motion.bind_album(_badge_album)
    for i in _medals.size():
        _medals[i].pressed.connect(_pick_badge.bind(i))
    for i in _options.size():
        _options[i].pressed.connect(_change.bind(i))
    _slider.drag_started.connect(_start_slide)
    _slider.value_changed.connect(_preview_slide)
    _slider.drag_ended.connect(_end_slide)
    _slider.gui_input.connect(Pointer.guard_slider.bind(_slider, _cancel_slide))


func frame_field(background: Texture2D, shade: Color, sun: Color, flags: Dictionary, petals: bool) -> void:
    if not _invest_page:
        # The player can change districts while only the album exists.
        _prepare_view = frame_field.bind(background, shade, sun, flags, petals)
        return
    _graphics.backdrop = background
    _graphics.shade = shade
    _graphics.sun = sun
    _faces.meetings = flags
    _choice.get_node("Film").meetings = flags
    _graphics.petals = petals


func open(state: RefCounted, recommended: String = "", badges: bool = false, registry = null) -> void:
    _state = state
    _registry = registry
    allow_link = true
    _linked_part = ""
    if _registry and not badges:
        var target: Resource = _registry.requested()
        if target:
            _linked_part = _registry.unmet(target)
    _read_only = badges
    _show_badges = badges
    _pending = ""
    _recommended = recommended
    _option = -1
    _titles.clear()
    _groups.clear()
    _locations.clear()
    _tab_rows.clear()
    _trail.clear()
    _branch = 0
    _row = 0
    if not badges and not _invest_page:
        _bind_investment()
    for tab in _tabs:
        var entries := []
        var tuning := tab.name == &"OC"
        tab.visible = not tuning or (state.tuning_open() and not state.tuning.is_empty())
        for entry in (state.tuning if tuning else state.upgrades):
            if entry.id.begins_with(str(tab.name) + "_"):
                if entry.id == recommended and tab.visible:
                    _branch = tab.get_index()
                    _row = entries.size()
                _titles[entry.id] = entry.title
                _locations[entry.id] = Vector2i(tab.get_index(), entries.size())
                entries.append(entry)
        _groups.append(entries)
    for i in state.badges.size():
        if state.badges[i].id == recommended:
            _badge = i
    _arm_purchase()
    _reset_effects()
    show()
    refresh()
    $Motion.present(_show_badges, true)


# E로 연 작업대에서 같은 연타가 첫 부품까지 사지 않도록 한다.
func guard_entry() -> void:
    $EntryGuard.start()
    _buy_key.modulate.a = 0.45


func _arm_purchase() -> void:
    $EntryGuard.stop()
    if _buy_key:
        _buy_key.modulate.a = 1.0


func _close() -> void:
    if visible:
        if not _show_badges and not _trail.is_empty():
            _jump_to(_trail.pop_back())
            return
        preview.emit("")
        _arm_purchase()
        _reset_effects()
        hide()
        closed.emit()


func _switch() -> void:
    if _read_only:
        _close()
        return
    _reset_effects()
    _show_badges = not _show_badges
    if _show_badges:
        preview.emit("")
    _option = -1
    sound.emit(&"select")
    refresh()
    $Motion.present(_show_badges, false)


func _reset_effects() -> void:
    _cancel_slide()
    $Motion.reset()
    if not _invest_page:
        return
    _graphics.stop()
    _faces.compare(false,_state)
    _choice.get_node("Film").hide()
    _choice.get_node("Film").set_process(false)
    _reset_pulse()
    _reset_world()


## 종이 아래 투명한 단추에 확인 입력이 넘어가 다음 부품을 사지 않도록 한다.
func _finish_reply() -> bool:
    if not $Banner.visible or _branch == TUNING_TAB or not _world or not _world.is_running():
        return false
    _world.custom_step(city_reveal_time + reply_time + 2.0)
    return true


func pointer(event: InputEventMouseButton) -> void:
    if visible and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _finish_reply():
        get_viewport().set_input_as_handled()
        return
    var step := Pointer.wheel(event)
    if not step or not visible:
        return
    get_viewport().set_input_as_handled()
    if _sliding: return
    if not _show_badges and Pointer.contains($Desk/Invest/Branches, event.position):
        _move(step, 0)
    elif _show_badges and Pointer.contains($Desk/Badges/Options, event.position):
        if Pointer.contains(_slider, event.position):
            _set_pixel(int(_slider.value) - step)
        else:
            # A wheel over settings moves focus and never toggles a preference.
            for i in _options.size():
                if Pointer.contains(_options[i], event.position):
                    _option = clampi((_option if _option >= 0 else i) + step, 0, _options.size() - 1)
                    _badge_page()
                    break
    elif _show_badges:
        _pick_badge(posmod(_badge + step, _medals.size()))
    else:
        _move(0, step)


func handle_key(event: InputEventKey) -> void:
    if not visible or not event.pressed or event.echo:
        return
    _command(Bindings.code(event))


func _command(key: int) -> void:
    if _sliding:
        if key == KEY_ESCAPE: _cancel_slide()
        return
    match key:
        KEY_ESCAPE:
            _close()
        KEY_B:
            _switch()
        KEY_A, KEY_LEFT:
            _move(-1, 0)
        KEY_D, KEY_RIGHT:
            _move(1, 0)
        KEY_W, KEY_UP:
            _move(0, -1)
        KEY_S, KEY_DOWN:
            _move(0, 1)
        KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_SPACE:
            if _finish_reply():
                return
            if not _show_badges:
                _buy()
            elif _option >= 0:
                _change(_option)
            else:
                _option = 0
                _badge_page()


func _move(dx: int, dy: int) -> void:
    if not _show_badges:
        if dx:
            _pick_branch(posmod(_branch + dx, _tabs.size() if _tabs[TUNING_TAB].visible else TUNING_TAB))
        else:
            _pick_row(posmod(_row + dy, _groups[_branch].size()))
    elif _option >= 0:
        if _option == 2 and dx and _available(2):
            _set_pixel(int(_slider.value) + dx)
            return
        var next := _option + (dx if dx else dy)
        if next < 0 and dy:
            _pick_badge(_medals.size() - BADGE_COLUMNS + _badge % BADGE_COLUMNS)
        elif next >= _options.size() and dy:
            _pick_badge(_badge % BADGE_COLUMNS)
        else:
            _option = posmod(next, _options.size())
            sound.emit(&"select")
            _badge_page()
    elif dx:
        _pick_badge(posmod(_badge + dx, _medals.size()))
    elif _badge + dy * BADGE_COLUMNS < 0 or _badge + dy * BADGE_COLUMNS >= _medals.size():
        _option = 0 if dy > 0 else _options.size() - 1
        sound.emit(&"select")
        _badge_page()
    else:
        _pick_badge(_badge + dy * BADGE_COLUMNS)


func _pick_branch(index: int) -> void:
    if index == _branch:
        _tabs[index].set_pressed_no_signal(true)
        return
    _tab_rows[_branch] = _row
    _branch = index
    _pick_row(_tab_rows.get(index, 0), true)


func _pick_row(index: int, branch_changed := false, following := false) -> void:
    if branch_changed or index != _row:
        if not following:
            _trail.clear()
        _arm_purchase()
    _row = index
    _reset_world()
    sound.emit(&"select")
    _reset_pulse()
    _invest()
    $Motion.point_at(_rows[index], branch_changed)


func _required_part() -> String:
    var item: Resource = _groups[_branch][_row]
    if _branch == TUNING_TAB or _state.has(item.id):
        return ""
    for id in [item.need, item.also_need]:
        if not id or _state.has(id):
            continue
        if _locations.has(id) and _tabs[_locations[id].x].visible:
            return id
    return ""


func _jump_to(target: Vector2i) -> void:
    var changed := target.x != _branch
    _tab_rows[_branch] = _row
    _branch = target.x
    _pick_row(target.y, changed, true)
    # The same button now controls a different part. Ignore the second
    # half of a double click, including after following the path back.
    guard_entry()


func _follow_requirement() -> void:
    if not visible or _show_badges or not $EntryGuard.is_stopped():
        return
    var prerequisite := _required_part()
    if prerequisite.is_empty() or _locations[prerequisite] in _trail:
        return
    _trail.push_back(Vector2i(_branch, _row))
    _jump_to(_locations[prerequisite])


func _back_button() -> void:
    var returning := not _show_badges and not _trail.is_empty()
    $Desk/Close/Guide.assign("B" if _read_only else "Esc", "뒤로" if returning else "닫기")
    $Desk/Close/Guide.point_size = 17 if returning else 20
    $Desk/Close.accessibility_name = "원래 부품으로" if returning else "닫기"


func _pick_badge(index: int) -> void:
    _badge = index
    _option = -1
    sound.emit(&"select")
    _badge_page()


func _buy() -> void:
    if _read_only or _show_badges or not _pending.is_empty():
        return
    if not $EntryGuard.is_stopped():
        $EntryGuard.start()
        return
    $Motion.finish_entry()
    var id: String = _groups[_branch][_row].id
    if not _required_part().is_empty():
        _follow_requirement()
        return
    if _branch != TUNING_TAB and _state.has(id) and _world and _world.is_running():
        return
    if _next_part:
        _linked_part = _next_part
        _jump_to(_locations[_next_part])
        return
    if _page_id:
        preview.emit("")
        _arm_purchase()
        _reset_effects()
        hide()
        request_page.emit(_page_id)
        return
    if (_branch != TUNING_TAB and _state.has(id)) or not _state.reason(id).is_empty():
        sound.emit(&"error")
        _invest()
        return
    _buy_key.press()
    _pending = id
    _pending_tune = _state.tune(id) if _branch == TUNING_TAB else 0
    _pending_fame = _state.fame
    request_buy.emit(id)


func refresh(feedback: String = "") -> void:
    if not _state:
        return
    if _show_badges and not _badge_album:
        _bind_badges()
    $Motion.configure(_state, _show_badges)
    $Print.apply(_state)
    var level: int = _state.rank()
    $Desk/Heading.text = "업적과 설정" if _show_badges else "복원 작업대"
    $Desk/Switch.visible = not _read_only
    $Desk/Switch/Guide.caption = "투자" if _show_badges else "업적"
    _back_button()
    $Desk/FootCard.visible = _show_badges
    $Desk/Keys.visible = _show_badges
    $Desk/Progress.position = Vector2(1146, 798) if _show_badges else Vector2(654, 772)
    $Desk/Progress.add_theme_color_override("font_color", VERMILION if _show_badges else GOLD)
    if _invest_page:
        _invest_page.visible = not _show_badges
    if _badge_album:
        _badge_album.visible = _show_badges
    $Desk/Version.text = "게임 " + _state.version()
    $Desk/Rank.text = "Lv. %d" % level
    $Desk/Balance.text = "우표 %d" % _state.stamps
    if level < _state.levels.size():
        var low: int = _state.levels[level - 1]
        var high: int = _state.levels[level]
        $Desk/Bar.value = 100.0 * (_state.xp - low) / maxi(high - low, 1)
        $Desk/Next.text = "다음까지 %d XP   ·   %s" % [high - _state.xp, CATALOG.level_effects[level]]
    else:
        var progress: int = (_state.xp - _state.levels[-1]) % 400
        $Desk/Bar.value = progress / 4.0
        $Desk/Next.text = "%d XP    ·    명성까지 %d XP" % [_state.xp,400-progress]
    Typeset.line($Desk/Heading)
    Typeset.line($Desk/Next)
    Typeset.line($Desk/Balance)
    if _show_badges:
        _badge_page()
    else:
        var purchased: bool = not _pending.is_empty() and _state.has(_pending)
        if _pending.begins_with("OC_"):
            purchased = _state.tune(_pending) > _pending_tune or _state.fame > _pending_fame
        if purchased:
            preview.emit("")
            _show_world(_titles[_pending], feedback)
        else:
            _invest(feedback)
    _pending = ""


func _select_tab(i: int) -> void:
    var chosen := i == _branch
    Typeset.line(_tabs[i].get_node("Branch"))
    _layouts[i].visible = chosen
    _tabs[i].set_pressed_no_signal(chosen)
    _tabs[i].get_node("Pointer").visible = chosen
    _tabs[i].get_node("Branch").add_theme_color_override("font_color", VERMILION if chosen else INK)
    _tabs[i].get_node("Count").add_theme_color_override("font_color", VERMILION if chosen else MUTED)


func _interests() -> Array[String]:
    var picks: Array[String] = []
    var families: Array[String] = []
    if is_instance_valid(observed) and observed.tool!=_recommended and _state.reason(observed.tool).is_empty():
        picks.append(observed.tool)
        families.append(observed.tool.get_slice("_",0))
    for item in _state.upgrades:
        var family: String = item.id.get_slice("_",0)
        if item.id==_recommended or family in families or not _state.reason(item.id).is_empty():continue
        picks.append(item.id)
        families.append(family)
        if picks.size()==2:break
    return picks


func _invest(feedback := "", just_bought := false) -> void:
    _back_button()
    var done := 0
    var tuning := _branch == TUNING_TAB
    var reached: bool = _state.tuning_open() and not _groups[TUNING_TAB].is_empty()
    _tabs[TUNING_TAB].visible = reached
    $Desk/Invest/TuningHint.visible = not reached
    if not reached:
        $Desk/Invest/TuningHint.text = "튜닝 개방\nLv. %d" % _state.entry("OC_AUTO").level
    $Desk/Invest/TuningTab.visible = not reached
    for i in TUNING_TAB:
        var count: int = _state.count_branch(str(_tabs[i].name))
        _select_tab(i)
        _tabs[i].get_node("Count").text = "%d / %d" % [count, _groups[i].size()]
        done += count
    var stages := 0
    var capacity := 0
    for part in _state.tuning:
        stages += _state.tune(part.id)
        capacity += _state.tune_cap(part.id)
    _select_tab(TUNING_TAB)
    _tabs[TUNING_TAB].get_node("Count").text = "%d / %d" % [stages,capacity]
    $Desk/Progress.text = "명성   %d" % _state.fame if tuning else "복원   %d / %d" % [done, _state.upgrades.size()]
    Typeset.line($Desk/Progress)
    var bonus: String
    if tuning:
        bonus = "추가 튜닝 45단계   ·   복원 33개와 별개로 성장한다."
    else:
        var code := str(_tabs[_branch].name)
        var threshold: int = _state.SYNERGY[code]
        var have: int = _state.count_branch(code)
        var progress := "적용 중" if have >= threshold else "%d / %d" % [have, threshold]
        bonus = "%s 시너지   %s     ·     %s" % [_tabs[_branch].get_node("Branch").text, progress, _state.synergy_text(code)]
    $Desk/Invest/Synergy.text = Paragraph.balance($Desk/Invest/Synergy,bonus,0,true)
    var entries := _groups[_branch]
    var picks := _interests()
    for i in _rows.size():
        var line: Button = _rows[i]
        line.visible = i < entries.size()
        if not line.visible:
            continue
        var item: Resource = entries[i]
        var has_item := _complete(item.id)
        var locked: bool = not has_item and not _state.reason(item.id).is_empty()
        line.set_pressed_no_signal(i == _row)
        var sample: TextureRect = _layouts[_branch].get_node("Part%d" % i)
        var icon: TextureRect = line.get_node("Part")
        line.position = sample.position - icon.position
        icon.texture = sample.texture
        icon.material = $Print.art_material(sample.material)
        icon.modulate = Color("b8bfd2") if locked and i != _row else Color.WHITE
        line.get_node("Socket").modulate = Color("aac7dd") if locked and i != _row else Color.WHITE
        var title: String = item.title
        if not tuning and not has_item and item.id==_recommended:
            title = "◆ " + title
        elif item.id in picks:
            title = "◇ " + title
        line.get_node("Name").text = title
        Typeset.line(line.get_node("Name"), 12, 18)
        line.get_node("Pointer").visible = i == _row
        line.get_node("Name").add_theme_color_override("font_color", GOLD if i == _row else (MINT if locked else CREAM))
        line.get_node("Done").visible = has_item
        line.get_node("PriceTag").visible = not has_item
        line.get_node("Cost").visible = not has_item
        var price_tag := "%d장" % item.cost
        if tuning:
            price_tag = "%d단" % _state.tune(item.id)
        elif _state.rank() < item.level:
            price_tag = "Lv.%d" % item.level
        elif (item.need and not _state.has(item.need)) or (item.also_need and not _state.has(item.also_need)):
            price_tag = "선행"
        elif item.id == "SYS_OWL" and not _state.can_fix_owl:
            price_tag = "결말"
        line.get_node("Cost").text = price_tag
        Typeset.line(line.get_node("Cost"), 2)
        line.get_node("Cost").add_theme_color_override("font_color", MUTED if locked else VERMILION)
    # 선행 부품을 복원하면 도면의 다음 연결선에도 잉크가 채워진다.
    for link in _layouts[_branch].get_children():
        if link is Line2D:
            var source: int = link.get_meta("source")
            var target: int = link.get_meta("destination")
            var supplied := _complete(entries[source].id)
            link.default_color = GOLD if supplied else Color("d7e6dbb0")
            link.width = 4.0 if target == _row or source == _row else 2.5
    var choice: Resource = entries[_row]
    var owned := _complete(choice.id)
    var reason: String = "" if owned else _state.reason(choice.id)
    var can_preview: bool = _state.rank() >= 3 and not owned
    var tag:="엔진 튜닝"
    if not tuning:
        var first: int=FILES.first_use(choice.id)
        tag="결말" if choice.id=="SYS_OWL" else "%d화 조사"%first if first else "기능 복원"
        if choice.id==_recommended and not owned:
            tag="◆ 이번 사건\n" + tag
        elif choice.id in picks and not otto_still:
            tag="◇ 오토의 관심\n" + tag
    _choice.get_node("Tag").text=tag
    _choice.get_node("Name").text = choice.title
    Typeset.line(_choice.get_node("Name"))
    Typeset.line(_choice.get_node("Tag"))
    var price: int = choice.cost
    var cost := "Lv. %d  /  우표 %d장" % [choice.level, price]
    if tuning:
        cost = "현재 %d단  /  우표 %d장" % [_state.tune(choice.id), price]
        if owned:
            cost = "현재 %d단  /  최고 단계" % _state.tune(choice.id)
    if can_preview and _state.stamps >= price:
        cost += "  /  잔여 %d장" % (_state.stamps - price)
    _choice.get_node("Cost").text = cost
    Typeset.line(_choice.get_node("Cost"))
    var effect: Label = _choice.get_node("Effect")
    var description: String = choice.effect
    var need := "" if choice.need.is_empty() or owned or not reason.is_empty() else "선행 복원    " + str(_titles.get(choice.need, choice.need))
    var action := "복원하기"
    if tuning:
        var stage: int = _state.tune(choice.id)
        var cap: int = _state.tune_cap(choice.id)
        need = "최고 단계 도달" if stage == cap else "다음 단계    %d / %d" % [stage + 1, cap]
        action = "명성 +1" if stage == cap else "튜닝하기"
        if choice.id == "OC_AUTO":
            var tier := mini(stage + 1, cap)
            var radius: int = CATALOG.sweep_radius[tier - 1]
            var reach := "반경 %.1fm" % (radius / CATALOG.METRE) if radius > 0 else ("현재 구역" if radius == 0 else "방문한 모든 구역")
            var yield_amount: Vector2i = _state.sweep_yield(tier)
            description = "%d단   %s   ·   %.1f초 · %dm 이동\n잔류 파편 회수   우표 +%d장   XP +%d\n%.1f초 안에 E   보상 두 배 · 연계 +%d초" % [
                    tier, reach, _state.sweep_time(tier), _state.sweep_distance() / CATALOG.METRE,
                    yield_amount.x, yield_amount.y, _state.catch_seconds(), CATALOG.chain_extension]
            if stage > 0:
                var left := ceili(_state.runs.get("sweep_cd", 0))
                var distance := ceili((_state.sweep_distance() - _state.runs.get("sweep_walk", 0)) / CATALOG.METRE)
                need = "다음 회수까지   %d초   ·   %dm   ·   이동 중 회수" % [left, maxi(distance,0)]
            else:
                need = "부엉이 자동 회수   ·   일반 균열 유지"
    var film_note: Label = _choice.get_node("FilmNote")
    film_note.visible = _branch == FILM_TAB and owned and feedback.is_empty()
    if film_note.visible:
        film_note.text = Paragraph.balance(film_note, choice.memo, 0, true)
    if _branch == FILM_TAB and not owned:
        if choice.also_need and reason.is_empty():
            need = "선행    거리의 몸짓과 탐정·부엉이 원화"
        if _state.prior_film:
            need = "원화 보존  ·  추가 기능만 복원한다."
    var prerequisite := _required_part()
    _choice.get_node("Need/Follow").visible = not prerequisite.is_empty()
    if not prerequisite.is_empty():
        var tab: Label = _tabs[_locations[prerequisite].x].get_node("Branch")
        # Keep the source for a live language switch while the desk is paused.
        need = "선행   %s  ·  %s" % [_titles[prerequisite], tab.text]
        action = "선행 부품 보기"
        if reason.begins_with("먼저 복원할 기능"):
            reason = ""
    # A promise names a new control or way of looking, never the solution.
    # Keep missing parts, prices, and unread purchase receipts ahead of it.
    _page_id = ""
    _next_part = ""
    var lead: Resource = _linked_page(choice.id) if not tuning and not prerequisite else null
    var glimpse: bool = not lead and not owned and not prerequisite and is_instance_valid(observed) and observed.tool==choice.id
    var pin: TextureRect = _choice.get_node("Lead")
    var promise: Label = _choice.get_node("Promise")
    pin.visible = lead != null or glimpse
    promise.visible = pin.visible and not feedback and not reason
    _choice.get_node("Need").offset_left = pin.offset_right + 9.0 if pin.visible else _need_margin
    if glimpse:
        pin.texture=observed.picture
        need=observed.subject
        if promise.visible:
            promise.write(observed.promise)
    elif lead:
        film_note.hide()
        var wanted: bool = _registry.requested() == lead
        pin.texture = preload("res://art/inquiry/lens.tres") if lead.id == "watch" and not _registry.exists("watch") else lead.art
        need = tr("선택한 물증" if wanted else "연결된 물증") + "   ·   " + tr(lead.title)
        if promise.visible:
            promise.write(lead.promise)
        if owned:
            var part: String = _registry.unmet(lead)
            if wanted and part and _locations.has(part):
                _next_part = part
                action = "다음 부품 보기"
            elif not part:
                _page_id = lead.id
                action = "수첩 펼치기"
    effect.text = Paragraph.balance(effect,description,0,true)
    _choice.get_node("Need").write(need)
    var status: Label = _choice.get_node("Status")
    status.text = Paragraph.balance(status, feedback if not feedback.is_empty() else reason)
    var use: Label = _choice.get_node("FieldUse")
    use.visible = tuning and choice.field_at > 0 and status.text.is_empty()
    if use.visible:
        var active: bool = _state.field_skill(choice.id)
        var detail := tr("적용 중   ·   %s") % tr(choice.field_use) if active else tr("%d단   ·   %s") % [choice.field_at,tr(choice.field_use)]
        use.text = Paragraph.balance(use,detail,0,true)
    _choice.get_node("Restore").disabled = (owned and not _next_part and not _page_id) or (prerequisite.is_empty() and not reason.is_empty())
    _handle.modulate = Color("c5ad95") if _choice.get_node("Restore").disabled else Color.WHITE
    var done_label := "최고 단계" if tuning else "복원 완료"
    var button = _choice.get_node("Restore")
    button.text = (done_label if owned else "조건 미충족") if button.disabled else ""
    button.get_node("Guide").visible = not button.disabled
    button.get_node("Guide").point_size = 23 if prerequisite or _next_part or _page_id else 26
    button.get_node("Guide").caption = action
    button.accessibility_name = button.text if button.disabled else action
    _preview(can_preview, just_bought)
    if not just_bought:
        preview.emit(choice.id if _pending.is_empty() else "")


func _linked_page(id: String) -> Resource:
    if not _registry or not allow_link:
        return null
    # The last purchased prerequisite may no longer appear in unmet().
    var wanted: Resource = _registry.requested()
    if wanted and id == _linked_part:
        return wanted
    return _registry.lead_for(id)


func _complete(id: String) -> bool:
    if id == "OC_AUTO":
        return _state.tune(id) == _state.tune_cap(id)
    return _state.has(id)



func _preview(enabled: bool, just_bought: bool) -> void:
    var animated := _branch == FILM_TAB
    var strip := _choice.get_node("Film")
    if animated:
        strip.show_pair(_row, _state)
    else:
        strip.hide()
        strip.set_process(false)
    var visual := _branch == 3
    var split := enabled and visual
    var paper: bool = visual and _state.rank() >= 3
    var portrait: bool = _faces.compare(paper and _row == 2, _state, not split)
    if paper:
        _graphics.show_change(_row+1, _state, split, just_bought and not split, portrait)
    else:
        _graphics.stop()
    _choice.get_node("Scene").texture = route_map if _branch == 2 else _graphics.backdrop
    var part: TextureRect = _rows[_row].get_node("Part")
    _choice.get_node("Portrait").texture = part.texture
    var cover: bool = animated or $Print.illustrated or paper or (_branch == 2 and _state.has("UI_MAP"))
    _choice.get_node("Scene").visible = cover and not paper
    _choice.get_node("Draft").visible = not cover
    _choice.get_node("Branch").visible = not cover
    _choice.get_node("Branch").text = "%s    %02d / %02d" % [_tabs[_branch].get_node("Branch").text, _row + 1, _groups[_branch].size()]
    Typeset.line(_choice.get_node("Branch"))
    _choice.get_node("Portrait").material = part.material
    _choice.get_node("Portrait").visible = not animated and (not visual or not cover)
    _choice.get_node("Divider").visible = split
    var current: int = _state.pixels() if visual else 1
    var target: int = CATALOG.pixels[_row + 1] if split else current
    _choice.get_node("Comparison").visible = split
    if split:
        _choice.get_node("Comparison/Existing").text = "현재 %dpx" % current
        _choice.get_node("Comparison/Next").text = "복원 %dpx" % target
    _photo.set_shader_parameter("window_size", _choice.get_node("Scene").size)
    _photo.set_shader_parameter("current", current)
    _photo.set_shader_parameter("target", target)


func _reset_pulse() -> void:
    if _pulse:
        _pulse.kill()
    _choice.scale = Vector2.ONE
    _choice.modulate = Color.WHITE


func _react(feedback: String) -> void:
    _invest(feedback, true)
    sound.emit(&"latch")
    _reset_pulse()
    _choice.pivot_offset = _choice.size * 0.5
    _pulse = create_tween().set_trans(Tween.TRANS_SINE)
    _pulse.tween_property(_choice, "scale", Vector2.ONE * 1.008, 0.12)
    _pulse.parallel().tween_property(_choice, "modulate", Color(1.22, 1.16, 1.02), 0.12)
    _pulse.tween_property(_choice, "scale", Vector2.ONE, 0.28)
    _pulse.parallel().tween_property(_choice, "modulate", Color.WHITE, 0.28)


func _reset_world(rewind := true) -> void:
    if _world:
        _world.kill()
    if rewind:
        _handle.progress = 0.0
    $Desk.modulate.a = 1.0
    $Shade.modulate.a = 1.0
    $Banner.hide()


func _write_note(id: String, title: String) -> void:
    var tuning := _branch == TUNING_TAB
    var reply: String = "" if tuning or otto_still else _state.entry(id).response
    $Banner/Postage.visible = reply.is_empty()
    $Banner/Otto.visible = not reply.is_empty()
    if tuning and _state.field_skill(id) and _pending_tune < _state.entry(id).field_at:
        $Banner/Patch.write(_state.entry(id).field_use)
        return
    $Banner/Patch.write(reply if reply else ("튜닝 완료    " if tuning else "복원 완료    ") + title)


func _show_world(title: String, feedback: String) -> void:
    # 연속 튜닝 시 새 입력을 받되 손잡이를 첫 칸으로 순간이동시키지 않는다.
    _reset_world(false)
    _write_note(_pending, title)
    # 결제는 이미 저장됐다. 손잡이가 멎은 뒤에만 현장과 인쇄 효과를 보인다.
    $Banner.modulate.a = 0.0
    _world = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    var remaining := maxf(0.06, handle_time * (1.0 - _handle.progress))
    _world.tween_property(_handle, "progress", 1.0, remaining)
    _world.tween_callback(_react.bind(feedback))
    _world.tween_interval(catch_time)
    if _pending == "SYS_OWL":
        # 태엽을 끼우면 오토를 직접 감는다. 일반 복원 배너로 먼저 깨우지 않는다.
        _trail.clear()
        _world.tween_callback(_close)
        return
    _world.tween_callback(part_seated.emit.bind(_pending))
    _world.tween_callback($Banner.show)
    _world.tween_property($Desk, "modulate:a", 0.0, 0.12)
    _world.parallel().tween_property($Shade, "modulate:a", 0.0, 0.12)
    _world.parallel().tween_property($Banner, "modulate:a", 1.0, 0.12)
    _world.tween_interval(city_reveal_time if _pending == "GFX_03" else .28 if _branch == TUNING_TAB else reply_time)
    if _pending.begins_with("GFX_"):
        _world.tween_callback(_graphics.develop)
    _world.tween_property($Desk, "modulate:a", 1.0, 0.2)
    _world.parallel().tween_property($Shade, "modulate:a", 1.0, 0.2)
    _world.parallel().tween_property(_handle, "progress", 0.0, handle_time).set_delay(0.07)
    _world.tween_interval(0.09)
    _world.tween_property($Banner, "modulate:a", 0.0, 0.18)
    _world.tween_callback($Banner.hide)
    if _pending=="GFX_01" and _recommended==_pending and _trail.is_empty() and not _state.has("MOV_BASE") and _state.reason("MOV_BASE").is_empty() and not (_registry and _registry.requested()):
        # Moving to another tab or closing the desk kills this reveal and
        # cancels the recommendation. Only a new input can buy the jump.
        _world.finished.connect(_offer_movement)


func _offer_movement() -> void:
    if not visible or _show_badges or _state.has("MOV_BASE"): return
    _recommended="MOV_BASE"
    _jump_to(_locations[_recommended])


func _badge_page() -> void:
    Typeset.line($Desk/Badges/Leaves/Title)
    Typeset.line($Desk/Badges/Leaves/RewardLine)
    var count := 0
    for i in _medals.size():
        var item: Resource = _state.badges[i]
        var done: bool = _state.has(item.id)
        var line: Button = _medals[i]
        count += int(done)
        line.set_pressed_no_signal(_option < 0 and i == _badge)
        line.get_node("Name").text = item.title
        Typeset.line(line.get_node("Name"), 2)
        var active := _option < 0 and i == _badge
        line.get_node("Number").add_theme_color_override("font_color", VERMILION if active else MUTED)
        line.get_node("Pin").visible = active
        line.get_node("Name").add_theme_color_override("font_color", VERMILION if active else INK)
        line.get_node("Seal").visible = done
        line.get_node("Icon").modulate = Color.WHITE if done else Color("aca89a")
    var selected: Resource = _state.badges[_badge]
    _reward.get_node("Imprint").visible = _state.has(selected.id) and _state.rank() >= 4
    _reward.get_node("Title").text = selected.title
    _reward.get_node("State").text = "달성" if _state.has(selected.id) else "미달성"
    _reward.get_node("Goal").text = selected.need
    for part in ["Title","State","Goal","Permanent"]:
        Typeset.line(_reward.get_node(part))
    var effect: Label = _reward.get_node("Effect")
    effect.text = Paragraph.balance(effect,selected.effect)
    _reward.get_node("Emblem").texture = _medals[_badge].get_node("Icon").texture
    _reward.get_node("Emblem").material = _medals[_badge].get_node("Icon").material
    $Motion.select_stamp(_medals[_badge] if _option < 0 else null)
    $Desk/Progress.text = "업적   %d / %d" % [count, _medals.size()]
    Typeset.line($Desk/Progress)
    var grid := _option < 0
    var choose_pixel := _option == 2 and _available(2)
    $Desk/Keys/Rows.caption = "줄 이동" if grid else "항목 이동"
    $Desk/Keys/Cols.visible = grid or choose_pixel
    $Desk/Keys/Cols.caption = "도트 조절" if choose_pixel else "업적 선택"
    $Desk/Keys/Option.caption = "설정으로 이동" if grid else ("다음 값" if choose_pixel else "값 변경")
    _settings()


func _available(index: int) -> bool:
    match index:
        0: return _state.has("ACH_TRAIN")
        1: return _state.rank() >= 12
        _: return _state.has("ACH_100")


func _settings() -> void:
    var settings: Dictionary = _state.settings
    var pixel: int = settings.get("pixel", 0)
    var values := ["건너뛰기" if settings.get("skip") else "보기",
        "노을" if settings.get("dusk") else "낮",
        "%dpx" % pixel if pixel else "자동"]
    var locks := ["승강장의 증인 달성 후", "Lv. 12부터", "완전한 해상도 달성 후"]
    for i in _options.size():
        var enabled := _available(i)
        _options[i].set_pressed_no_signal(_option == i)
        _options[i].get_node("Value").text = values[i] if enabled else locks[i]
        Typeset.line(_options[i].get_node("Name"))
        Typeset.line(_options[i].get_node("Value"))
        _options[i].get_node("Name").add_theme_color_override("font_color", VERMILION if _option == i else INK)
        _options[i].get_node("Value").add_theme_color_override("font_color", VERMILION if enabled else MUTED)
    _slider.visible = _available(2)
    _slider.set_value_no_signal(pixel)


func _change(index: int) -> void:
    _option = index
    if not _available(index):
        sound.emit(&"error")
        _badge_page()
        return
    var settings: Dictionary = _state.settings
    match index:
        0: settings.skip = not settings.get("skip", false)
        1: settings.dusk = not settings.get("dusk", false)
        2: settings.pixel = (int(settings.get("pixel", 0)) + 1) % 12
    sound.emit(&"select")
    _badge_page()
    settings_changed.emit()


func _start_slide() -> void:
    if not visible or not _show_badges or not _available(2): return
    _sliding = true
    if _option != 2:
        _option = 2
        _badge_page()


func _preview_slide(value: float) -> void:
    # Redrawing all 15 badges and saving the field on every detent stalls a drag.
    if not _sliding:
        _slider.set_value_no_signal(_state.settings.get("pixel", 0))
        return
    var label: Label = _options[2].get_node("Value")
    label.text = "%dpx" % int(value) if value else "자동"


func _end_slide(_changed: bool) -> void:
    if not _sliding: return
    _sliding = false
    _set_pixel(int(_slider.value))


func _cancel_slide() -> void:
    if not _sliding: return
    _sliding = false
    _settings()


func _notification(what: int) -> void:
    if what == NOTIFICATION_PAUSED: _cancel_slide()


func _set_pixel(value: int) -> void:
    if not visible or not _show_badges or not _available(2): return
    var pixel := clampi(value, int(_slider.min_value), int(_slider.max_value))
    var changed: bool = pixel != _state.settings.get("pixel", 0)
    _option = 2
    _state.settings.pixel = pixel
    _badge_page()
    if changed: settings_changed.emit()
