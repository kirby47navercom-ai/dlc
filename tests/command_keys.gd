extends "res://tests/automation.gd"
## 실제 InputEvent와 키 그림 위 마우스 클릭을 같은 경로로 검사한다.
const Cap := preload("res://interface/keys/keycap.gd")
const Preferences := preload("res://interface/front/preferences.gd")
const Bindings := preload("res://interface/keys/bindings.gd")
var drawn := 0
var journal
var help


func capture(tag: String) -> void:
    if DisplayServer.get_name() == "headless":
        return
    await RenderingServer.frame_post_draw
    var shot := root.get_texture().get_image()
    check(shot.get_size() == Vector2i(1600,900),tag + " logical resolution")
    if not evidence_dir.is_empty():
        check(shot.save_png(evidence_dir.path_join("keys_" + tag + ".png")) == OK,tag)
    drawn += 1


func click(cap: Control) -> void:
    check(cap.is_visible_in_tree(),str(cap.get_path()) + " click target")
    for down in [true,false]:
        var event := InputEventMouseButton.new()
        event.position = cap.get_global_transform_with_canvas() * (cap.size * 0.5)
        event.pressed = down
        event.button_index = MOUSE_BUTTON_LEFT
        root.push_input(event,true)
    await frames(2)


func inspect_caps(node: Node, expected: String) -> void:
    var keys := PackedStringArray()
    for cap in node.find_children("*","Control",true,false):
        if not cap is Cap or not cap.is_visible_in_tree():
            continue
        var glyph := cap.get_node("Top/Glyph") as Label
        check(not glyph.text.is_empty() and cap.keycode() != 0,cap.legend + " physical key")
        if cap.legend == "Esc":
            check(cap.keycode() == KEY_ESCAPE,"Escape alias")
        if cap.legend in ["A","D","W","S"]:
            var arrow := cap.get_node("Top/Arrow") as Control
            check(arrow.visible and is_equal_approx(arrow.rotation,Cap.ANGLES[cap.legend]),cap.legend + " direction")
        keys.append(cap.legend)
    check(" ".join(keys) == expected,"%s visible [%s] expected [%s]" % [node.name," ".join(keys),expected])


func alley_keys() -> void:
    spawn()
    await frames(20)
    await finish_lines()
    var h = game.hud
    await frames(19)
    inspect_caps(h.notice,"A D Shift Space")
    await capture("intro")
    game._censor()
    await frames(124)
    inspect_caps(h.talk,"E")
    await finish_lines()
    await frames(4)
    inspect_caps(h.notice,"A D E")
    check(h.notice.get_node("Input/First/Caps/First").material == h.graphite,"ink before paint")
    await capture("bare")
    h.hint(game.text.hints[7])
    await frames(3)
    inspect_caps(h.notice,"E A D E")
    check(h.notice.size.x < 1500 and h.notice.get_node("Input").size.x < h.notice.size.x,"hold/switch/release fits")
    await capture("hold")
    var start: Vector2 = actor.position
    for step in [[-330,"D"],[0,"E"],[330,"A"]]:
        actor.position = game.world.spots.get_node("Bench").position + Vector2(step[0],0)
        h.hint(game.growth.workbench_hint())
        inspect_caps(h.notice,step[1])
    actor.position = start
    h.hint("배달 S    ·    배달 A    ·    우표 +6     XP +35")
    inspect_caps(h.notice,"")
    check(h.notice.get_node("Line").visible,"rank and XP remain text")
    h.nearby("E   조사     F   와이어",Vector2(52,440))
    inspect_caps(h.prompt,"E F")
    check(h.prompt.position.x >= 20,"clamp left")
    h.nearby("Space   뛰어넘기",Vector2(1599,440))
    inspect_caps(h.prompt,"Space")
    check(h.prompt.get_rect().end.x <= 1580,"clamp right")
    game._set_mode(Mode.BAG)
    h.panel("단서 가방","붉은 송장",game.text.notes[2],
        "A / D   넘기기      F   의뢰장      E   송장 판독      Tab   닫기      B   업적",game.ITEMS[2])
    await frames(4)
    inspect_caps(h.card,"A D F E Tab B")
    check(not h.card.get_node("Keys").visible and h.card.get_node("Actions").size.x <= 950,"five actions fit")
    await capture("bag")
    game.queue_free()
    await frames(6)


