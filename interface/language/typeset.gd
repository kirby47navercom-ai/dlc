extends RefCounted
const GROUP := &"localized_headings"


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
    var size := int(label.get_meta(&"authored_point_size"))
    var copy := label.tr(label.text)
    var room := label.size.x - 2.0 * inset
    if room <= 0.0:
        return
    var lines := copy.split("\n")
    for row in lines:
        size = point_size(font,row,room,size,minimum)
    if label.clip_text:
        var spacing := label.get_theme_constant("line_spacing") * (lines.size() - 1)
        while size > minimum and font.get_height(size) * lines.size() + spacing > label.size.y:
            size -= 1
    if size != current:
        label.add_theme_font_size_override("font_size",size)
