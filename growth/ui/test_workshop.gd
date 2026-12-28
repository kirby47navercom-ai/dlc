extends SceneTree
## godot --headless --script res://growth/ui/test_workshop.gd
## 그래픽 모드에서 -- capture를 덧붙이면 user://에 화면을 남긴다. 저장 파일 접근은 없다.

var shop := preload("res://growth/ui/Workshop.tscn").instantiate()
var state := preload("res://growth/state.gd").new()
var changes := 0
var bought := 0
var closing := 0
var focus := ""
var errors := 0


func _initialize() -> void:
    _exercise.call_deferred()


func _check(ok: bool, message: String) -> void:
    if not ok:
        errors += 1
        push_error(message)


func _press(key: Key, echo := false) -> void:
    var event := InputEventKey.new()
    event.physical_keycode = key
    event.pressed = true
    event.echo = echo
    shop.handle_key(event)


func _click(path: String, fraction := 0.5) -> void:
    var target: Control = shop.get_node("Desk/" + path)
    var bounds := target.get_global_rect()
    for down in [true, false]:
        var event := InputEventMouseButton.new()
        event.position = bounds.position + bounds.size * Vector2(fraction, 0.5)
        event.pressed = down
        event.button_index = MOUSE_BUTTON_LEFT
        root.push_input(event, true)


func _check_drawing(item: Resource) -> void:
    var branch: String = item.id.get_slice("_", 0)
    var tag: Label=shop.get_node("Desk/Invest/Choice/Tag")
    var nameplate: Label=shop.get_node("Desk/Invest/Choice/Name")
    var use: int=shop.FILES.first_use(item.id)
    var marker: String="엔진 튜닝" if branch=="OC" else "결말" if item.id=="SYS_OWL" else "%d화"%use
    _check(marker in tag.text and not "선택" in tag.text,"correct first case "+item.id)
    if branch != "OC":
        _check(tag.text.begins_with("◆ 이번 사건\n"), "Featured restoration " + item.id)
    var alternatives: Array[String] = shop._interests()
    _check(alternatives.size() <= 2 and not item.id in alternatives, "Distinct suggestions " + item.id)
    for option in alternatives:
        _check(state.reason(option).is_empty(), "Otto only suggests affordable parts " + option)
    var left: float=tag.position.x+tag.size.x-tag.get_minimum_size().x
    _check(left>nameplate.position.x+nameplate.get_minimum_size().x+8,"source tag and title "+item.id)
    var sheet: Control = shop.get_node("Desk/Invest/Layouts/" + branch)
    var stations := shop.get_node("Desk/Invest/List").get_children()
    _check(sheet.visible, "Active drawing for " + branch)
    var selected := false
    for node: Button in stations:
        if not node.visible:
            continue
        var paper: Control = node.get_node("PriceTag")
        var footprint := paper.get_transform() * Rect2(Vector2.ZERO, paper.size)
        _check(Rect2(Vector2.ZERO, node.size).encloses(footprint), "Price tag outside its button " + node.name)
        for other: Button in stations:
            if other.visible and other.get_index() < node.get_index():
                _check(not node.get_rect().intersects(other.get_rect()), "Part hit areas overlap on " + branch)
        var title: Label = node.get_node("Name")
        _check(title.get_minimum_size().x <= node.size.x, "Part name clips " + title.text)
        var featured: String = item.title if branch == "OC" else "◆ " + item.title
        if title.text != featured:
            continue
        selected = true
        var part: TextureRect = node.get_node("Part")
        var original: TextureRect = sheet.get_node("Part%d" % node.get_index())
        _check(original.texture == part.texture and part.texture != null, "Part artwork " + item.id)
        _check(node.get_node("Pointer").visible, "Marked part " + item.id)
        _click("Invest/List/" + node.name)
        _check(focus == item.id, "Mouse selects " + item.id)
        var expected := []
        for prerequisite in [item.need, item.also_need]:
            if prerequisite.begins_with(branch + "_"):
                expected.append(state.entry(prerequisite).title)
        for wire in sheet.get_children():
            if wire is Line2D and wire.get_meta("destination") == node.get_index():
                var source: Button = stations[wire.get_meta("source")]
                var parent: String = source.get_node("Name").text.trim_prefix("◇ ")
                _check(parent in expected, "Unexpected wire " + item.id + " from " + parent)
                expected.erase(parent)
        _check(expected.is_empty(), "Missing connection " + item.id)
    _check(selected, "Missing part " + item.id)


