extends "res://tests/automation.gd"
## 실제 InputEvent와 키 그림 위 마우스 클릭을 같은 경로로 검사한다.
const Cap := preload("res://interface/keys/keycap.gd")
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
    inspect_caps(h.notice,"A D Space")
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


func book_keys() -> void:
    await station()
    city._field()
    journal = city.get_node("Book")
    help = journal.get_node("Notes/Help")
    await tap(KEY_TAB)
    await frames(22)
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
    inspect_caps(journal.get_node("Notes/Insert/Move"),"A D E S Space")
    await capture("controls")
    await tap(KEY_ESCAPE)
    await tap(KEY_M)
    await frames(25)
    var route := journal.get_node("Route/Keys") as Control
    inspect_caps(route,"A D")
    await click(route.get_node("Caps/Second"))
    check(journal._at == 1 and journal._map,"route button advances")
    await capture("route")
    await tap(KEY_M)
    check(city.mode == city.Mode.FIELD,"back to field")


func device_keys() -> void:
    city._ask()
    await frames(23)
    inspect_caps(city.hud.card,"A D E Esc")
    await capture("ask")
    await tap(KEY_ESCAPE)
    city._mode(city.Mode.MACHINE)
    var machine = city.get_node("Machines")
    machine.open_device("board")
    await frames(26)
    var row := machine.get_node("Console/Instructions") as Control
    inspect_caps(row,"A D E Esc")
    var first: int = machine._cursor
    await click(row.get_node("Adjust/Caps/Second"))
    check(first != machine._cursor,"machine keypad click")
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


func play() -> void:
    file = "user://command_keys_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
    await alley_keys()
    await book_keys()
    await device_keys()
    await drain_audio()
    check(Slot.clear(file,true),"isolated saves")
    print("Key illustrations: press, click, lock and restore, ",drawn," rendered frames, ",failures," failures")
    quit(int(failures > 0))
