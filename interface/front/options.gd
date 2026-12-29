extends Control
signal defaults_requested
signal reset_keys_requested
signal audition

const Player := preload("res://interface/front/preferences.gd")
const Pointer := preload("res://interface/keys/pointer.gd")
const Typeset := preload("res://interface/language/typeset.gd")
const NOTES := {
    "mode":"전체 화면은 모니터 크기에 맞춰 게임의 가로세로 비율을 유지한다.",
    "size":"모니터에 들어가는 창 크기만 고를 수 있다.",
    "sync":"출력 시점을 모니터에 맞춰 화면 갈라짐을 줄인다.",
    "frame_limit":"초당 그릴 화면 수를 정한다. 낮추면 그래픽 부하를 줄일 수 있다.",
    "volume":"모든 소리의 크기를 함께 조절한다.",
    "music":"메뉴와 각 거리에서 흐르는 음악의 크기를 조절한다.",
    "effects":"발소리, 도시의 소음, 장치와 메뉴의 효과음을 조절한다.",
    "mute":"다른 창을 쓰는 동안만 게임 소리를 끈다.",
    "pace":"대사가 뜨는 속도를 정한다. 표시 중에 한 번 누르면 그 줄을 모두 보여 준다.",
    "locale":"메뉴와 대사, 단서와 퍼즐에 쓸 언어를 고른다.",
    "type_size":"대사와 질문, 우편, 수첩, 장치, 작업대, 마지막 대결, 조작 안내, 현장 알림과 설정의 글자 크기를 조절한다.",
    "motion":"카메라 이동과 필름 떨림, 메뉴와 대화창의 움직임을 줄인다. 인물 동작은 유지한다.",
    "soft_light":"햇빛과 반사광의 번짐을 낮추고 이동·복원 시 섬광을 줄인다.",
    "focus_pause":"다른 창으로 전환하면 게임을 멈춘다. 계속하기를 눌러 돌아온다.",
    "button_style":"자동은 패드 종류에 맞춰 버튼 이름을 표시한다. 표시만 바뀌며 조작은 그대로다.",
    "run_mode":"전환을 쓰면 지상에서 한 번 눌러 달리고, 두 번 눌러 대시한다. 공중 대시는 한 번이다.",
    "tutorial":"처음 배우는 조작을 현장에서 안내한다. 조작표에서 다시 연습할 수 있다."
}
@onready var groups := [$Display, $Mixer, $Play, $Bindings, $Reading]
@onready var bindings := $Bindings
var player: Node
var page := 0
var _refreshing := false
var _previewing := false
var _last_rows := {}


func _ready() -> void:
    for i in groups.size():
        $Tabs.get_child(i).pressed.connect(switch.bind(i))
        if groups[i] == bindings:
            bindings.description.connect(_describe_binding)
            bindings.reset_requested.connect(reset_keys_requested.emit)
            continue
        for row in groups[i].get_children():
            row.pressed.connect(step.bind(row,1))
            row.focus_entered.connect(_describe.bind(row))
            row.get_node("Less").pressed.connect(step.bind(row,-1))
            row.get_node("More").pressed.connect(step.bind(row,1))
            var slider: HSlider = row.get_node("Level")
            slider.value_changed.connect(_preview.bind(row))
            slider.drag_ended.connect(_release.bind(row))
            slider.gui_input.connect(Pointer.guard_slider.bind(slider, _interrupt_volume))
            for part in [row.get_node("Less"), row.get_node("More"), slider]:
                part.gui_input.connect(_point_row.bind(row))
    $Defaults.pressed.connect(defaults_requested.emit)
    for button in [$Hints/Tab, $Hints/Change]:
        Pointer.bind_action(button, _step_tab)
    for button in [$Hints/F11, $Hints/Full]:
        Pointer.bind_action(button, _toggle_window)
    Pointer.bind_action($Hints/A, _step_hint.bind(-1))
    for button in [$Hints/D, $Hints/Modify]:
        Pointer.bind_action(button, _step_hint.bind(1))


