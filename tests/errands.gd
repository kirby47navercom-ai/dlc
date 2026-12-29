extends "res://tests/automation.gd"
## 주민의 부탁 여섯 건. 답이 하나뿐인지, 단서가 다른 조사와 겹치지 않는지 보고
## 두 언어로 부탁부터 결과까지 실제 입력으로 끝낸다.
const Mouse := preload("res://tests/pointer_input.gd")
const KEYS := ["post", "station", "foundry", "garden", "press", "canal"]
var solutions: Array[PackedInt32Array] = []
var photos := 0
var turns := 0


func orders(rest: Array, head: Array, out: Array[PackedInt32Array]) -> void:
    if rest.is_empty():
        out.append(PackedInt32Array(head))
    for item in rest:
        orders(rest.filter(func(x): return x != item), head + [item], out)


func model() -> void:
    for key in KEYS:
        var account: Resource = load("res://city/errands/%s.tres" % key)
        var all: Array[PackedInt32Array] = []
        orders(range(account.items.size()), [], all)
        var right := all.filter(account.fits)
        check(right.size() == 1, "one answer for %s, found %d" % [key, right.size()])
        solutions.append(right[0])
        check(not account.fits(account.opening), "unsolved at the start " + key)
        # 메모 하나를 빼도 답이 정해지면 그 단서를 찾으러 갈 까닭이 없다.
        for skip in account.rules.size():
            if account.rules[skip].is_empty() or account.lies:
                continue
            var loose := all.filter(func(order): return account.broken(order).size() <= int(skip in account.broken(order)))
            check(loose.size() > 1, "%s needs note %d" % [key, skip])
        for i in account.rules.size():
            check(account.rules[i].is_empty() or account.lies > 0 or not account.replies[i].is_empty(), "%s answers a mistake on note %d" % [key, i])
        for list in [account.notes, account.places, account.spots, account.replies]:
            check(list.size() == account.rules.size(), "aligned notes " + key)


func shot(id: String) -> void:
    await frames(20)
    if DisplayServer.get_name() == "headless":
        return
    await RenderingServer.frame_post_draw
    var dest := "user://"
    for option in OS.get_cmdline_user_args():
        if option.begins_with("--capture-dir="):
            dest = option.trim_prefix("--capture-dir=")
    check(root.get_texture().get_image().save_png(dest.path_join("errand_%s.png" % id)) == OK, "photo " + id)
    photos += 1


func stand(spot: Node2D) -> void:
    city.hero.position = spot.global_position - Vector2(40, 0)
    city.hero.velocity = Vector2.ZERO
    await frames(8)
    check(city._nearest() == spot, "%s reaches %s" % [city.zone, spot.name])


func listen(lines: String) -> void:
    check(city.mode == city.Mode.TALK and city.hud._spoken == lines.get_slice("\n", 0).get_slice("|", 1), "hear " + lines.left(24))
    for i in 20:
        if city.mode != city.Mode.TALK:
            break
        city.hud.finish_line()
        await tap()
    check(city.mode == city.Mode.FIELD, "conversation ends")


func written(board: Node) -> void:
    for label: Label in board.find_children("*", "Label", true, false):
        if not label.is_visible_in_tree() or label.text.is_empty():
            continue
        var font := label.get_theme_font("font")
        var point := label.get_theme_font_size("font_size")
        var copy: String = label.tr(label.text) if label.can_auto_translate() else label.text
        for row in copy.split("\n"):
            check(font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x <= label.size.x + 1, "width %s: %s" % [label.get_path(), row])
        check(font.get_height(point) * (label.text.count("\n") + 1) <= label.size.y + 1, "height %s: %s" % [label.get_path(), label.text])
        if TranslationServer.get_locale().begins_with("en"):
            for ch in label.tr(label.text):
                check(ch < "가" or ch > "힣", "untranslated " + label.text)


