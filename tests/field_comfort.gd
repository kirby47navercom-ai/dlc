extends "res://tests/quick_slots.gd"
## Exercise the real title, journal, stationary street and overlays in a private profile.
var city: Node
var alley_entries := 0


func _watch_entry(node: Node) -> void:
    if node.scene_file_path == "res://scenes/main.tscn":
        alley_entries += 1


func check_closed_panels() -> void:
    check(not city.growth.panel_open() and game.save_reason().is_empty(), "fresh field can save")
    for path in ["Book", "Machines", "Growth/Workshop", "Growth/Press", "Growth/Redaction",
            "Growth/Challenges", "Growth/Dossier/Pages", "LastProof", "Survey/Pane", "Reconstruction/Tools/Drawer",
            "HUD/ClimbNote/Margin", "HUD/Screen/Card", "HUD/Screen/Ring",
            "HUD/Screen/Exhibit", "Reconstruction/Field/Still/Print", "Credits"]:
        check(not city.has_node(path), "loading the street should not construct " + path)


func current_town() -> void:
    await frames(35)
    sync_game()
    city = game.city
    actor = city.hero
    for i in 20:
        if city.mode != city.Mode.TALK:
            break
        await tap()
    await frames(24)
    check(city.mode == city.Mode.FIELD and actor.is_on_floor(), "city ready")


func play() -> void:
    if DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return
    var path := folder.path_join(Journal.LEGACY)
    put(path, '{"version":1,"stage":6,"evidence":31,"solved":7,"x":4400}')
    put(path + ".city", '{"version":1,"level":1,"zone":1,"flags":{}}')
    await boot()
    node_added.connect(_watch_entry)
    await choose("Continue")
    await current_town()
    check(alley_entries == 0 and game.book.stage == game.Stage.SOLVED and game.hero == city.hero,
            "legacy city continue restores the first record without constructing the alley")
    check(game.hud == city.hud and game.growth == city.growth, "quick and direct routes expose the active interface")
    check_closed_panels()
    check(absf(actor.position.x - city.street.get_node("Spawn").position.x) < 1, "old save still uses the street entrance")
    await field_checks()
    await resume_checks()
    check(alley_entries == 0 and city.record.journal == menu.journal and not game.is_processing_input(),
            "manual and quick loads use a single city input and save owner")
    node_added.disconnect(_watch_entry)
    await pickup_checkpoint()
    await lead_checks()
    await book_checks()
    await workshop_checks()
    await district_checks()
    await pixel_control()
    city.travel(1)
    await frames(28)
    await closed_direction_checks()
    print("Field comfort · %d checks, %d failures" % [checks, failures])
    await close_desktop()


func field_checks() -> void:
    var notice: Label = city.hud.get_node("Screen/Notice/Line")
    check(not city.state.has("ACH_TRAIN"), "hint still locked")
    for code in [KEY_H, KEY_G, KEY_V, KEY_F, KEY_T, KEY_P]:
        city.hud.dismiss_hint()
        await tap(code)
        check(city.hud.notice.visible and notice.text == "아직 사용할 수 없는 기능이다.", "locked shortcut %d without spoilers" % code)
    prefs.change("tutorial", 0)
    check(not city.hud.notice.visible, "dismiss an existing shortcut tip without another input")
    await tap(KEY_V)
    check(not city.hud.notice.visible, "disabled field assistance stays quiet")
    prefs.change("tutorial", 1)
    city.hud.hint(city.goal(), 4, true)
    await tap(KEY_V)
    check(city.hud.notice.visible and notice.text != city.goal(), "locked action temporarily replaces the goal")
    prefs.change("tutorial", 0)
    check(city.hud.notice.visible and notice.text == city.goal(), "keep the current investigation objective")
    prefs.change("tutorial", 1)
    city.hud.dismiss_hint()
    city.growth._mail = 21.0
    await tap(KEY_TAB)
    check(city.mode == city.Mode.FIELD and city.hud.notice.visible and notice.text == "배달을 마친 뒤 열 수 있다.", "delivery feedback")
    await tap(KEY_F10)
    await tap(KEY_F5)
    check(paused and menu.journal.inspect(Journal.QUICK).state.is_empty(), "pause never bypasses a delivery restriction")
    await tap(KEY_ESCAPE)
    city.growth._mail = 0.0
    city.growth.get_node("Overlay/Clock").hide()
    await frames(22)


func closed_direction_checks() -> void:
    # Modal keyboard input and a held lens pan end with the panel. Alternate
    # mouse and keyboard cancellation, then inject the next Windows repeat.
    var at: float = actor.position.x
    for panel in ["board", "report", "lens", "dialogue", "film"]:
        match panel:
            "board":
                city._mode(city.Mode.MACHINE)
                city.machines.open_device("board")
            "report": city._mode(city.Mode.REPAIR)
            "lens":
                city.state.research.negatives.choose(1, 0)
                await tap(KEY_L)
                check(city.survey.active, "opened the inspection lens")
            "dialogue": city._say(city.chapter.talk)
            "film":
                city.state.research.prove("time")
                city._replay()
                await tap(KEY_R)
                check(city.film_paused, "opened frame review")
        city.state.runs.chain_time = 3.0
        await frames(16)
        check(city.state.runs.chain_time == 3.0, "chain waits in " + panel)
        key(KEY_RIGHT, true)
        await frames(10)
        if panel == "lens":
            check(city.survey.pan.x > 25 and is_equal_approx(actor.position.x, at), "only the camera moves")
        if panel == "dialogue":
            for line in 20:
                if city.mode != city.Mode.TALK:
                    break
                await tap()
        elif panel in ["board", "lens"]:
            await Mouse.send(self, Vector2(530, 320), MOUSE_BUTTON_RIGHT)
        else:
            await tap(KEY_ESCAPE)
        var repeat := InputEventKey.new()
        repeat.physical_keycode = KEY_RIGHT
        repeat.keycode = KEY_RIGHT
        repeat.pressed = true
        repeat.echo = true
        Input.parse_input_event(repeat)
        await frames(10)
        check(city.state.runs.chain_time < 3.0, "chain resumes after " + panel)
        check(not paused and actor.can_move and not city.survey.active and city.mode == city.Mode.FIELD,
                "closed " + panel)
        check(is_equal_approx(at, actor.position.x) and not Input.is_action_pressed(&"right"),
                "held direction and repeat stay inside " + panel)
        key(KEY_RIGHT, false)
        await frames(3)
    key(KEY_RIGHT, true)
    await frames(8)
    check(actor.position.x > at + 10, "deliberate next step after closing a panel")
    key(KEY_RIGHT, false)
    await frames(10)