func check_english_keys(prefs: Node, buttons: Dictionary) -> void:
    prefs.change("locale", 1)
    for key in buttons:
        var b: Button = journal.get_node(buttons[key])
        check(b.is_visible_in_tree(), "active command " + buttons[key])
        for pad in [false,true]:
            if pad:
                Bindings.using_pad = true
                prefs.keycaps_changed.emit()
            else:
                check(prefs.rebind(key,KEY_SPACE), "wide key assignment")
            await frames(5)
            var area := b.get_global_rect().grow(1.0)
            for part in ["Guide/Caps","Guide/Caption"]:
                var text := b.get_node(part) as Control
                check(area.encloses(text.get_global_rect()), "%s covers %s, pad=%s" % [buttons[key],part,pad])
            Bindings.using_pad = false
            prefs.reset_keys()
    prefs.rebind(KEY_A,KEY_SPACE)
    prefs.rebind(KEY_D,KEY_SHIFT)
    prefs.rebind(KEY_E,KEY_TAB)
    await frames(5)
    if journal._map:
        var keys: Control = journal.get_node("Route/Keys")
        var train: Control = journal.get_node("Route/Ticket/Train")
        check(not keys.get_global_rect().intersects(train.get_global_rect()), "wide direction keys clear the tram")
    else:
        check(help.get_global_rect().end.x < journal.get_node("Notes/Details").global_position.x,
                "remapped compare key clears the details button")
        var dispatch := journal.get_node("Notes/Dispatch") as Control
        var heading := dispatch.get_node("Next") as Label
        var width := heading.get_theme_font("font").get_string_size(tr(heading.text), HORIZONTAL_ALIGNMENT_LEFT,
                -1, heading.get_theme_font_size("font_size")).x
        check(width <= heading.size.x and heading.get_rect().end.y <= dispatch.get_node("Open").position.y,
                "the English case title has its own row")
    prefs.reset_keys()
    prefs.change("locale", 0)
    await frames(6)


func check_field_controls(prefs: Node) -> void:
    var details := journal.get_node("Notes/Insert/Details") as Control
    var record := preload("res://city/record.gd").new()
    journal._record = record
    journal._state = record.growth
    journal._fill_details()
    check(not details.get_node("Tools/Gate").visible and not details.get_node("Compare").visible,
            "starter controls do not promise layer switching or comparison")
    for catalog in [record.growth.upgrades,record.growth.badges]:
        for item in catalog:
            record.growth.unlock_old([item.id])
    record.zone = 5
    journal._fill_details()
    check(details.get_node("Tools/Gate").visible, "local switch in the deep district")
    record.zone = 1
    journal._fill_details()
    check(not details.get_node("Tools/Gate").visible, "local switch expires outside its district")
    record.growth.research.inherit_until(7)
    record.level = 7
    for district in [1,6]:
        record.zone = district
        journal._fill_details()
        for option in ["Tools/Gate","Action/CaseLog","Compare","Other/Observe","Other/Rematch"]:
            check(details.get_node(option).visible, "restored field action " + option)
        check(details.get_node("Other/Reports").visible == (district == 1) and
                details.get_node("Other/Relay").visible == (district == 6), "district actions")
        for locale in [0,1]:
            prefs.change("locale",locale)
            for wide in [[],[KEY_A,KEY_D,KEY_E,KEY_S,KEY_H],[KEY_M,KEY_N,KEY_C],
                    [KEY_Q,KEY_R,KEY_X,KEY_T,KEY_F],[KEY_V,KEY_B,KEY_L,KEY_G]]:
                for i in wide.size():
                    check(prefs.rebind(wide[i],[KEY_SPACE,KEY_SHIFT,KEY_TAB,KEY_F2,KEY_F9][i]),"wide field key")
                Bindings.using_pad = wide.is_empty()
                prefs.keycaps_changed.emit()
                await frames(4)
                for row in ["Move","Action","Tools","Other"]:
                    var line := details.get_node(row) as Control
                    check(line.size.x <= 840 and line.get_combined_minimum_size().x <= 840,
                            "%s fits the insert, locale=%d, bindings=%s" % [row,locale,wide])
                var desk: Control = details.get_node("Action/Desk/Caps/First")
                var before := desk.get_global_rect()
                Bindings.using_pad = not Bindings.using_pad
                prefs.keycaps_changed.emit()
                await frames(4)
                check(desk.get_global_rect().is_equal_approx(before), "movement hints cannot shift the workbench link")
                Bindings.using_pad = false
                prefs.reset_keys()
    prefs.change("locale",0)
    journal._record = city.record
    journal._state = city.state
    journal._fill_details()
    record.free()
    await frames(4)


