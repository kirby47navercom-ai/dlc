extends "res://tests/front_campaign.gd"
## Drive the actual title, restores, questions, 52 devices, thirteen reloads and
## ending. Record the first appearance of each label at every input boundary.
var controls := {}
var readings := {}
var impressions := {}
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


func _check_print(label: Label) -> void:
    var signature := str(label.get_path()) + "\n" + label.text + str(label.size)
    if impressions.has(signature):
        return
    impressions[signature] = true
    var copy := label.tr(label.text) if label.can_auto_translate() else label.text
    var font := label.get_theme_font("font")
    var point := label.get_theme_font_size("font_size")
    var rows := label.get_line_count()
    var height := rows * label.get_line_height() + (rows - 1) * label.get_theme_constant("line_spacing")
    var width := 0.0
    if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
        for row in copy.split("\n"):
            width = maxf(width,font.get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,point).x)
    if width > label.size.x + 1 or height > label.size.y + 1:
        printerr("FAIL print exceeds ",label.get_path()," ",label.size," ",Vector2(width,height)," ",copy)
        faults += 1


func _record() -> void:
    for control in controls:
        if not control.is_visible_in_tree() or control.text.is_empty():
            continue
        if control is Label and control.clip_text:
            _check_print(control)
        var source: String = control.text
        # Dialogue is translated before wrapping. It still needs a bounds
        # check even when the markup passed to RichTextLabel is all English.
        if not control is RichTextLabel and not hangul.search(source):
            continue
        var signature := str(control.get_path()) + "\n" + source + str(control.size)
        if readings.has(signature):
            continue
        readings[signature] = true
        var copy := source
        if control is RichTextLabel:
            copy = control.get_parsed_text()
        elif control.can_auto_translate():
            copy = control.tr(source)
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
    check(impressions.size()>100,"Fixed print areas exercised during the campaign")
    print("English campaign · %d localized labels, %d print areas, %d failures" % [readings.size(),impressions.size(),faults])
    check(faults==0,"all observed command, dialogue, puzzle and field text has an English reading")
