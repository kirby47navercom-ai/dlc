extends "res://tests/front_campaign.gd"
## Drive the actual title, restores, questions, 83 devices, twelve reloads and
## ending. Record the first appearance of each label at every input boundary.
var controls := {}
var readings := {}
var hangul := RegEx.create_from_string("[가-힣ㄱ-ㅎㅏ-ㅣ]")
var translated := false
var faults := 0


func _initialize() -> void:
    node_added.connect(_track)
    node_removed.connect(_forget)
    super._initialize()


func _track(node: Node) -> void:
    if node is Label or node is Button or node is RichTextLabel:
        controls[node] = true


func _forget(node: Node) -> void:
    controls.erase(node)


func _record() -> void:
    for control in controls:
        if not control.is_visible_in_tree() or control.text.is_empty():
            continue
        var source: String = control.text
        if not hangul.search(source):
            continue
        var signature := str(control.get_path()) + "\n" + source
        if readings.has(signature):
            continue
        readings[signature] = true
        var copy := str(control.get_parsed_text()) if control is RichTextLabel else str(control.tr(source))
        if copy.is_empty() or hangul.search(copy):
            printerr("FAIL missing English on ",control.get_path()," ", source, " => ", copy)
            faults += 1
        if control is RichTextLabel and not control.scroll_active and control.get_content_height() > control.size.y + 2:
            printerr("FAIL clipped English on ",control.get_path()," ",copy)
            faults += 1


func send_input(code: Key, pressed: bool) -> void:
    if not translated:
        menu.prefs.language.trace = true
        menu.prefs.change("locale",1)
        menu.prefs.change("type_size",2)
        translated = true
    if pressed:
        _record()
    super.send_input(code,pressed)


func districts() -> void:
    await super.districts()
    _record()
    for source in menu.prefs.language.missing:
        printerr("FAIL missing English for ",source)
        faults += 1
    check(TranslationServer.get_locale()=="en" and readings.size()>2000,"English UI through ending")
    print("English campaign · %d localized labels, %d failures" % [readings.size(),faults])
    check(faults==0,"all observed command, dialogue, puzzle and field text has an English reading")