func try_instrument(board: Node, zone: int, language: int) -> void:
    var base: PackedInt32Array = board.order.duplicate()
    var control := board.get_node("Desk/Commands/Inspect")
    var readout := board.get_node("Desk/Proof")
    var tool: Key = [KEY_R,KEY_R,KEY_Q,KEY_R,KEY_R,KEY_T][zone]
    check(control.is_visible_in_tree() and not readout.visible,"earned instrument "+str(zone))
    if language:
        await Mouse.hit(control.get_node("Caption"))
    else:
        await tap(tool)
    await frames(18)
    check(readout.visible and readout.layout == base and board.held == -1, "see the proposed order without moving it")
    check(board.get_node("Desk/Commands").size.x<=957,"all six verbs fit below the board")
    written(board)
    for i in base.size():
        var proof: Sprite2D = board._cards[i].get_node("Paper/Trace")
        check(proof.frame == zone*5 + base[i], "each mark travels with its exhibit")
        check(board._cards[i].get_node("Paper/Heat").visible == (zone == 2 and base[i] < 2), "residual heat follows only the warm boots")
    await shot("glass_%d_%d" % [language,zone])
    var start := Mouse.center(board._cards[0])
    var end := Mouse.center(board._cards[1])
    await Mouse.drag(self,[start,start+Vector2(0,-340)])
    check(board.held == -1 and board.order == base,"release outside the tray cancels the swap")
    await Mouse.drag(self,[start,start.lerp(end,.35),end])
    await frames(18)
    check(board.order[0] == base[1] and board.order[1] == base[0],"drag to trade two positions")
    check(readout.layout == board.order and readout.visible, "the instrument follows the trade")
    if zone == 2:
        check(readout.studs()[base[0]] == 3 and readout.studs()[base[1]] == 2, "weigh the proposed stud counts")
    await Mouse.drag(self,[end,end.lerp(start,.25),start],true)
    check(board.held == -1 and board.order == base,"release position wins over a coalesced mouse sample")
    await tap(tool)
    check(not readout.visible and board.order == base and city.mode == city.Mode.ERRAND, "turn off the instrument")


func errand(zone: int, language: int) -> void:
    var mark := "%d_%d" % [language, zone]
    if city.mode == city.Mode.TALK:
        city._field()
    city._visuals()
    var site: Node = city.errand
    var account: Resource = site.account
    check(site.offers() and site.get_node("Mail").visible, "favor waits in %d" % zone)
    # 다른 조사 지점과 닿는 범위가 겹치면 E가 다른 곳으로 간다.
    var own: Array[Node2D] = [site.get_node("Desk")]
    own.append_array(site._clues())
    for a in own:
        for b in city.points.get_children() + own:
            if a != b and b.visible and absf(a.global_position.y - b.global_position.y) < 100 and b.name != &"Hook":
                check(absf(a.global_position.x - b.global_position.x) >= maxf(a.reach, b.reach) + 60, "%d: %s beside %s" % [zone, a.name, b.name])
    await stand(city.points.get_node("NPC"))
    check(city._prompt(city._nearest()) == "E   부탁 듣기", "offer on the resident")
    if zone == 1:
        city.hud.hint(city.goal(), 4, true)
        await shot("mail_" + mark)
    var purse := Vector2i(city.state.stamps, city.state.xp)
    await tap()
    await listen(account.request)
    check(site.active() and account.notice in city.goal(), "goal follows the favor")
    await stand(site.get_node("Desk"))
    await shot("place_" + mark)
    await tap()
    check(city.mode == city.Mode.ERRAND and site.board.visible, "open the table early")
    var board: Node = site.board
    check(not board.can_examine(), "wait for source notes before projecting evidence in "+str(zone))
    await tap(KEY_F)
    check(city.mode == city.Mode.ERRAND and board.get_node("Desk/Talk").visible and Vector2i(city.state.stamps, city.state.xp) == purse, "a wrong try costs nothing")
    written(board)
    await tap(KEY_ESCAPE)
    check(city.mode == city.Mode.FIELD, "leave the table")
    var clues: Array[Node2D] = site._clues()
    var visits := range(clues.size())
    if language:
        visits.reverse()
    for i in visits:
        var need: String = clues[i].get_meta("tool", "")
        await stand(clues[i])
        if need:
            await tap()
            check(clues[i].visible and city.mode == city.Mode.FIELD, "needs %s first" % need)
            await tap(KEY_Q if need == "thermal" else KEY_T)
            await stand(clues[i])
        if i in [0, clues.size() - 1] or language == 0:
            await shot("clue_%s_%d" % [mark, i])
        await tap()
        await listen(account.found[i])
        check(not clues[i].visible, "clue filed once")
        var ready := true
        for note in account.reference_notes:
            ready = ready and site.seen(note)
        check(board.can_examine() == ready, "gate the instrument for either order of inspection")
        if zone == 2 and i == 1 and language:
            check(not board.can_examine(), "the scale does not reveal any stud counts from a missing order")
        if zone == 2 and i == 1 and not language:
            await stand(site.get_node("Desk"))
            await tap()
            await tap(KEY_Q)
            check(board.get_node("Desk/Proof").visible, "the proposed counts are known before the last delivery")
            for card in board._cards:
                check(not card.get_node("Paper/Heat").visible,"the unobserved warm soles stay hidden")
            await tap(KEY_ESCAPE)
            check(city.mode == city.Mode.FIELD, "leave the live scale")
        if need == "thermal":
            await tap(KEY_Q)
    await stand(site.get_node("Desk"))
    await tap()
    await try_instrument(board,zone,language)
    # 메모를 다 모은 뒤의 오답은 어긋난 메모를 짚는다.
    await tap(KEY_F)
    check(board._line in account.replies, "a reply names the broken note")
    written(board)
    await shot("wrong_" + mark)
    await tap(KEY_H)
    await tap(KEY_H)
    check(board._line.ends_with(account.hints[1]), "second hint")
    written(board)
    var answer := solutions[zone]
    # 한 번은 마우스로 바꾸고, 닫았다 열어 자리가 남는지 본다.
    var first := board.order.find(answer[0]) as int
    if first != 0:
        await Mouse.hit(board._cards[first])
        await Mouse.hit(board._cards[0])
        turns += 1
    check(board.order[0] == answer[0], "swap with the mouse")
    await tap(KEY_ESCAPE)
    var kept: Dictionary = JSON.parse_string(JSON.stringify(city.state.snapshot()))
    check(Growth.new().restore(kept), "favor survives the save")
    await tap()
    check(board.order[0] == answer[0], "table keeps its order")
    for slot in range(1, answer.size()):
        var from: int = board.order.find(answer[slot])
        if from == slot:
            continue
        while board.cursor != from:
            await tap(KEY_D)
        await tap()
        while board.cursor != slot:
            await tap(KEY_A)
        await tap()
        turns += 1
    check(board.order == answer, "arranged %d" % zone)
    await shot("right_" + mark)
    await tap(KEY_F)
    await listen(account.solved)
    check(site.reports() and Vector2i(city.state.stamps, city.state.xp) == purse, "paid after telling the resident")
    await stand(city.points.get_node("NPC"))
    await tap()
    check(city.state.stamps >= purse.x + site.postage and city.state.xp >= purse.y + site.points, "paid once")
    await listen(account.thanks)
    var paid: int = city.state.stamps
    await stand(site.get_node("After"))
    await shot("after_" + mark)
    await tap()
    await listen(account.after)
    check(city.state.stamps == paid and not site.offers() and not site.active() and not site.get_node("Mail").visible, "favor closed")