func book_keys(prefs: Node) -> void:
    await station()
    city._field()
    journal = city.notebook
    await tap(KEY_TAB)
    help = journal.get_node("Notes/Help")
    await frames(22)
    check(not journal.has_node("Notes/Insert/Details") and not journal.has_node("Notes/Ledger"),
            "the first page skips both unopened inserts")
    inspect_caps(help,"A D")
    inspect_caps(journal.get_node("Notes/Record/Plan"),"E")
    await capture("locked")
    await tap(KEY_DOWN)
    check(journal._cursor == 0,"no locked selection")
    await tap(KEY_TAB)
    city.state.earn(600,2200)
    for item in city.state.upgrades:
        city.state.unlock_old([item.id])
    city.apply_growth()
    await frames(39)
    await tap(KEY_TAB)
    await frames(32)
    inspect_caps(help,"A D")
    await tap(KEY_LEFT)
    await frames(33)
    check(journal._at == 0,"left turns one leaf")
    inspect_caps(help,"A D W S E")
    check(help.size.x <= 725,"footer width")
    await check_english_keys(prefs,{KEY_F:"Notes/Case/Archive",KEY_B:"Notes/Record/ToBadges",
        KEY_F1:"Notes/Details",KEY_F2:"Notes/Dispatch/Open",KEY_M:"Notes/ToRoute",KEY_TAB:"Notes/Fold"})
    var down := help.get_node("Pick/Caps/Second") as Control
    await tap(KEY_DOWN)
    check(journal._cursor == 1 and down.get_node("Top").position.y > 0,"down selects the second clue and depresses the key")
    await capture("down")
    await frames(14)
    check(is_zero_approx(down.get_node("Top").position.y),"spring returned")
    await tap(KEY_UP)
    check(journal._cursor == 0,"up selects the first clue")
    await click(down)
    check(journal._cursor == 1,"mouse on down")
    await click(help.get_node("Apply/Caps/First"))
    check(journal._pair == 2,"choose by keycap")
    await tap(KEY_E)
    check(journal._pair == 3,"compare by keyboard")
    await tap(KEY_F)
    await frames(22)
    await tap(KEY_B)
    check(journal.get_node("Exhibit").visible and not city.growth.shop.visible,"letter consumes input")
    await tap(KEY_N)
    check(journal.visible and journal.get_node("Exhibit").visible and not city.growth.dossier.visible,
            "N cannot replace a letter")
    await tap(KEY_ESCAPE)
    await click(help.get_node("Page/Caps/Second"))
    await frames(32)
    check(journal._at == 1,"mouse on right")
    await tap(KEY_RIGHT)
    await frames(31)
    check(journal._at == 0,"right wraps")
    await tap(KEY_F1)
    await frames(23)
    inspect_caps(journal.get_node("Notes/Insert/Details/Move"),"A D E S Space")
    await capture("controls")
    await check_field_controls(prefs)
    await tap(KEY_ESCAPE)
    await tap(KEY_M)
    await frames(25)
    var route := journal.get_node("Route/Keys") as Control
    inspect_caps(route,"A D")
    await click(route.get_node("Caps/Second"))
    check(journal._at == 1 and journal._map,"route button advances")
    await capture("route")
    await check_english_keys(prefs,{KEY_M:"Route/Fold",KEY_TAB:"Route/ToPages",KEY_E:"Route/Depart"})
    await tap(KEY_M)
    check(city.mode == city.Mode.FIELD,"back to field")


