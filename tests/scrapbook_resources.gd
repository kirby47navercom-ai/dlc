extends SceneTree
## 프로젝트와 Windows 내장 팩에서 같은 서체와 삽화를 읽는지 검사한다.


func _initialize() -> void:
    var errors := 0
    var styles := {"body": "gowundodum", "title": "gowunbatang", "memo": "nanumpenscript",
        "tag": "gaegu", "number": "jetbrainsmono"}
    for key in styles:
        var resource := load("res://interface/press/%s.tres" % key) as FontVariation
        if not resource or not resource.base_font.resource_path.ends_with("/%s.ttf" % styles[key]):
            push_error("Missing font: " + key)
            errors += 1
            continue
        var sample := "0123456789" if key == "number" else "사건수첩증기탐정"
        for letter in sample:
            if not resource.base_font.has_char(letter.unicode_at(0)):
                push_error("Missing glyph: " + key + " " + letter)
                errors += 1
        var file := "res://interface/type/%s-OFL.txt" % styles[key]
        if not FileAccess.file_exists(file) or not "OPEN FONT LICENSE" in FileAccess.get_file_as_string(file):
            push_error("Missing font notice: " + file)
            errors += 1
    for path in ["city/book/album", "city/book/marginalia", "city/machines/drafting/engine", "growth/ui/oak"]:
        var art := load("res://%s.png" % path) as Texture2D
        if not art or art.get_width() < 960:
            push_error("Missing painting: " + path)
            errors += 1
    if errors == 0:
        print("PASS 5 font families, glyphs, notices and 4 watercolors")
    quit(errors)
