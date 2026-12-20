extends Control
const Pointer := preload("res://interface/keys/pointer.gd")
const FONTS := ["gowundodum", "gowunbatang", "nanumpenscript", "gaegu", "jetbrainsmono"]
var _parts := ""


func _ready() -> void:
    for i in $Sources.get_child_count():
        $Sources.get_child(i).pressed.connect(read.bind(i))
    Pointer.bind_action($Up, handle.bind(KEY_PAGEUP))
    Pointer.bind_action($Down, handle.bind(KEY_PAGEDOWN))
    Pointer.bind_action($Help, handle.bind(KEY_PAGEDOWN))
    $Version.text = "Godot Engine   " + str(Engine.get_version_info().string)


func read(index: int) -> void:
    var list := $Sources
    for i in list.get_child_count():
        list.get_child(i).theme_type_variation = &"Seal" if i == index else &""
    list.get_child(index).grab_focus()
    if index == 0:
        $Text.text = Engine.get_license_text()
    elif index <= FONTS.size():
        $Text.text = FileAccess.get_file_as_string("res://interface/type/%s-OFL.txt" % FONTS[index - 1])
    else:
        if _parts.is_empty():
            var lines := PackedStringArray()
            for item in Engine.get_copyright_info():
                lines.append(item.name)
                for part in item.parts:
                    for holder in part.copyright:
                        lines.append("Copyright " + str(holder))
                    lines.append("License  " + part.license + "\n")
            var licenses := Engine.get_license_info()
            for id in licenses:
                lines.append(str(id) + "\n" + str(licenses[id]) + "\n")
            _parts = "\n".join(lines)
        $Text.text = _parts
    $Text.get_v_scroll_bar().value = 0


func handle(code: int) -> bool:
    var scroll: VScrollBar = $Text.get_v_scroll_bar()
    match code:
        KEY_PAGEUP, KEY_LEFT, KEY_A: scroll.value -= scroll.page * 0.9
        KEY_PAGEDOWN, KEY_RIGHT, KEY_D: scroll.value += scroll.page * 0.9
        KEY_HOME: scroll.value = 0
        KEY_END: scroll.value = scroll.max_value
        _: return false
    return true
