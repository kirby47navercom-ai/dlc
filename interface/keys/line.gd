extends BoxContainer
## 단서 이름과 조사 문장은 살리고, 문장 속 실제 조작 키만 그림으로 바꾼다.
## 예: "기송관 앞에서 S로 몸을 낮춘 뒤 E를 누른다."
const KEYS := r"(?<!\S)(?<!배달 )(?<!등급 )(?<!Delivery )(?<!Rank )(A\s*/\s*D|W\s*/\s*S|Tab|Space|Shift|Enter|Esc|F1[01]|F[1259]|[ADEFCBVGHLMNPQRTWXSZ])(?=$|\s|[,.!?)]|으?로|[를을])"
var _key := RegEx.create_from_string(KEYS)
var _request: Array = []
## A pointer entering from a controller must still hit the button it was aimed at.
@export var reserve_device_width := false
## On street tips, movement keycaps are instructions. In menus the same keys
## can still turn a page, choose evidence or adjust a device.
@export var field_hints := false


func _notification(what: int) -> void:
    if what == NOTIFICATION_TRANSLATION_CHANGED and not _request.is_empty():
        display.callv(_request)


func display(message: String, point: int, limit: int, ink: Font = null) -> float:
    if _request.is_empty():
        add_to_group(&"binding_lines")
    _request = [message, point, limit, ink]
    var original := message
    message = TranslationServer.translate(original, &"commands")
    var marks := _key.search_all(message)
    if message != original:
        # Keep articles and delivery grades as words rather than keycaps.
        var commands := []
        for key in _key.search_all(original):
            commands.append(key.get_string().replace(" ",""))
        for i in range(marks.size()-1,-1,-1):
            if marks[i].get_string() == "A" and "A" not in commands:
                marks.remove_at(i)
    var lead := not marks.is_empty() and marks[0].get_start() > 0
    var count := marks.size() + int(lead)
    visible = count > 0 and count <= get_child_count()
    if not visible:
        return 0.0
    for i in get_child_count():
        var part := get_child(i)
        part.visible = i < count
        if not part.visible:
            continue
        var index := i - int(lead)
        var binding := "" if index < 0 else marks[index].get_string()
        var begin := 0 if index < 0 else marks[index].get_end()
        var end := message.length() if index + 1 == marks.size() else marks[index+1].get_start()
        var words := message.substr(begin, end - begin).strip_edges()
        if not binding.is_empty() and words in [".", ","]:
            words = ""
        if vertical:
            words = words.trim_suffix("·").strip_edges()
        part.assign(binding, " ".join(words.split(" ",false)))
        if field_hints:
            var command := binding.replace(" ", "")
            part.clickable = not command.is_empty() and command not in [
                "A", "D", "A/D", "S", "W", "W/S", "Space", "Shift", "F"]
        if ink != null:
            part.get_node("Caption").add_theme_font_override("font",ink)
    var width := _fit(point,limit)
    if not vertical and width > limit:
        width = _fit(maxi(16,floori(point * limit / width) - 1),limit)
    return width


func _fit(point: int, limit: int) -> float:
    var total := 0.0
    var gap := get_theme_constant("separation")
    for part in get_children():
        if not part.visible:
            continue
        part.point_size = point
        var label: Label = part.get_node("Caption")
        var space := 0.0
        for cap in part.get_node("Caps").get_children():
            if cap.visible:
                cap.reserve_device_width = reserve_device_width or part.reserve_device_width or part.clickable
                cap.ensure_label()
                if space > 0:
                    space += part.get_node("Caps").get_theme_constant("separation")
                space += cap.custom_minimum_size.x
        if label.visible:
            if space > 0:
                space += part.get_theme_constant("separation")
            if vertical:
                label.custom_minimum_size.x = limit - space
                label.autowrap_mode = TextServer.AUTOWRAP_WORD
            space += ceilf(label.get_theme_font("font").get_string_size(
                tr(label.text), HORIZONTAL_ALIGNMENT_LEFT, -1, point).x)
        if vertical:
            total = maxf(total,space)
        else:
            total += (gap if total > 0 else 0) + space
    return total