func resume_checks() -> void:
    var journal = menu.journal
    actor.position.x = 4650.0
    actor.facing = -1.0
    await frames(24)
    await tap(KEY_F10)
    await tap(KEY_F5)
    var saved: Dictionary = journal.inspect(Journal.QUICK).state.city
    var here := Journal.City.street_point(saved)
    check(paused and here.get("x") == 4650.0 and here.get("facing") == -1, "paused F5 keeps location and facing")
    check(not journal.current.city.has("street"), "quicksave leaves automatic file alone")
    await choose("Save")
    await tap()
    await wait_for_manual()
    check(Journal.City.street_point(journal.inspect(1).state.city) == here and not here.is_empty(), "manual slot keeps location")
    await tap(KEY_ESCAPE)
    await choose("Load")
    await tap(KEY_DOWN)
    check(menu.saves.selected == 1 and "저장한 위치" in menu.saves.get_node("Foot").text, "location advertised in the save browser")
    await tap(KEY_ESCAPE)
    await tap(KEY_ESCAPE)
    actor.position.x = 1470.0
    await frames(20)
    var prior := FileAccess.get_sha256(journal.path(Journal.AUTO))
    var earlier: Dictionary = journal.inspect(Journal.QUICK).state
    earlier.time -= 7200
    put(journal.path(Journal.QUICK), JSON.stringify(earlier))
    for attempt in 2:
        await tap(KEY_F9)
        await accept()
        await current_town()
        check(not city.hud.has_node("Screen/Talk/Readback"), "a silent reload needs no dialogue history")
        check(journal.current == earlier and journal.inspect(Journal.AUTO).state == earlier,
                "reload %d preserves the actual save time" % attempt)
        check(FileAccess.get_sha256(journal.path(Journal.AUTO) + ".bak") == prior,
                "reload %d keeps the previous autosave as a recovery point" % attempt)
    check(absf(actor.position.x - 4650.0) < 1.0 and actor.facing < 0, "quicksave restored at the same street position")
    check(Journal.City.street_point(journal.current.city) == here, "startup checkpoint keeps restored location")
    check_closed_panels()
    key(KEY_D, true)
    await frames(15)
    check(absf(actor.velocity.x) > 1.0 and city.street_position().is_empty(), "no automatic mark during movement")
    var stride: Dictionary = city.street_position(true)
    key(KEY_F5,true)
    Input.flush_buffered_events()
    key(KEY_F5,false)
    var at_press: float = actor.position.x
    check(menu._quick != null and not paused, "walking F5 returns before confirmation")
    await frames(5)
    await wait_for_quick()
    check(actor.position.x > at_press and actor.velocity.x > 0, "the held direction continues during the save")
    check(not stride.is_empty() and Journal.City.street_point(journal.inspect(Journal.QUICK).state.city) == stride,
            "a deliberate quicksave keeps a clear sidewalk while walking")
    await tap(KEY_F10)
    key(KEY_D, false)
    var stopped: Dictionary = city.street_position(true)
    await choose("Save")
    check(not stopped.is_empty() and not menu.saves.resume_at_gate, "pause preserves the last safe stride")
    await tap()
    await wait_for_manual()
    check(Journal.City.street_point(journal.inspect(2).state.city) == stopped, "manual save on a frozen stride")
    await tap(KEY_ESCAPE)
    await tap(KEY_ESCAPE)
    await tap(KEY_F9)
    key(KEY_RIGHT, true)
    await frames(4)
    check(menu.dialog.get_node("Page/Accept").has_focus(), "navigate to confirm load")
    await tap(KEY_ENTER)
    await current_town()
    var repeat := InputEventKey.new()
    repeat.physical_keycode = KEY_RIGHT
    repeat.keycode = KEY_RIGHT
    repeat.pressed = true
    repeat.echo = true
    Input.parse_input_event(repeat)
    await frames(12)
    check(absf(actor.position.x - stride.get("x", -1)) < 1 and actor.facing == 1 and is_zero_approx(actor.velocity.x),
            "a held confirm direction and its repeats cannot walk away from the restored position")
    key(KEY_RIGHT, false)
    await frames(3)
    await tap(KEY_F9)
    key(KEY_D, true)
    await frames(3)
    await tap(KEY_ESCAPE)
    await frames(12)
    check(not paused and absf(actor.position.x - stride.x) < 1, "cancelling quickload keeps menu directions out of play")
    key(KEY_D, false)
    await frames(3)
    key(KEY_D, true)
    await frames(10)
    await tap(KEY_F10)
    var paused_x: float = actor.position.x
    await tap(KEY_F10)
    await frames(12)
    check(paused_x > stride.x and actor.position.x > paused_x, "fresh walk and a pre-existing walk through pause")
    key(KEY_D, false)
    await frames(12)
    for value in [null, "old", {"x":"3","zone":1,"facing":1}, {"x":INF,"zone":1,"facing":-1},
            {"x":2240,"zone":0,"facing":1}, {"x":2240,"zone":1,"facing":0}, {"x":-10,"zone":1,"facing":-1}]:
        var partial := saved.duplicate(true)
        partial.street = value
        var decoded: Dictionary = city.record._decode(partial)
        check(not decoded.is_empty() and decoded.street.is_empty(), "discard only a malformed or foreign position")
    var misplaced := saved.duplicate(true)
    misplaced.street = {"x":90000.0, "zone":1, "facing":1.0}
    check(journal.quick_save(misplaced, true), "simulate an older, wider district")
    await tap(KEY_F9)
    await accept()
    await current_town()
    check(not journal.current.city.has("street") and absf(actor.position.x - city.street.get_node("Spawn").position.x) < 1.0,
            "outside new walls uses entrance, then heals bookmark")
    await tap(KEY_ESCAPE)
    await choose("Load")
    await tap(KEY_DOWN)
    await tap()
    await accept()
    await current_town()
    check(absf(actor.position.x - 4650.0) < 1.0 and actor.facing < 0, "separate manual slot still restores in place")
    check_closed_panels()