func play() -> void:
    model()
    var prefs = preload("res://interface/front/preferences.gd").new()
    prefs.storage = file + ".settings"
    prefs.use_window = false
    root.add_child(prefs)
    for language in 2:
        prefs.change("type_size", 2 * language, false)
        prefs.change("locale", language, false)
        await station()
        city.state.earn(200, 2200)
        city.state.unlock_old(["UI_BOARD","SYS_INTER","UI_MAP","SYS_ECHO","SYS_THERM","SYS_REVERT","ACH_DEEP",
                "UI_GUIDE","GFX_02","GFX_03","GFX_04","GFX_05","GFX_06","GFX_07"])
        for zone in range(1, 6):
            city.record.level = zone
            for flag in ["visited", "npc", "asked", "a", "b", "after", "interview", "interview_return"]:
                city.record.flags["%d:%s" % [zone, flag]] = true
            city.state.research.inherit_until(zone + 1)
            city.travel(zone)
            await frames(10)
            check(not city.errand.offers() and not city.errand.get_node("Mail").visible, "case first in %d" % zone)
            for flag in ["won", "prism0", "prism1", "prism2", "switch0", "switch1", "switch2", "switch3"]:
                city.record.flags["%d:%s" % [zone, flag]] = true
            await errand(zone, language)
        # 오토를 안고 돌아가는 길에는 아무도 새 부탁을 하지 않는다.
        city.state.runs.erase("errand5")
        city.record.level = 6
        for flag in ["visited", "npc", "asked", "a", "b", "won"]:
            city.record.flags["6:" + flag] = true
        city.record.flags["square"] = true
        city.travel(5)
        await frames(8)
        check(not city.errand.offers(), "no favors on the walk to the Workbench")
        city.record.level = 7
        city.state.unlock_old(["SYS_OWL"])
        for tag in ["0:npc", "0:after", "0:asked", "last_bench"]:
            city.record.flags[tag] = true
        city.travel(0)
        await frames(10)
        check(city._new_interview() and not city.errand.offers(), "the new question comes before the favor")
        city.record.flags["0:interview"] = true
        await errand(0, language)
        await unload()
        Slot.clear(file + ".city")
    prefs.queue_free()
    await frames(5)
    await drain_audio()
    print("Errands · %d answers, %d moves, %d captures, %d failures" % [solutions.size(), turns, photos, failures])
    quit(1 if failures else 0)