func device_keys() -> void:
    city._ask()
    await frames(23)
    inspect_caps(city.hud.card,"A D E Esc")
    await capture("ask")
    await tap(KEY_ESCAPE)
    city._mode(city.Mode.MACHINE)
    var machine = city.machines
    machine.open_device("board")
    await frames(26)
    var row := machine.get_node("Console/Instructions") as Control
    inspect_caps(row,"A D W S E H Esc")
    var first: int = machine._places[0]
    await click(row.get_node("Adjust/Caps/Second"))
    check(first != machine._places[0],"machine keypad click")
    await capture("machine")
    await click(row.get_node("Cancel/Caps/First"))
    await frames(19)
    check(city.mode == city.Mode.FIELD,"escape key click cancels")
    city.growth.open()
    await frames(25)
    var shop = city.growth.shop
    var knobs := shop.get_node("Desk/Invest/Keys") as Control
    inspect_caps(knobs,"A D W S")
    var branch: int = shop._branch
    await click(knobs.get_node("Branch/Caps/Second"))
    check(shop._branch != branch,"workshop branch click")
    await capture("shop")
    await tap(KEY_B)
    await frames(22)
    inspect_caps(shop.get_node("Desk/Keys"),"W S A D E")
    await capture("badges")
    await tap(KEY_ESCAPE)
    await unload()


func evidence_targets(prefs: Node) -> void:
    var pages := preload("res://casework/views/Pages.tscn").instantiate()
    root.add_child(pages)
    var spread = pages.get_node("Spread")
    var line = spread.commands
    var received: Array[int] = []
    for button in line.get_children():
        button.activated.connect(func(code: int) -> void: received.append(code))
    for locale in [0, 1]:
        prefs.change("locale", locale)
        for keys in spread.Manual.keys:
            spread.commands_for(keys + "    E  검증    X  되돌리기    H  도움    Esc  뒤로")
            var targets := {}
            for pad in [true, false]:
                Bindings.using_pad = pad
                prefs.keycaps_changed.emit()
                await frames(4)
                for button in line.get_children():
                    if not button.visible:
                        continue
                    for node in ["Caps/First", "Caps/Second", "Caption"]:
                        var target: Control = button.get_node(node)
                        if not target.is_visible_in_tree():
                            continue
                        var area := target.get_global_rect()
                        check(root.get_visible_rect().encloses(area), "on screen " + keys)
                        if pad:
                            targets[target] = area
                        else:
                            check(targets.get(target) == area, "stable pointer target " + keys)
            # The English Stop label used to move past the cursor on mouse motion.
            if keys.begins_with("R "):
                var stop: Control = line.get_child(0).get_node("Caption")
                received.clear()
                await preload("res://tests/pointer_input.gd").send(self, targets[stop].get_center())
                check(received == [KEY_R], "one click at the controller-era film caption")
    pages.free()
    prefs.change("locale", 0)


