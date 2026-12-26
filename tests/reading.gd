extends "res://tests/dialogue_inventory.gd"
## Use the real dialogue data and fonts. The timing, speaker tags, truth values
## and skip history use the source string even in the other language.
const Prefs := preload("res://interface/front/preferences.gd")
const Words := preload("res://interface/language/lexicon.gd")
var renders := 0
var tallest := 0


func _layout() -> void:
    var prefs := Prefs.new()
    var folder := "user://words_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
    if DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return
    prefs.storage = folder.path_join("settings.json")
    prefs.use_window = false
    root.add_child(prefs)
    prefs.change("motion",1,false)
    var hud = preload("res://interface/hud.tscn").instantiate()
    root.add_child(hud)
    var body: RichTextLabel = hud.get_node("Screen/Talk/Body")
    for row in records:
        var pair: PackedStringArray = Words.STORY.lines.get(row.id,PackedStringArray())
        if pair.size()!=2 or pair[0] != row.line or pair[1].is_empty():
            _error("Missing or stale translation " + row.id)
    if errors:
        hud.free()
        prefs.free()
        DirAccess.remove_absolute(folder)
        quit(1)
        return
    for language in [0,1]:
        prefs.change("locale",language,false)
        for step in Prefs.POINTS.size():
            prefs.change("type_size",step,false)
            for state in [null,preload("res://growth/state.gd").new()]:
                hud.apply_growth(state)
                for row in records:
                    if row.speaker.trim_prefix("!").get_slice("@",0) not in NAMES:
                        continue
                    hud.say(row.speaker+"|"+row.line)
                    var expected: String = Words.STORY.lines[row.id][language]
                    if body.get_parsed_text().replace("\n"," ") != expected or hud._spoken != row.line:
                        _error("Dialogue content " + row.id)
                    if body.get_theme_font_size("normal_font_size") != Prefs.POINTS[step]:
                        _error("Unexpected type size " + row.id)
                    tallest = maxi(tallest,body.get_content_height())
                    if body.get_content_height()>body.size.y or body.get_global_rect().end.y>900 \
                            or body.get_content_width()>body.size.x+2 or hud.talk.position.y < 460:
                        _error("Dialogue bounds %s, %d px, %s" % [row.id, Prefs.POINTS[step], body.get_global_rect()])
                    renders+=1
    prefs.change("locale",0,false)
    hud.free()
    prefs.free()
    DirAccess.remove_absolute(folder)
    print("Reading · %d subtitle layouts, %d px max, %d failures" % [renders,tallest,errors])
    quit(int(errors>0))