func pickup_checkpoint() -> void:
    var target: Node2D = city.growth.get_node("Rifts").get_child(0)
    actor.position.x = target.position.x
    await frames(16)
    var here: Dictionary = city.street_position()
    var before: int = city.state.xp
    check(not here.is_empty() and city.growth.nearest() == 0, "stopped at the station rift")
    await tap(KEY_F5)
    await tap(KEY_F9)
    await accept()
    await current_town()
    check(city.state.xp == before and city.growth.nearest() == 0, "confirming a load does not collect a rift")
    await tap(KEY_ENTER)
    var autosave: Dictionary = menu.journal.inspect(Journal.AUTO).state.city
    check(city.state.xp > before and autosave.growth.xp == city.state.xp, "rift payout persisted")
    check(Journal.City.street_point(autosave) == here, "automatic reward keeps a safe street position")
    check(menu.journal.inspect(Journal.QUICK).state.city.growth.xp == before, "reward leaves the quick slot alone")
    key(KEY_D, true)
    await frames(15)
    city.save_now()
    check(not menu.journal.inspect(Journal.AUTO).state.city.has("street"), "no moving position in automatic saves")
    key(KEY_D, false)
    await frames(18)


func lead_checks() -> void:
    city.state.unlock_old(["UI_GUIDE", "UI_MAP"])
    city.state.research.prove("watch")
    city.state.research.prove("iron")
    await tap(KEY_N)
    var notebook = city.growth.dossier
    for index in 7:
        if notebook.choice == city.state.research.TOPICS[1].find("time"):
            break
        await tap(KEY_S)
    await tap()
    await frames(18)
    check(notebook.registry.tracking == "time", "track a roof record from the case log")
    await tap(KEY_F5)
    var data: Dictionary = menu.journal.inspect(Journal.QUICK).state.city.growth.research
    check(data.get("tracking") == "time", "save the destination, never a scene pointer")
    await tap(KEY_F9)
    await accept()
    await current_town()
    var reg = city.growth.dossier.registry
    check(reg.tracking == "time" and reg.tracked_district() == 1, "reload an incomplete tracked lead")
    await tap(KEY_M)
    check(city.get_node("Book").tracked == 1, "tracked stop on map after reload")
    var volume: Node = city.get_node("Book")
    check(not volume.has_node("Notes"), "opening the map first skips the case notes")
    await tap(KEY_TAB)
    check(volume.get_node("Notes").visible and not volume.get_node("Route").visible,
            "first case notes from an open map")
    await tap(KEY_M)
    check(volume.get_node("Route").visible and volume.tracked == 1, "return to the tracked station")
    await tap(KEY_ESCAPE)
    await tap(KEY_ESCAPE)
    check(paused and reg.tracking == "time", "Escape pauses with tracking intact")
    await tap(KEY_ESCAPE)
    await tap(KEY_BACKSPACE)
    check(not paused and reg.tracking.is_empty(), "clear the lead explicitly")
    await tap(KEY_F5)
    check(not menu.journal.inspect(Journal.QUICK).state.city.growth.research.has("tracking"), "cancel persists")
    var proof := preload("res://casework/progress.gd").new()
    for invalid in [null, "obsolete", 3, "iron", ["time"]]:
        var test := data.duplicate(true)
        test.tracking = invalid
        check(proof.restore(test) and not proof.tracking, "unknown or solved tracking never discards a save")
    var remote: Resource = reg.FILES.page("cool")
    check("구리 주조소" in reg.route_tip(remote) and reg.target(remote) == null,"a lead in another district names its station")
    var line_map := {"UI_MAP": city.state.owned.get("UI_MAP", false)}
    city.state.owned["UI_MAP"] = true
    check(reg.route_tip(remote).begins_with("M "),"the restored map offers its key")
    city.state.owned.erase("UI_MAP")
    check(not "M " in reg.route_tip(remote) and "구리 주조소" in reg.route_tip(remote),"no map key before the map is restored")
    if line_map.UI_MAP:
        city.state.owned["UI_MAP"] = true
    city.state.research.tracking = "sun"
    reg.bind(city, city.state, city.zone)
    check(not reg.tracking, "later cases stay out of an earlier route")


func click_after_pad(target: Control) -> void:
    app.get_node("Gamepad")._select_pad(true)
    await frames(6)
    var point := Mouse.center(target)
    await Mouse.send(self, point)
    check(point.is_equal_approx(Mouse.center(target)), "stable click target after pad input " + str(target.get_path()))