func field_targets(prefs: Node) -> void:
    var hud := preload("res://interface/hud.tscn").instantiate()
    root.add_child(hud)
    var selected := []
    hud.command.connect(func(code: int): selected.append(code))
    var row: Control = hud.prompt.get_node("Input")
    for lang in 2:
        prefs.change("locale", lang, false)
        for line in ["E   조사     F   와이어", "F   와이어     E   조사", "E   검수 작업대    N   수사 수첩"]:
            hud.nearby(line, Vector2(800, 510))
            await frames(6)
            check(hud.prompt.mouse_filter == Control.MOUSE_FILTER_IGNORE, "separate actions on a shared prompt")
            for item in row.get_children():
                if not item.visible:
                    continue
                for target in ["Caption", "Caps/First"]:
                    selected.clear()
                    await click(item.get_node(target))
                    var expected := [] if item.keys == "F" else [KEY_N if item.keys == "N" else KEY_E]
                    check(selected == expected, "field command %s %s %d" % [item.keys, target, lang])
        hud.nearby("E   조사", Vector2(800, 510))
        await frames(4)
        check(hud.prompt.mouse_filter == Control.MOUSE_FILTER_STOP, "single prompt retains its full target")
        selected.clear()
        await preload("res://tests/pointer_input.gd").send(self, hud.prompt.global_position + Vector2(5, 22))
        check(selected == [KEY_E], "single action from the paper edge")
    hud.free()
    prefs.change("locale", 0, false)


func restored_shortcuts(prefs: Node) -> void:
    var review := preload("res://casework/views/Review.tscn").instantiate()
    root.add_child(review)
    var strip: Control = review.get_node("Keys")
    var files := preload("res://casework/files.tres")
    var expected := {"wing":"W F","roller":"W S Shift","reverse":"T X"}
    check(prefs.rebind(KEY_F,KEY_K), "custom lift button")
    check(prefs.rebind(KEY_T,KEY_J), "custom pixel switch and press brake")
    var old_trace: bool = prefs.language.trace
    prefs.language.trace = true
    prefs.language.missing.clear()
    for id in expected:
        strip.display(files.page(id).shortcut,21,537)
        for locale in [0,1]:
            prefs.change("locale",locale,false)
            for pad in [false,true]:
                Bindings.using_pad = pad
                prefs.keycaps_changed.emit()
                await frames(4)
                if not pad:
                    inspect_caps(strip,expected[id])
                var shown := PackedStringArray()
                for cap in strip.find_children("*","Control",true,false):
                    if cap is Cap and cap.is_visible_in_tree():
                        var code: int = cap.keycode()
                        shown.append(cap.legend)
                        var key := Bindings.pad_name(code) if pad else Bindings.keyboard_name(code)
                        check(cap.get_node("Top/Glyph").text==key, "binding on restored rule "+id)
                var ink := strip.get_combined_minimum_size().x
                check(" ".join(shown)==expected[id] and ink<=538,
                        "restored %s: %s, %.1f px" % [id," ".join(shown),ink])
        # Godot also translates individual labels as the old page is hidden.
        # A translated full sentence alone cannot cover this transition.
        prefs.change("locale",0,false)
        await frames(1)
        var captions := PackedStringArray()
        for part in strip.get_children():
            if part.visible and not part.caption.is_empty():
                captions.append(part.caption)
        prefs.change("locale",1,false)
        for caption in captions:
            check(tr(caption)!=caption,"isolated shortcut caption "+caption)
    check(prefs.language.missing.is_empty(),"missing captions "+str(prefs.language.missing.keys()))
    prefs.language.trace = old_trace
    Bindings.using_pad = false
    prefs.reset_keys()
    prefs.change("locale",0,false)
    review.free()


func play() -> void:
    file = "user://command_keys_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
    await alley_keys()
    var prefs := Preferences.new()
    prefs.storage = file + ".controls"
    prefs.use_window = false
    root.add_child(prefs)
    await book_keys(prefs)
    await restored_shortcuts(prefs)
    await device_keys()
    await evidence_targets(prefs)
    await field_targets(prefs)
    prefs.free()
    check(Slot.clear(file + ".controls",true),"isolated key settings")
    await drain_audio()
    check(Slot.clear(file,true),"isolated saves")
    print("Key illustrations: press, click, lock and restore, ",drawn," rendered frames, ",failures," failures")
    quit(int(failures > 0))
