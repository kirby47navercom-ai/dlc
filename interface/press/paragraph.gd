extends RefCounted
## 좁은 메모와 말풍선에서 어절을 보존하고, 줄 수를 늘리지 않는 범위에서 길이를 맞춘다.
const Typeset := preload("res://interface/language/typeset.gd")
const GROUP := &"localized_paragraphs"


static func balance(label: Label, source: String, width := 0.0, fit_height := false) -> String:
    # Layout needs the final glyphs. Keep the resulting lines out of Label's
    # automatic translation pass, which would remap swapped keys a second time
    # and try to translate the previous locale's wrapped controller prompts.
    var copy := TranslationServer.translate(source)
    var current := label.get_theme_font_size("font_size")
    var point := current
    fit_height = fit_height or label.has_meta(&"reading_step")
    if fit_height:
        if not label.has_meta(&"paragraph_point_size"):
            label.set_meta(&"paragraph_point_size",current)
        point = int(label.get_meta(&"paragraph_point_size")) + Typeset.gain(label)
    var result := _layout(label, copy, width, point)
    if fit_height:
        var font := label.get_theme_font("font")
        var spacing := label.get_theme_constant("line_spacing")
        while point > 16:
            var rows := result.count("\n") + 1
            if font.get_height(point) * rows + spacing * (rows - 1) <= label.size.y:
                break
            point -= 1
            result = _layout(label, copy, width, point)
        if point != current:
            label.add_theme_font_size_override("font_size",point)
    # Store the unwrapped source on the label, never on the case model. The
    # player may change language or bindings while this page is underneath.
    if not label.is_in_group(GROUP):
        label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
        label.add_to_group(GROUP)
    label.set_meta(GROUP, [source, width, result, fit_height])
    return result


static func reflow(tree: SceneTree, affected := Callable()) -> void:
    for label: Label in tree.get_nodes_in_group(GROUP):
        var previous: Array = label.get_meta(GROUP)
        if affected.is_valid() and not affected.call(previous[0]):
            continue
        if label.text == previous[2]:
            label.text = balance(label, previous[0], previous[1], previous[3])


static func _layout(label: Label, source: String, width: float, size: int) -> String:
    var font := label.get_theme_font("font")
    var result := PackedStringArray()
    for paragraph in source.split("\n"):
        var words := paragraph.split(" ", false)
        var widths := PackedFloat32Array()
        var space := font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
        for word in words:
            widths.append(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
        var high := (width if width > 0.0 else label.size.x) - 4.0
        var low := 0.0
        var rows := _lines(words, widths, space, high)
        # Balance the lines within the original height to avoid hanging a single word.
        if rows.size() > 1:
            for i in 6:
                var middle := (low + high) * .5
                var trial := _lines(words, widths, space, middle)
                if trial.size() > rows.size():
                    low = middle
                else:
                    rows = trial
                    high = middle
        result.append_array(rows)
    return "\n".join(result)


static func _lines(words: PackedStringArray, widths: PackedFloat32Array, space: float, limit: float) -> PackedStringArray:
    var result := PackedStringArray()
    var first := 0
    var width := 0.0
    for i in words.size():
        if i > first and width + space + widths[i] > limit:
            result.append(" ".join(words.slice(first, i)))
            first = i
            width = 0.0
        width += widths[i] + (space if i > first else 0.0)
    result.append(" ".join(words.slice(first)))
    return result