func interrupted_click(button: BaseButton, interruption: String) -> void:
    var at := Mouse.center(button)
    var down := InputEventMouseButton.new()
    down.button_index = MOUSE_BUTTON_LEFT
    down.button_mask = MOUSE_BUTTON_MASK_LEFT
    down.pressed = true
    down.position = at
    root.push_input(down, true)
    await frames(2)
    check(button.button_pressed, "%s starts a native press" % interruption)
    var up := InputEventMouseButton.new()
    up.button_index = MOUSE_BUTTON_LEFT
    up.position = at
    match interruption:
        "outside":
            # Windows can deliver the new position only in the mouse-up.
            up.position = Vector2(8, 8)
        "pause":
            await tap(KEY_F10)
            await frames(16)
            await tap(KEY_ESCAPE)
        "wheel":
            var step := InputEventMouseButton.new()
            step.button_index = MOUSE_BUTTON_WHEEL_DOWN
            step.pressed = true
            step.position = at
            root.push_input(step, true)
        "key":
            await tap(KEY_S)
    root.push_input(up, true)
    await frames(12)


func book_checks() -> void:
    city.state.earn(600, 2600)
    city.state.unlock_old(["UI_GUIDE", "UI_MAP", "UI_BOARD"])
    city.apply_growth()
    actor.position.x = city.street.get_node("Street/East").position.x * 0.61
    actor.facing = -1
    await frames(16)
    var place: Dictionary = city.street_position()
    check(not place.is_empty(), "start reading on a clear sidewalk")
    var volume = city.notebook
    var shop = city.growth.shop
    await tap(KEY_TAB)
    await tap(KEY_LEFT)
    await frames(34)
    await tap(KEY_DOWN)
    check(volume._at == 0 and volume._cursor == 1, "non-default clue on a different page")
    await interrupted_click(volume.get_node("Notes/Case/Next"), "pause")
    check(volume._at == 0 and volume._cursor == 1, "resuming cancels the old page turn")
    await click_after_pad(volume.get_node("Notes/Help/Apply/Caps/First"))
    var selected: int = volume._pair
    check(selected == 2 and volume._cursor == 0, "choosing the second clue points to its partner")
    await tap(KEY_DOWN)
    check(volume._cursor == 1, "return cursor to selected clue")
    for command in [KEY_B, KEY_N]:
        await tap(command)
        await frames(23)
        check(not volume.visible and (shop.visible if command == KEY_B else city.growth.dossier.visible), "nested shortcut %d" % command)
        check(city.street_position() == place and city.street_position(true) == place,
                "the album or case file keeps the street beneath the book")
        await tap(KEY_ESCAPE)
        await frames(12)
        check(volume.visible and not volume._map and volume._at == 0 and volume._cursor == 1 and volume._pair == selected,
                "back returns to the same page, clue and pair")
    await Mouse.hit(volume.get_node("Notes/Record/ToBadges"))
    await frames(18)
    check(shop.visible and not volume.visible, "album link")
    await Mouse.send(self, Vector2(811,555), MOUSE_BUTTON_RIGHT)
    await frames(16)
    check(volume.visible and volume._cursor == 1, "right click back to book")
    await book_links(volume, selected)
    await tap(KEY_M)
    await frames(20)
    await tap(KEY_N)
    await tap(KEY_N)
    check(volume.visible and volume._map and volume._at == 0, "back from case log preserves the route")
    check(city.street_position() == place and not game.save_reason().is_empty(),
            "closing the game from the map can remember the street without enabling a field save")
    await tap(KEY_ESCAPE)
    for command in [KEY_B, KEY_N]:
        await tap(command)
        await frames(20)
        key(KEY_RIGHT, true)
        await frames(8)
        await tap(KEY_ESCAPE)
        await frames(14)
        check(city.mode == city.Mode.FIELD and not volume.visible, "direct shortcut always returns to field")
        check(city.street_position() == place, "holding a page direction does not move the detective on exit")
        key(KEY_RIGHT, false)
        await frames(3)
    await tap(KEY_TAB)
    await tap(KEY_F10)
    await choose("Return")
    await accept()
    await frames(24)
    await choose("Continue")
    await current_town()
    check(city.street_position() == place and not city.has_node("Book"), "leave while reading, return on foot")


func book_links(volume: Node, selected: int) -> void:
    var shop = city.growth.shop
    var diary = city.growth.dossier
    var insert := volume.get_node("Notes/Insert")
    var lead := volume.get_node("Notes/Record/Plan/First")
    var funds: int = city.state.stamps
    # The insert can be mounted before a portable bench is installed.
    await Mouse.hit(volume.get_node("Notes/Details"))
    await frames(24)
    check(insert.visible and not volume._details.get_node("Action/Desk").visible, "portable link starts locked")
    await tap(KEY_C)
    check(not shop.visible and insert.visible, "cannot use a locked shortcut")
    await tap(KEY_ESCAPE)
    city.state.unlock_old(["ECO_CALL"])
    await frames(15)
    for pair in [["B","업적"], ["N","수사 수첩"], ["C","작업대"]]:
        volume._goal(pair[0]+"   "+pair[1])
        await frames(6)
        await Mouse.hit(lead.get_node("Caption"))
        await frames(22)
        check(not volume.visible and (diary.visible if pair[0] == "N" else shop.visible),
                "the next lead opens " + pair[1])
        if shop.visible:
            check(shop._read_only == (pair[0] == "B"), "book and bench are distinct")
        await Mouse.send(self, Vector2(90, 812), MOUSE_BUTTON_RIGHT)
        await frames(16)
        check(volume.visible and volume._pair == selected and volume._cursor == 1, "reference keeps the pairing")
    volume._goal("E   조사하기")
    await frames(6)
    check(not lead.clickable, "a field instruction cannot inspect behind the book")
    volume._goal("M   노선도")
    await frames(6)
    await Mouse.hit(lead.get_node("Caps/First"))
    await frames(18)
    check(volume._map, "map from the next lead")
    await Mouse.hit(volume.get_node("Route/ToPages"))
    await frames(22)
    check(not volume._map and volume._pair == selected and volume._cursor == 1, "same stop keeps the pair")
    await Mouse.hit(volume.get_node("Notes/Details"))
    await frames(23)
    for path in ["Action/CaseLog", "Action/Desk", "Other/Badges"]:
        await Mouse.hit(volume._details.get_node(path + "/Caps/First"))
        await frames(20)
        check(not volume.visible and (diary.visible if path == "Action/CaseLog" else shop.visible), "insert " + path)
        await tap(KEY_ESCAPE)
        await frames(15)
        check(volume.visible and insert.visible and volume._pair == selected, "back to insert")
    await Mouse.hit(volume._details.get_node("Action/Map/Caption"))
    await frames(19)
    check(volume._map and not insert.visible, "map replaces insert")
    await tap(KEY_TAB)
    await frames(16)
    check(not volume._map and volume._pair == selected and city.state.stamps == funds, "no unwanted purchase or lost comparison")


