extends Control
signal practice_requested
const Bindings := preload("res://interface/keys/bindings.gd")
const Pointer := preload("res://interface/keys/pointer.gd")
const Typeset := preload("res://interface/language/typeset.gd")
@export_range(1,5) var reading_step := 3
@onready var pages := [$Common, $Evidence, $Tools, $Shortcuts, $MouseGuide, $PadGuide]
@onready var practice := $Practice
@onready var _guide := [$Tabs, $Rule, $Tab, $Move, $Hint, $Start]
@onready var _hint: String = $Hint.text
var page := 0
var _read_step := -1
var _language := ""


func _ready() -> void:
    for i in pages.size():
        $Tabs.get_child(i).pressed.connect(switch.bind(i))
    for button in [$Tab,$Move]:
        Pointer.bind_action(button, _next)
    $Start.pressed.connect(practice_requested.emit)
    var prefs := get_tree().get_first_node_in_group(&"player_preferences")
    if prefs:
        prefs.keycaps_changed.connect(_show_jump)
        prefs.changed.connect(_read)
    _show_jump()
    _read()


func _read() -> void:
    var step := Typeset.step(self)
    var locale := TranslationServer.get_locale()
    if _read_step == step and _language == locale:
        return
    _read_step = step
    _language = locale
    for sheet in pages:
        for row in sheet.get_children():
            if row.has_node("Name"):
                Typeset.reading_block(row.get_node("Name"),step,reading_step)
            elif row.has_node("Example"):
                Typeset.reading_line(row.get_node("Title"),step,2)
                Typeset.reading_block(row.get_node("Example"),step,reading_step)
    Typeset.reading_line($Move,step,2)
    # The HBox measures this label from its text. Fitting against its last
    # minimum would shrink it each time the player changes language.
    var practice_label: Label = $Start/Action/Name
    practice_label.add_theme_font_size_override("font_size",Typeset.reading_point(practice_label,step,2))
    Typeset.reading_block($Hint,step,reading_step)


func _show_jump() -> void:
    # A single icon suffices until Jump and the desktop Accept key differ.
    var keys := "A" if Bindings.controller.position(KEY_SPACE)==KEY_SPACE else "A Accept"
    if $PadGuide/Control1.keys != keys:
        $PadGuide/Control1.keys = keys


func begin_practice(actor: PackedScene) -> void:
    if practice.visible:
        return
    for item in _guide:
        item.hide()
    pages[page].hide()
    practice.open(actor)


func end_practice() -> void:
    practice.close()
    for item in _guide:
        item.show()
    switch(page)
    $Start.grab_focus()


func scroll(direction: int) -> void:
    if practice.visible:
        practice.turn(direction)
    else:
        switch(page + direction)


func _next() -> void:
    switch(page + 1)


func switch(index: int) -> void:
    page = posmod(index, pages.size())
    $Hint.text = _hint
    if pages[page] == $Shortcuts:
        $Hint.text = "빠른 저장은 자동 기록과 수동 여섯 칸을 덮어쓰지 않는다."
    elif pages[page] == $MouseGuide:
        $Hint.text = "이동과 점프는 키보드나 패드로 한다.\n가까이 다가가 조사 표시를 클릭한다."
    elif pages[page] == $PadGuide:
        $Hint.text = "패드를 누르면 다른 쪽의 조작 안내도 패드 표시로 바뀐다."
    Typeset.reading_block($Hint,Typeset.step(self),reading_step)
    for i in pages.size():
        $Tabs.get_child(i).theme_type_variation = &"Tab" if i == page else &""
        pages[i].visible = i == page
    $Tabs.get_child(page).grab_focus()


func handle(code: int) -> bool:
    var focus := get_viewport().gui_get_focus_owner()
    if code in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and (not focus or is_ancestor_of(focus)):
        if focus and focus.get_parent() == $Tabs and focus.get_index() != page:
            switch(focus.get_index())
            return true
        practice_requested.emit()
        return true
    if code in [KEY_TAB, KEY_D, KEY_RIGHT, KEY_A, KEY_LEFT, KEY_PAGEUP, KEY_PAGEDOWN]:
        switch(page + (-1 if code in [KEY_A, KEY_LEFT, KEY_PAGEUP] else 1))
        return true
    return false