func _capture(tag: String, settled := true) -> void:
    if "capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
        if settled:
            await create_timer(0.30).timeout
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        image.resize(1200, 675, Image.INTERPOLATE_LANCZOS)
        image.save_jpg("user://workshop_" + tag + ".jpg", 0.95)


func _purchase(id: String) -> void:
    _check(state.purchase(id), "Invalid purchase: " + id)
    bought += 1
    shop.refresh("복원 기록을 갱신했어요.")


func _motion_cases() -> void:
    var locked := preload("res://growth/state.gd").new()
    shop.open(locked, "", true)
    _check(shop.has_node("Desk/Badges") and not shop.has_node("Desk/Invest"), "Album skips restoration previews")
    _check(not shop.get_node("Desk/Badges/Reward/Mount").visible, "First album respects the missing frame")
    _press(KEY_ESCAPE)
    shop.open(locked)
    var board: Control = shop.get_node("Desk/Invest/Blueprint")
    var gear: Control = board.get_node("Gear")
    var pages: Control = shop.get_node("Desk/Badges/Leaves")
    var list: Control = shop.get_node("Desk/Invest/List")
    var stamp: Control = shop.get_node("Desk/Badges/List/Medal0")
    var seal: Control = stamp.get_node("Seal")
    var motion := shop.get_node("Motion")
    _check(not shop.get_node("Desk/Invest/Tape").visible, "New blueprint keeps the current print grade")
    _check(board.scale == Vector2.ONE and not motion.is_processing(), "v0.1 must stay still")
    var restored := preload("res://growth/state.gd").new()
    restored.earn(80, 580)
    shop.open(restored)
    _check(board.scale == Vector2.ONE, "Rank alone should not unfold the workshop")
    var target: Rect2 = list.get_child(0).get_global_rect()
    var medal_target := stamp.get_global_rect()
    restored.unlock_old(["UI_GUIDE", "ACH_PUSH"])
    shop.open(restored)
    _check(board.scale.x < 1 and not motion.is_processing(), "Opening with no ambient motion")
    _check(list.get_child(0).get_global_rect() == target, "Opening moved the purchase target")
    _click("Switch")
    _check(pages.position.x > 0 and stamp.get_global_rect() == medal_target, "Album targets must stay fixed")
    _check(seal.material == null, "Polish before graphics restoration")
    _click("Badges/List/Medal3")
    _check(shop.get_node("Desk/Badges/List/Medal3").button_pressed, "Immediate album click")
    restored.unlock_old(["GFX_01", "GFX_02", "GFX_03"])
    shop.open(restored)
    await create_timer(0.04).timeout
    _check(gear.rotation > 0.0 and list.get_child(0).modulate.a >= list.get_child(4).modulate.a,
            "Blueprint stagger and moving gear")
    await _capture("unfold", false)
    await create_timer(0.28).timeout
    _check(board.scale == Vector2.ONE and list.get_child(4).modulate.a == 1.0, "Blueprint settling")
    shop.open(restored, "ACH_PUSH", true)
    _check(pages.scale.x < 1 and pages.rotation < 0 and seal.material != null, "Album opening and shine")
    await create_timer(0.05).timeout
    await _capture("opening_album", false)
    _press(KEY_D)
    _check(seal.material == null, "Glint left on old stamp")
    _press(KEY_ESCAPE)
    _check(pages.scale == Vector2.ONE and pages.rotation == 0 and gear.rotation == 0.0, "Close while opening")
    for i in 6:
        shop.open(restored)
        _press(KEY_B)
        _press(KEY_B)
        _press(KEY_D)
        _press(KEY_ESCAPE)
    var buy := func(id: String):
        _check(restored.purchase(id), "Purchase while unfolding")
        shop.refresh()
    shop.request_buy.connect(buy)
    shop.open(restored, "MOV_BASE")
    shop.guard_entry()
    _click("Invest/Choice/Restore")
    _check(not restored.has("MOV_BASE"), "Opening click cannot pull the lever")
    shop._pick_row(shop._row)
    _press(KEY_B)
    _press(KEY_B)
    _press(KEY_KP_ENTER)
    _check(not restored.has("MOV_BASE"), "Reselecting the same part keeps the entry guard")
    _press(KEY_S)
    _check(shop.get_node("EntryGuard").is_stopped(), "Choosing another part releases the entry guard")
    _press(KEY_ESCAPE)
    shop.open(restored, "MOV_BASE")
    _click("Invest/Choice/Restore")
    _check(restored.has("MOV_BASE") and not shop.get_node("Banner").visible, "Lever before the reveal")
    _press(KEY_B)
    _check(not shop.get_node("Banner").visible and shop.get_node("Desk").modulate.a == 1.0, "Old patch reveal")
    _press(KEY_ESCAPE)
    shop.request_buy.disconnect(buy)
    await create_timer(0.26).timeout
    _check(not shop.visible and not motion.is_processing() and seal.material == null, "Residual animation")