func workshop_checks() -> void:
    var shop = city.growth.shop
    var place: Dictionary = city.street_position()
    city.growth.open()
    await frames(35)
    await Mouse.hit(shop._tabs[0])
    await Mouse.hit(shop._rows[1])
    await click_after_pad(shop.get_node("Desk/Invest/Keys/Option/Caps/Second"))
    check(shop._row == 2, "clicking Down after a controller cannot select Up")
    var paper_clicks := 0
    var reserve: int = city.state.stamps
    for interruption in ["outside", "wheel", "key"]:
        if interruption != "outside":
            await Mouse.hit(shop._rows[1])
        await frames(30)
        await interrupted_click(shop._choice.get_node("Restore"), interruption)
        check(shop._row == 2 and not city.state.has("MOV_DASH") and city.state.stamps == reserve,
                "a changed selection or a release outside must not buy the dash · " + interruption)
    for i in shop._tabs.size():
        if not shop._tabs[i].visible:
            continue
        await Mouse.hit(shop._tabs[i])
        for row in shop._rows:
            var tag: Control = row.get_node("PriceTag")
            if not tag.is_visible_in_tree():
                continue
            var edge := Vector2(tag.size.x - 5.0, tag.size.y * 0.5)
            await Mouse.send(self, tag.get_global_transform_with_canvas() * edge)
            check(root.gui_get_hovered_control() == row and shop._row == row.get_index(),
                    "the right edge of a price tag selects its part")
            paper_clicks += 1
        await Mouse.hit(shop._rows[1])
        await Mouse.hit(shop._tabs[i])
        check(shop._branch == i and shop._row == 1, "reselect branch %d" % i)
        await tap(KEY_RIGHT)
        await tap(KEY_LEFT)
        check(shop._branch == i and shop._row == 1, "return to branch %d" % i)
    check(paper_clicks > 0 and city.state.stamps == reserve, "price tags only select, never buy")
    await Mouse.hit(shop._tabs[0])
    await Mouse.hit(shop._rows[4])
    var stamps: int = city.state.stamps
    check(shop._required_part() == "MOV_WIRE", "first missing dependency")
    await frames(24)
    var need: Label = shop._choice.get_node("Need")
    var original := need.tr(need.text)
    await tap(KEY_F10)
    prefs.change("locale", 1, false)
    await tap(KEY_ESCAPE)
    check(need.tr(need.text).contains("Wire Hook"), "show the localized prerequisite without losing selection")
    for pair in [[KEY_A,KEY_SHIFT],[KEY_D,KEY_SPACE],[KEY_W,KEY_TAB],[KEY_S,KEY_F8]]:
        check(prefs.rebind(pair[0], pair[1]), "bind a wide key on the blueprint")
    await frames(4)
    var choose_part: Control = shop.get_node("Desk/Invest/Keys/Option")
    var tally: Control = shop.get_node("Desk/Progress")
    check(choose_part.get_global_rect().end.x + 8.0 <= tally.get_global_rect().position.x,
            "remapped English instructions leave the restored count clear")
    prefs.reset_keys()
    await tap(KEY_F10)
    prefs.change("locale", 0, false)
    await tap(KEY_ESCAPE)
    check(need.tr(need.text) == original and "와이어" in original, "restore the same Korean prerequisite")
    await Mouse.hit(shop._choice.get_node("Need/Follow"))
    await frames(23)
    check(shop._row == 3 and shop._required_part() == "MOV_DASH" and shop._trail.size() == 1, "follow the printed requirement")
    await Mouse.hit(shop._choice.get_node("Restore"))
    await tap(KEY_E)
    check(shop._row == 2 and city.state.stamps == stamps and not city.state.has("MOV_DASH"), "second jump cannot purchase")
    await frames(26)
    await tap(KEY_ENTER)
    await frames(95)
    check(city.state.has("MOV_DASH") and city.state.stamps == stamps - city.state.entry("MOV_DASH").cost, "deliberate purchase once")
    check(not place.is_empty() and Journal.City.street_point(menu.journal.inspect(Journal.AUTO).state.city) == place,
            "buying a part does not drop the position from the checkpoint")
    await tap(KEY_ESCAPE)
    check(shop._row == 3 and shop._required_part().is_empty(), "back recomputes prerequisite")
    await Mouse.hit(shop.get_node("Desk/Close"))
    check(shop._row == 4 and shop.visible and shop._trail.is_empty(), "pointer back to original item")
    await tap(KEY_ESCAPE)
    check(not shop.visible and city.mode == city.Mode.FIELD, "last back exits")