func _point_row(event: InputEvent, row: Button) -> void:
    # The two arrows and the slider receive mouse motion instead of the row.
    # Keep the keyboard target and description aligned with the hovered part.
    if event is InputEventMouseMotion and event.relative != Vector2.ZERO and not event.button_mask:
        if not row.disabled and not row.has_focus():
            row.grab_focus()


func _step_tab() -> void:
    switch(page + 1)


func _toggle_window() -> void:
    player.toggle_fullscreen()


func _step_hint(direction: int) -> void:
    # Moving to the footer can focus a tab or Defaults. Keep the target
    # consistent with the description still printed above the shortcut.
    if groups[page] == bindings:
        bindings.selected_slot().pressed.emit()
    else:
        step(_selected_row(), direction)


func cancel_capture_from_pointer(event: InputEventMouseButton) -> bool:
    if event.button_index == MOUSE_BUTTON_LEFT and (Pointer.contains($Hints/A, event.position)
            or Pointer.contains($Hints/Modify, event.position)):
        bindings.cancel()
        return true
    return bindings.cancel_from_pointer(event)


func configure(prefs: Node) -> void:
    player = prefs
    bindings.player = prefs
    player.changed.connect(refresh)
    player.window_resized.connect(_resized)
    player.keycaps_changed.connect(bindings.refresh)
    $SaveVolume.timeout.connect(player.flush)
    get_window().focus_exited.connect(_flush_volume)


func _resized() -> void:
    if $Display.is_visible_in_tree():
        refresh()


func _flush_volume() -> void:
    _previewing = false
    if $Mixer.is_visible_in_tree():
        $SaveVolume.stop()
        player.flush()


func open() -> void:
    # A fresh visit always starts with the first control in each category.
    # Keep the current row when comparing tabs within this visit.
    _last_rows.clear()
    bindings.reset_position()
    switch(0)


func switch(index: int) -> void:
    _previewing = false
    $SaveVolume.stop()
    player.flush()
    page = posmod(index, groups.size())
    for i in groups.size():
        $Tabs.get_child(i).theme_type_variation = &"Tab" if page == i else &""
        groups[i].visible = i == page
    $Sample.visible = groups[page] == $Reading
    $Hints/Modify.text = "키 변경     " if groups[page] == bindings else "조절     "
    $Hints/A.legend = "Enter" if groups[page] == bindings else "A"
    $Hints/D.visible = groups[page] != bindings
    if groups[page] == bindings:
        bindings.open()
        return
    refresh()
    var row := _selected_row()
    row.grab_focus()
    _describe(row)


func _selected_row() -> Button:
    var group: Control = groups[page]
    var row: Button = _last_rows.get(group, group.get_child(0))
    if row.disabled or not row.visible:
        return group.get_child(0)
    return row


func _describe_binding(line: String) -> void:
    # These are literal keyboard ranges and gamepad face buttons. A–Z must
    # not become D–Z when the player swaps movement keys.
    $Detail.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
    $Detail.text = tr(line, &"commands")
    Typeset.reading_block($Detail, player.values.type_size)


func _describe(row: Button) -> void:
    _last_rows[row.get_parent()] = row
    $Detail.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_INHERIT
    $Detail.text = NOTES[row.setting]
    Typeset.reading_block($Detail, player.values.type_size)