func _exercise() -> void:
    root.add_child(shop)
    await _motion_cases()
    shop.request_buy.connect(_purchase)
    shop.closed.connect(func(): closing += 1)
    shop.settings_changed.connect(func(): changes += 1)
    shop.preview.connect(func(id: String): focus = id)
    _check(not shop.visible, "Opened too soon")
    var trial := preload("res://growth/state.gd").new()
    trial.earn(10, 45)
    shop.open(trial, "UI_GUIDE")
    _check(shop.get_node("Desk/Frame").material != null, "Initial monochrome print")
    _check(not shop.get_node("Desk/Postage").visible, "Hidden postage")
    _check(not shop.get_node("Desk/Rivet0").visible, "No ornaments")
    _check(shop.get_node("Desk/Frame").get_theme_stylebox("panel") is StyleBoxFlat, "Simple early cover")
    trial.purchase("GFX_01")
    shop.refresh()
    _check(shop.get_node("Desk/Frame").material == null, "Color print")
    await _capture("color")
    trial.purchase("UI_GUIDE")
    trial.purchase("ECO_STAMP")
    shop.refresh()
    _check(shop.get_node("Desk/Rivet0").visible, "Brass frame")
    _check(shop.get_node("Desk/Frame").get_theme_stylebox("panel") is StyleBoxTexture, "Restored illustrated cover")
    _check(shop.get_node("Desk/Postage").visible, "Postage illustration")
    trial.earn(0, 45)
    shop.open(trial, "MOV_BASE")
    await _capture("print")
    trial.earn(0, 135)
    shop.refresh()
    _check(shop.get_node("Desk/Invest/Choice/Scene").visible, "Illustrated workshop at level five")
    await _capture("full")
    state.earn(6, 45)
    shop.open(state, "MOV_BASE")
    _check(focus == "MOV_BASE", "Initial selection")
    await _capture("start")
    _press(KEY_D)
    _check(focus == "SYS_PRESS" and not shop.get_node("Desk/Invest/Choice/Restore").disabled, "Show prerequisite")
    _press(KEY_E)
    _check(focus == "UI_RING" and bought == 0 and state.stamps == 6, "Follow prerequisite without buying")
    _press(KEY_E)
    _check(focus == "UI_RING" and bought == 0, "Double tap cannot leave the first requirement")
    _press(KEY_ESCAPE)
    _check(shop.visible and focus == "SYS_PRESS" and bought == 0, "Back from a locked part")
    _press(KEY_LEFT)
    _press(KEY_E, true)
    _check(bought == 0, "Repeat purchase")
    _press(KEY_E)
    _check(bought == 1 and state.stamps == 3 and state.has("MOV_BASE"), "First movement")
    var handle: AtlasTexture = shop.get_node("Desk/Invest/Choice/Restore/Handle").texture
    _check(not shop.get_node("Banner").visible and focus.is_empty(), "No ink above the handle")
    await create_timer(0.12).timeout
    _check(handle.region.position != Vector2.ZERO and shop.get_node("Desk").modulate.a == 1.0, "Film moves before the paper lifts")
    await create_timer(0.33).timeout
    _check(shop.get_node("Banner").visible, "Purchase reveal")
    _check(shop.get_node("Desk").modulate.a < 0.2, "World visibility after purchase")
    await create_timer(0.6).timeout
    _check(shop.get_node("Banner/Otto").is_visible_in_tree(), "Otto's note stays on screen")
    _check(shop.get_node("Banner/Patch").text == state.entry("MOV_BASE").response, "Note for this specific part")
    _press(KEY_ENTER)
    _check(not shop.get_node("Banner").visible and bought == 1, "Dismiss without purchasing again")
    _check(handle.region.position == Vector2.ZERO, "Handle springs back")
    _check(shop.get_node("Desk").modulate.a >= 0.98, "Desk restored")
    await _capture("patched")
    _press(KEY_A)
    _check(focus == "ANI_01" and shop.get_node("Desk/Invest/Choice/Film").visible, "Film tab before tuning")
    await _capture("film_early")
    _press(KEY_D)
    _check(focus == "MOV_BASE" and not shop.get_node("Desk/Invest/Choice/Film").visible, "Wrap to controls")
    await create_timer(1.42).timeout
    _check(not shop.get_node("Banner").visible, "Banner closed")
    _press(KEY_E)
    _check(bought == 1, "Repeat a bought item")
    _press(KEY_B)
    await _capture("album_start")
    _press(KEY_E)
    _press(KEY_E)
    _check(not changes, "Locked setting")
    _press(KEY_ESCAPE)
    state.earn(980, 500)
    shop.open(state, "GFX_03")
    _check(focus == "GFX_03" and not shop.get_node("Desk/Invest/Branches/OC").visible, "Graphics view")
    await _capture("graphics")
    _click("Invest/Branches/UI")
    _click("Invest/List/Entry1")
    await _capture("tools")
    _click("Invest/Choice/Restore")
    _check(state.has("UI_LENS"), "Mouse click")
    _press(KEY_ESCAPE)
    state.earn(1000, 2000)
    state.can_fix_owl = true
    for iteration in 2:
        for item in state.upgrades:
            if state.reason(item.id).is_empty():
                shop.open(state, item.id)
                _check(focus == item.id, "Selection " + item.id)
                _check_drawing(item)
                if item.id in ["MOV_FLOW", "SYS_INTER", "ECO_CALL", "ANI_02", "ANI_04", "ANI_06"]:
                    await _capture(item.id.to_lower())
                _check(shop.get_node("Desk/Invest/Choice/Effect").get_line_count() <= 3, "Long preview " + item.id)
                _press(KEY_E)
    _check(state.count_branch("") == 32 and not state.has("SYS_OWL"), "Last repair waits for deduction")
    shop.open(state, "SYS_OWL")
    _check_drawing(state.entry("SYS_OWL"))
    _press(KEY_E)
    _check(not state.has("SYS_OWL") and "일곱 사건" in state.reason("SYS_OWL"), "No early repair with spare stamps")
    state.research.inherit_until(7)
    shop.open(state, "SYS_OWL")
    _check_drawing(state.entry("SYS_OWL"))
    _press(KEY_E)
    _check(state.count_branch("") == 33, "All 33 options")
    var film_note: Label = shop.get_node("Desk/Invest/Choice/FilmNote")
    for item in state.upgrades:
        if not item.id.begins_with("ANI_"):
            continue
        shop.open(state, item.id)
        _check(film_note.is_visible_in_tree() and film_note.get_line_count() <= 2
                and film_note.get_theme_font_size("font_size") >= 20, "Restored film note " + item.id)
    shop.refresh("업적 달성")
    _check(not film_note.visible, "Achievement takes the note area while the receipt is shown")
    shop.refresh()
    _check(film_note.visible, "Return to the restored film note")
    shop.open(state, "OC_WORLD")
    _check(not film_note.visible, "Film note stays off the tuning sheet")
    _check(focus == "OC_WORLD", "Tuning")
    shop.open(state, "OC_AUTO")
    await _capture("sweep")
    shop.open(state, "OC_WORLD")
    for i in 11:
        _press(KEY_ENTER)
    _check(state.tune("OC_WORLD") == 10 and state.fame == 1, "Tuning ceiling and fame")
    for part in state.tuning:
        shop.open(state, part.id)
        _check(focus == part.id, "Tuning selection " + part.id)
        _check_drawing(part)
        _press(KEY_E)
        _check(state.tune(part.id) > 0, "Tuning purchase " + part.id)
    for item in state.badges:
        shop.open(state, item.id, true)
        _check(shop.get_node("Desk/Badges/Reward/Title").text == item.title, "Achievement " + item.id)
        _check(shop.get_node("Desk/Badges/Reward/Effect").get_line_count() <= 3, "Long effect " + item.id)
        state.badge(item.id)
    shop.open(state, "OC_WORLD")
    await _capture("tuning")
    _click("Switch")
    for i in state.badges.size():
        var stamp: Button = shop.get_node("Desk/Badges/List/Medal%d" % i)
        var icon: TextureRect = stamp.get_node("Icon")
        var number: Label = stamp.get_node("Number")
        _check(number.text == "%02d" % (i+1) and number.get_theme_font_size("font_size") >= 18, "Stamp number %d" % i)
        for piece in ["Number", "Seal", "Pin", "Name"]:
            _check(not icon.get_rect().intersects(stamp.get_node(piece).get_rect()), "Separate %s from stamp %d" % [piece,i])
        _click("Badges/List/Medal%d" % i)
        _check(stamp.button_pressed and shop.get_node("Desk/Badges/Reward/Title").text == state.badges[i].title
                and shop.get_node("Desk/Badges/Reward/Emblem").texture == icon.texture, "Click stamp %d" % i)
    _click("Badges/List/Medal11")
    _click("Badges/Options/Skip")
    _click("Badges/Options/Dusk")
    _click("Badges/Options/Size", 0.7)
    _check(state.settings.skip and state.settings.dusk and state.settings.pixel > 0, "Options")
    _check(changes >= 3, "Settings signal")
    await _capture("settings")
    var previous: int = state.settings.pixel
    _press(KEY_LEFT)
    _check(state.settings.pixel == previous - 1, "Decrease pixel size by keyboard")
    _press(KEY_RIGHT)
    _check(state.settings.pixel == previous, "Increase pixel size by keyboard")
    _press(KEY_B)
    _check(shop.get_node("Desk/Invest").visible, "Back to investment")
    shop.open(state, "ACH_100", true)
    await _capture("badge")
    _press(KEY_UP)
    _check(shop.get_node("Desk/Badges/List/Medal6").button_pressed, "Move by five columns")
    _press(KEY_DOWN)
    _press(KEY_DOWN)
    _check(shop.get_node("Desk/Badges/Options/Skip").button_pressed, "Move to settings")
    _press(KEY_UP)
    _check(shop.get_node("Desk/Badges/List/Medal11").button_pressed, "Return from settings")
    _press(KEY_B)
    _check(not shop.visible and closing == 3, "Read-only badges")
    if not errors:
        print("PASS Workshop: motion gates, instant input, rapid switches, 33 upgrades, 15 rewards, tuning, settings")
    quit(errors)