func pixel_control() -> void:
    var shop = city.growth.shop
    city.state.badge("ACH_100")
    city.state.settings.pixel = 0
    city.growth.open(true)
    await frames(34)
    var bar: HSlider = shop._slider
    var applied := []
    var note := func(): applied.append(city.state.settings.pixel)
    shop.settings_changed.connect(note)
    var center: Vector2 = Mouse.center(bar)
    var path := PackedVector2Array()
    for i in range(1,12):
        path.append(center + Vector2(bar.size.x * (i / 11.0 - 0.5), 0))
    await Mouse.drag(self, path)
    check(applied == [11] and city.state.settings.pixel == 11, "one settings update per full drag")
    await Mouse.hit(bar, MOUSE_BUTTON_WHEEL_UP)
    check(applied == [11], "wheel at maximum does not save again")
    await Mouse.hit(bar, MOUSE_BUTTON_WHEEL_DOWN)
    check(applied == [11,10] and shop._option == 2, "pixel wheel adjusts only its row")
    var medal: int = shop._badge
    await Mouse.hit(shop._options[0], MOUSE_BUTTON_WHEEL_UP)
    check(shop._option >= 0 and shop._badge == medal and applied.size() == 2, "settings wheel never changes a medal")
    var click := InputEventMouseButton.new()
    click.position = center
    click.button_index = MOUSE_BUTTON_LEFT
    click.pressed = true
    click.button_mask = MOUSE_BUTTON_MASK_LEFT
    root.push_input(click, true)
    await frames(2)
    check(shop._sliding and bar.value != 10 and city.state.settings.pixel == 10, "preview precedes save")
    await tap(KEY_ESCAPE)
    click.pressed = false
    click.button_mask = 0
    root.push_input(click, true)
    check(shop.visible and not shop._sliding and bar.value == 10 and applied.size() == 2, "escape cancels a pending drag")
    var preview := await Mouse.missed_release(self, bar)
    check(preview != 10 and bar.value == 10 and not shop._sliding and applied.size() == 2,
            "an interrupted pixel preview rolls back even after a late release")
    await Mouse.hit(bar)
    check(applied.size() == 3 and city.state.settings.pixel == int(bar.value), "the next click still commits")
    await Mouse.drag(self, [path[1], center, path[8]], true)
    check(applied.size() == 4 and bar.value > 7 and city.state.settings.pixel == int(bar.value),
            "a hover refresh does not cancel the drag and release commits the final pixel value once")
    shop.settings_changed.disconnect(note)
    var applied_pixel: int = city.state.settings.pixel
    check(menu.journal.inspect(Journal.AUTO).state.city.growth.settings.pixel == applied_pixel,
            "the latest slider setting is readable as soon as the change is committed")
    await tap(KEY_ESCAPE)
    var written: Dictionary = menu.journal.inspect(Journal.AUTO).state.city
    check(written.growth.settings.pixel == applied_pixel and Journal.City.street_point(written) == city.street_position(),
            "leaving badges preserves the setting and safe pavement position")


func check_passing_voice(visual: Node, ground: float) -> void:
    # The street is quiet here, between the two ground clues. Wait for a
    # walker to pass without ever moving the detective or freezing that walk.
    actor.position = Vector2(2800, ground)
    await frames(20)
    var camera: Camera2D = actor.get_node("Follow")
    camera.reset_smoothing()
    camera.force_update_scroll()
    var speech: CanvasLayer = visual.get_node("Voices")
    for hz: int in [30, 60, 144]:
        var dt := 1.0 / hz
        var duration := 0.0
        for tick in 60 * hz:
            visual._town(dt)
            if speech.visible:
                duration += dt
            elif duration > 0:
                break
        check(absf(duration - visual.remark_seconds) <= 2.0 * dt, "one readable line at %d fps, got %.2f s" % [hz, duration])
        for tick in 2 * hz:
            visual._town(dt)
            if speech.visible:
                break
        check(not speech.visible, "do not repeat the same line behind Nora at %d fps" % hz)


func check_menu_motion() -> void:
    var here: Vector2 = actor.position
    var talk: String = city.story.get_child(1).talk
    city._say(talk)
    for i in 16:
        if city.mode != city.Mode.TALK:
            break
        await tap(KEY_ENTER)
    check(city.mode == city.Mode.FIELD and actor.boost, "reread with dash restored")
    for skip in [KEY_SHIFT, KEY_J]:
        if skip == KEY_J:
            check(prefs.rebind(KEY_SHIFT, KEY_J), "replace the shared dash and skip key")
        city._say(talk)
        check(city.hud.imprint.may_skip(), "a finished conversation can be skipped")
        await tap(skip)
        await frames(18)
        check(city.mode == city.Mode.FIELD and actor.position.is_equal_approx(here) and actor._dash_wait <= 0.0,
                "skipping dialogue cannot also dash with %s" % OS.get_keycode_string(skip))
    prefs.reset_keys()
    city._say(talk)
    for down in [true, false]:
        var shoulder := InputEventJoypadButton.new()
        shoulder.device = 137
        shoulder.button_index = JOY_BUTTON_RIGHT_SHOULDER
        shoulder.pressed = down
        Input.parse_input_event(shoulder)
        Input.flush_buffered_events()
    await frames(4)
    check(city.mode == city.Mode.FIELD and actor.position.is_equal_approx(here) and actor._dash_wait <= 0.0,
            "a short controller skip cannot dash one physics tick later")
    city._say(talk.get_slice("\n", 0))
    city.hud.finish_line()
    key(KEY_SPACE, true)
    key(KEY_SPACE, false)
    Input.flush_buffered_events()
    await frames(3)
    check(city.mode == city.Mode.FIELD and actor.position.is_equal_approx(here) and actor.is_on_floor(),
            "a quick Space to finish dialogue cannot queue a jump")
    await tap(KEY_SPACE)
    check(not actor.is_on_floor() and actor.velocity.y < 0.0, "a fresh jump after confirming dialogue works")
    await frames(75)
    here = actor.position
    for panel in [KEY_TAB, KEY_F10]:
        await tap(panel)
        await frames(28)
        check(paused or city.mode == city.Mode.BOOK, "overlay opens before the combined press")
        key(KEY_SHIFT, true)
        key(KEY_ESCAPE, true)
        Input.flush_buffered_events()
        await frames(10)
        key(KEY_SHIFT, false)
        key(KEY_ESCAPE, false)
        await frames(12)
        check(not paused and city.mode == city.Mode.FIELD and actor.position.is_equal_approx(here) and actor._dash_wait <= 0.0,
                "closing %s while pressing Shift cannot spend a dash" % OS.get_keycode_string(panel))


