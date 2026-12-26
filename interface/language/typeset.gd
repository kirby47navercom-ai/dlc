extends RefCounted
const GROUP := &"localized_headings"


## The inspector sets a gain per reading step on printed labels. Keep this
## independent of the last fit so switching languages or size is reversible.
static func step(node: Node) -> int:
    if not node.is_inside_tree() or Engine.is_editor_hint():
        return 0
    var prefs := node.get_tree().get_first_node_in_group(&"player_preferences")
    return prefs.values.type_size if prefs else 0


static func gain(label: Label) -> int:
    return int(label.get_meta(&"reading_step")) * step(label) if label.has_meta(&"reading_step") else 0


static func point_size(font: Font, copy: String, room: float, point: int, minimum := 15) -> int:
    if point <= minimum:
        return point
    var width := font.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x
    if width <= room or width <= 0.0:
        return point
    # Each tested size can allocate a permanent glyph atlas. Jump near the
    # answer, then measure neighbours to account for hinting and rounding.
    var fit := clampi(floori(point * room / width), minimum, point - 1)
    while fit > minimum and font.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, fit).x > room:
        fit -= 1
    while fit + 1 < point and font.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, fit + 1).x <= room:
        fit += 1
    return fit


static func reflow(tree: SceneTree, affected := Callable()) -> void:
    for label: Label in tree.get_nodes_in_group(GROUP):
        if affected.is_valid() and not affected.call(label.text):
            continue
        var settings: Array = label.get_meta(GROUP)
        line(label, settings[0], settings[1])


## For a fixed label on painted UI. Always measure the localized copy using
## the face and original maximum size set in the scene, even after a resize.
static func line(label: Label, inset := 4.0, minimum := 16) -> void:
    var font := label.get_theme_font("font")
    var current := label.get_theme_font_size("font_size")
    if not label.has_meta(&"authored_point_size"):
        label.set_meta(&"authored_point_size",current)
        label.add_to_group(GROUP)
    label.set_meta(GROUP, [inset,minimum])
    var size := int(label.get_meta(&"authored_point_size")) + int(label.get_meta(&"reading_gain",0)) + gain(label)
    var copy := label.tr(label.text) if label.can_auto_translate() else label.text
    var room := label.size.x - 2.0 * inset
    if room <= 0.0:
        return
    var lines := copy.split("\n")
    for row in lines:
        size = point_size(font,row,room,size,minimum)
    if label.clip_text or label.has_meta(&"reading_step"):
        var spacing := label.get_theme_constant("line_spacing") * (lines.size() - 1)
        while size > minimum and font.get_height(size) * lines.size() + spacing > label.size.y:
            size -= 1
    if size != current:
        label.add_theme_font_size_override("font_size",size)


## Always start with the size authored on the scene. Refitting an English
## card or changing a button must not permanently shrink its Korean copy.
static func reading_line(label: Label, step: int, gain := 3, inset := 3.0) -> void:
    label.set_meta(&"reading_gain",step*gain)
    line(label,inset)


static func reading_point(label: Control, step: int, gain: int, setting := &"font_size") -> int:
    if not label.has_meta(&"reading_base"):
        label.set_meta(&"reading_base",label.get_theme_font_size(setting))
    return int(label.get_meta(&"reading_base"))+step*gain


## Bound wrapped text by the existing sheet, after translation. Read the
## actual shaped lines so that mixed Latin and Hangul use their true height.
static func reading_block(label: Label, step: int, gain := 3) -> void:
    var point := reading_point(label,step,gain)
    var spacing := label.get_theme_constant("line_spacing")
    while true:
        if point != label.get_theme_font_size("font_size"):
            label.add_theme_font_size_override("font_size",point)
        var lines := label.get_line_count()
        var height := label.get_line_height()*lines+maxi(lines-1,0)*spacing
        if height <= label.size.y or point<=16: break
        point -= 1


static func reading_note(note: RichTextLabel, step: int, gain := 3) -> void:
    var point := reading_point(note,step,gain,&"normal_font_size")
    while true:
        if point != note.get_theme_font_size("normal_font_size"):
            note.add_theme_font_size_override("normal_font_size",point)
            note.add_theme_font_size_override("bold_font_size",point)
        if point<=16 or (note.get_content_height()<=note.size.y and note.get_content_width()<=note.size.x+1):
            break
        point -= 1