func refresh() -> void:
    if groups[page] == bindings:
        bindings.refresh()
        return
    _refreshing = true
    for row in groups[page].get_children():
        var key: String = row.setting
        var value: int = player.values[key]
        var output: Label = row.get_node("Value")
        match key:
            "mode": output.text = Player.MODES[value]
            "frame_limit": output.text = "%d FPS" % Player.FRAME_RATES[value] if value else "기본"
            "size":
                var screen: Vector2i = player.window_pixels()
                var locked: bool = player.values.mode == 2
                output.text = "화면에 맞춤" if locked else "%d × %d" % [screen.x,screen.y]
                if locked and row.has_focus():
                    $Display/mode.grab_focus()
                row.disabled = locked
                row.mouse_default_cursor_shape = Control.CURSOR_ARROW if locked else Control.CURSOR_POINTING_HAND
                row.focus_mode = Control.FOCUS_NONE if locked else Control.FOCUS_ALL
                row.get_node("Less").visible = not locked
                row.get_node("More").visible = not locked
                row.modulate.a = 0.64 if locked else 1.0
            "pace": output.text = Player.SPEEDS[value]
            "run_mode": output.text = "눌러 전환" if value else "누름 유지"
            "locale":
                output.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
                output.text = Player.LANGUAGES[value]
            "button_style": output.text = Player.Bindings.PadProfile.LABELS[value]
            "type_size":
                output.text = Player.SCALE_NAMES[value]
                $Sample/Text.add_theme_font_size_override("font_size", Player.POINTS[value])
            "volume","music","effects":
                row.get_node("Level").set_value_no_signal(value)
                row.get_node("Percent").text = "%d%%" % value
            _: output.text = "켜기" if value else "끄기"
        if key not in Player.BUS:
            Typeset.reading_line(output,player.values.type_size,2)
        Typeset.reading_line(row.get_node("Name"),player.values.type_size,2)
    Typeset.reading_block($Detail,player.values.type_size)
    _refreshing = false


func step(row: Button, direction: int) -> void:
    if row.disabled:
        return
    row.grab_focus()
    var key: String = row.setting
    var value: int = player.values[key]
    if key in Player.BUS:
        _volume(row, value + direction * 5)
        return
    var high: int = Player.LIMITS.get(key,1)
    if key == "size":
        high = player.largest_size(player.values.mode)
        var pixels: Vector2i = player.window_pixels()
        var area := pixels.x*pixels.y
        value = -1 if direction > 0 else high+1
        for i in high+1:
            var preset: Vector2i = Player.SIZES[i]
            if direction > 0 and preset.x*preset.y <= area:
                value = i
            elif direction < 0 and preset.x*preset.y >= area:
                value = i
                break
    player.change(key, posmod(value + direction, high + 1))


func _volume(row: Button, requested: int) -> void:
    var value := clampi(requested, 0, 100)
    if value == player.values[row.setting]:
        return
    # Update the mixer immediately, but write a burst of ticks once.
    player.change(row.setting, value, false)
    $SaveVolume.start()
    _sample(row)


func _sample(row: Button) -> void:
    if row.setting != "music" and $SampleInterval.is_stopped():
        $SampleInterval.start()
        audition.emit()


func scroll_volume(event: InputEventMouseButton, direction: int) -> bool:
    if not $Mixer.is_visible_in_tree() or event.button_mask & MOUSE_BUTTON_MASK_LEFT:
        return false
    for row in $Mixer.get_children():
        if row.setting in Player.BUS and Pointer.contains(row, event.position):
            step(row, -direction)
            return true
    return false


func _preview(value: float, row: Button) -> void:
    if not _refreshing:
        _previewing = true
        $SaveVolume.stop()
        row.grab_focus()
        player.change(row.setting, roundi(value), false)


func _interrupt_volume() -> void:
    if _previewing:
        _flush_volume()


func _release(changed: bool, row: Button) -> void:
    if not _previewing:
        return
    _previewing = false
    player.flush()
    if changed:
        _sample(row)


func handle(code: int, focused: Control, echo := false) -> bool:
    if code == KEY_TAB:
        switch(page + 1)
        return true
    if groups[page] == bindings:
        return bindings.handle(code)
    if code in [KEY_PAGEUP, KEY_PAGEDOWN]:
        switch(page + (-1 if code == KEY_PAGEUP else 1))
        return true
    if not focused or focused.get_parent() != groups[page]:
        return false
    if code in [KEY_HOME, KEY_END] and focused.setting in Player.BUS:
        _volume(focused, 0 if code == KEY_HOME else 100)
        return true
    if code in [KEY_A,KEY_D,KEY_LEFT,KEY_RIGHT]:
        if not echo or focused.setting in Player.BUS:
            step(focused, -1 if code in [KEY_A,KEY_LEFT] else 1)
        return true
    return false