func window_press(raw: Key, alt := true, echo := false) -> void:
    var event := InputEventKey.new()
    event.physical_keycode = raw
    event.keycode = raw
    event.alt_pressed = alt
    event.pressed = true
    event.echo = echo
    Input.parse_input_event(event)
    Input.flush_buffered_events()


func check_window_keys() -> void:
    for pair in [[KEY_D, KEY_TAB], [KEY_SHIFT, KEY_TAB], [KEY_SPACE, KEY_F4]]:
        var start: Vector2 = actor.position
        check(prefs.rebind(pair[0], pair[1]), "assign a key also used by the desktop")
        window_press(pair[1])
        for i in 4:
            await physics_frame
        window_press(pair[1], false, true)
        for i in 4:
            await physics_frame
        key(pair[1], false)
        await frames(3)
        check(actor.position.is_equal_approx(start) and actor._dash_wait <= 0.0 and city.mode == city.Mode.FIELD,
                "Alt shortcut and late key repeat cannot move the detective with %s" % OS.get_keycode_string(pair[0]))
        prefs.reset_keys()
    check(prefs.rebind(KEY_S, KEY_TAB), "crouch on Tab")
    await tap(KEY_SPACE)
    window_press(KEY_TAB)
    for tick in 3:
        await physics_frame
    check(not actor.traversal.plunging and actor.velocity.y < 0.0, "changing windows cannot force a dive")
    key(KEY_TAB, false)
    await frames(72)
    key(KEY_TAB, true)
    for tick in 3:
        await physics_frame
    check(actor.crouched, "a fresh Tab can still crouch")
    key(KEY_TAB, false)
    await frames(4)
    prefs.reset_keys()


func _arrival_stick(value: float) -> void:
    var tilt := InputEventJoypadMotion.new()
    tilt.device = 137
    tilt.axis = JOY_AXIS_LEFT_X
    tilt.axis_value = value
    Input.parse_input_event(tilt)
    Input.flush_buffered_events()


func check_arrival_motion() -> void:
    city.travel(4)
    key(KEY_D, true)
    Input.flush_buffered_events()
    await process_frame
    var x: float = actor.position.x
    await frames(4)
    key(KEY_D, false)
    Input.flush_buffered_events()
    check(city.zone == 4 and actor.position.x > x, "a direction held from departure works on arrival")
    await frames(20)

    var gate: Node = city.points.get_node("Lift")
    var destination: int = gate.destination
    city._ride_lift(gate)
    _arrival_stick(0.9)
    for tick in 120:
        if city.mode != city.Mode.BUSY:
            break
        await physics_frame
    x = actor.position.x
    await frames(4)
    _arrival_stick(0.0)
    check(city.zone == destination and actor.position.x > x, "a tilted stick survives boarding the lift")
    await frames(20)

    city.travel(0)
    key(KEY_D, true)
    key(KEY_D, false)
    Input.flush_buffered_events()
    await process_frame
    x = actor.position.x
    await frames(22)
    check(city.zone == 0 and is_equal_approx(actor.position.x, x), "no step after releasing before arrival")

    # Windows key repeat arrives throughout the half-second ride.
    var ring: Node2D = city.points.get_node("Hook")
    actor.position = Vector2(ring.position.x + 64.0, city.street.get_node("Street/Ground").position.y)
    await frames(8)
    key(KEY_D, true)
    await tap(KEY_F)
    check(city.mode == city.Mode.BUSY, "the wire is in use")
    for tick in 90:
        if city.mode != city.Mode.BUSY:
            break
        var repeat := InputEventKey.new()
        repeat.physical_keycode = KEY_D
        repeat.keycode = KEY_D
        repeat.pressed = true
        repeat.echo = true
        Input.parse_input_event(repeat)
        await physics_frame
    x = actor.position.x
    await frames(6)
    key(KEY_D, false)
    Input.flush_buffered_events()
    check(city.mode == city.Mode.FIELD and actor.position.x > x + 5.0, "a direction held on the wire keeps walking")
    await frames(40)

    city.lock_growth()
    city.growth.games.start_overclock(1)
    await tap(KEY_SPACE)
    var clock: Control = city.growth.games.get_node("Overclock")
    x = clock._actor.position.x
    _arrival_stick(0.9)
    await frames(12)
    _arrival_stick(0.0)
    check(clock.visible and clock._actor.position.x > x + 10.0, "a held stick walks the overclock course")
    await tap(KEY_ESCAPE)
    await frames(8)
    check(city.mode == city.Mode.FIELD, "leave the overclock course")

    await city.travel(5)
    await frames(8)
    for part in ["asked", "switch0", "switch1", "switch2", "switch3"]:
        city.record.mark("5:" + part)
    var bridges: bool = city.pixel
    city._operate("switch0")
    city._operate("switch1" if city.pixel != bridges else "switch0")
    check(city.has("won") and city.pixel == bridges, "terminals still move the bridges after the case")
    city._operate("switch0")
    check(city.pixel != bridges, "one terminal use changes the bridge layer")
    for deck in city.roofs.get_node("Decks").get_children():
        actor.position = deck.global_position
        check(city.roofs.layered_floor(actor) == (deck.layer != deck.Layer.BOTH and deck.available),
                "warn before removing the ledge under Nora")
    await city.travel(0)
    await frames(8)


func check_run_mode() -> void:
    var here: Vector2 = actor.position
    prefs.change("run_mode",1)
    city._say(city.story.get_child(1).talk)
    await tap(KEY_SHIFT)
    await frames(8)
    check(city.mode == city.Mode.FIELD and not actor._run_latched and actor._tap_left==0.0,
            "the skip press cannot switch running on or arm the next dash")
    actor.mobility = false
    await tap(KEY_SHIFT)
    actor.mobility = true
    check(not actor._run_latched,"toggle cannot get ahead of the mobility repair")
    await tap(KEY_SHIFT)
    key(KEY_D,true)
    await frames(20)
    check(actor._run_latched and actor.velocity.x >= actor.run_speed and actor._dash_time<=0.0,
            "run after releasing the key without spending steam")
    await tap(KEY_SHIFT)
    check(not actor._run_latched and actor.velocity.x < actor.run_speed and actor._dash_time<=0.0,
            "a second single press returns to walking")
    key(KEY_D,false)
    await frames(20)
    await tap(KEY_SHIFT)
    await tap(KEY_SHIFT)
    check(actor._dash_time>0.0 and not actor._run_latched,"double tap dashes and preserves walking")
    await frames(44)
    await tap(KEY_SHIFT)
    await frames(18)
    await tap(KEY_SPACE)
    await tap(KEY_SHIFT)
    check(not actor.is_on_floor() and actor._dash_time>0.0 and actor._run_latched,
            "one airborne press dashes without toggling running")
    await frames(78)
    check(actor.is_on_floor() and actor._run_latched, "the run survives landing")
    prefs.focus(false)
    prefs.focus(true)
    check(not actor._run_latched,"losing focus clears the running latch")
    prefs.rebind(KEY_SHIFT,KEY_J)
    await tap(KEY_J)
    check(actor._run_latched, "rebinding also works for toggled running")
    prefs.reset_keys()
    check(not actor._run_latched,"reset input before returning to the street")
    await tap(KEY_SHIFT)
    prefs.change("run_mode",0)
    check(not actor._run_latched, "hold mode releases a previous toggle")
    actor.position = here
    actor.velocity = Vector2.ZERO
    await frames(22)


func district_checks() -> void:
    city.record.level = 6
    city.state.unlock_old(["SYS_THERM", "SYS_ECHO", "SYS_REVERT", "MOV_WIRE", "ECO_TOWN"])
    city.state.research.inherit_until(6)
    for district in range(1, 6):
        for reward in city.record.REWARDS:
            city.record.mark("%d:%s" % [district, reward])
    for district in 7:
        city.record.mark("%d:visited" % district)
        city.travel(district)
        await frames(24)
        check(not menu.journal.current.city.has("street"), "travel clears the previous position")
        var ground: float = city.street.get_node("Street/Ground").position.y
        var visual: Node = city.growth.get_node("Visuals")
        var stand: Node2D = visual.get_node("Lectern")
        for offset in [-160, 0, 160]:
            actor.position = Vector2(stand.global_position.x + offset, ground)
            await frames(8)
            check(stand.visible and visual.get_node("Voices").visible and not city.hud.prompt.is_visible_in_tree()
                    and "#%d]" % (district + 1) in visual.get_node("Voices/Bubble/Line").text,
                    "read memo in district %d at offset %d with the wire restored" % [district, offset])
        if district == 6:
            await check_passing_voice(visual, ground)
        var x: float = floorf(city.street.get_node("Street/East").position.x * 0.62)
        var facing := -1.0 if district % 2 else 1.0
        actor.position = Vector2(x, ground)
        actor.facing = facing
        await frames(16)
        check(not city._clear_sidewalk(0) and not city._clear_sidewalk(city.street.get_node("Street/East").position.x),
                "both boundary walls reject the body")
        await tap(KEY_F5)
        await tap(KEY_F9)
        await accept()
        await current_town()
        check(city.zone == district and absf(actor.position.x - x) < 1 and actor.facing == facing,
                "safe position and facing in district %d" % district)
        check(absf(actor.position.y - ground) < 1, "feet on current ground")
    await check_menu_motion()
    await check_window_keys()
    await check_run_mode()
    key(KEY_A, true)
    key(KEY_SHIFT, true)
    Input.flush_buffered_events()
    for i in 3:
        await physics_frame
    check(actor._dash_time > 0 and city.street_position(true).is_empty(), "no pavement mark during the dash")
    for i in 24:
        await physics_frame
    check(actor.velocity.x < -actor.walk_speed and not city.street_position(true).is_empty(),
            "stable run after the dash saves its position")
    key(KEY_SHIFT, false)
    key(KEY_A, false)
    await frames(8)
    actor.position.y -= 80.0
    check(city.street_position().is_empty() and city.street_position(true).is_empty(),
            "a stale floor contact after leaving the ground is not a street bookmark")
    await check_arrival_motion()
    actor.position = city.street.get_node("Paths/Awning").global_position + Vector2.UP * 2
    actor.velocity = Vector2.ZERO
    await frames(24)
    check(actor.is_on_floor() and city.street_position(true).is_empty(), "roof cannot stamp a sidewalk position")
    await tap(KEY_F10)
    await choose("Save")
    var note: Label = menu.saves.get_node("Note")
    check(note.is_visible_in_tree() and "구역 입구" in note.text, "roof save explains the entrance before writing")
    await tap(KEY_ESCAPE)
    await tap(KEY_ESCAPE)
