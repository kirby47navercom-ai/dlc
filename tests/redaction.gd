extends "res://tests/automation.gd"
## 여섯 거리의 물증에서 키보드로 세 사건에 진입한다. 이 테스트 전용 저장 하나만 사용한다.
const Archive = preload("res://growth/redaction/archive.tres")
const LetterMouse = preload("res://tests/pointer_input.gd")
const Keys = preload("res://interface/keys/bindings.gd")
var panel


func conversation() -> void:
    for i in 15:
        if city.mode != city.Mode.TALK:
            return
        await tap()


func visit(zone: int, index: int) -> void:
    await city.travel(zone)
    await conversation()
    var seal := city.street.get_node("RedLetter") as Node2D
    check(seal.is_visible_in_tree() and city.growth._case == index, "Visible in district %d" % zone)
    var fixture: Sprite2D = seal.get_node(seal.fixture)
    check(fixture.is_visible_in_tree() and fixture.get_node("Trace").visible, "Ink is on the original fixture")
    check(absf(fixture.global_position.x - seal.global_position.x) <= seal.radius, "Read on the correct surface")
    check(Archive.location(city.state, index) == Archive.files[index].landmark, "The notebook points to both sites")
    # 지점까지는 시험 저장을 쓰고, 마지막 접근과 정지는 실제 방향 키로 확인한다.
    city.hero.position = seal.global_position - Vector2(seal.radius + 22.0,0)
    city.hero.velocity = Vector2.ZERO
    city.hero.get_node("Follow").reset_smoothing()
    await frames(8)
    key(KEY_D, true)
    for step in 50:
        await frames(1)
        if city.hero.position.x >= seal.global_position.x - seal.radius + 12.0:
            break
    check(city.growth._near_letter() and not city.growth.studying(), "Enter reach on foot")
    var wire: bool = city.state.has("MOV_WIRE") and city._hook() != null
    check(city.mode == city.Mode.FIELD and city.hud.prompt.visible == wire, "Do not interrupt walking")
    if wire:
        check(city.hud._prompt_value == "F   와이어 고리", "Keep only the wire action in motion")
    key(KEY_D, false)
    await frames(14)
    check(city.growth._near_letter(), "Approach on foot %d" % zone)
    var prompt: String = city.hud.prompt.get_node("Line").text
    check(city.hud.prompt.visible and Archive.files[index].title in prompt and Archive.files[index].field_action in prompt, "Field hint %d" % zone)
    if wire:
        check("F   와이어" in prompt, "Keep both valid controls at the Tower junction")
    if not evidence_dir.is_empty():
        await frames(36)
        await snap("seal_%d" % zone)


func enter_case(index: int) -> void:
    await tap()
    check(city.mode == city.Mode.TALK and city.hud._speaker == "탐정", "Lead begins investigation %d" % index)
    await conversation()
    panel = city.growth.redaction
    check(panel.visible and panel.index == index and not city.hero.can_move, "Puzzle owns input")
    await frames(20)


func no_credit(before: Vector2i) -> void:
    check(before == Vector2i(city.state.stamps,city.state.xp), "Retries cost no currency and yield no currency")


func reject() -> void:
    var before := Vector2i(city.state.stamps,city.state.xp)
    await tap()
    check(panel.phase == panel.Phase.RETRY and panel.get_node("Result").visible, "Wrong result")
    await frames(8)
    no_credit(before)
    await tap()
    check(panel.phase == panel.Phase.OBSERVE and not panel.get_node("Result").visible, "Retry")


func timed_retry() -> void:
    panel._focus(false)
    var t: float = panel.remaining
    panel._process(5)
    check(is_equal_approx(panel.remaining,t), "Pause when unfocused")
    panel._focus(true)
    panel._process(200)
    check(panel.phase == panel.Phase.RETRY, "Timeout")
    await tap(KEY_SPACE)
    panel._process(200)
    check(panel.timeless and panel.phase == panel.Phase.OBSERVE, "Untimed after timeout")


func reels() -> void:
    var p = panel._board
    await LetterMouse.hit(p.get_node("Reel0/Pick"))
    check(panel.phase == panel.Phase.OBSERVE, "Already selected reel does not submit evidence")
    await tap(KEY_SPACE)
    check(p.held, "Pause film")
    var at: int = p.frame
    await LetterMouse.hit(p.get_node("Reel2/Pick"), MOUSE_BUTTON_WHEEL_UP)
    check(p.held and p.cursor == 2 and p.frame == (at+1)%24, "Wheel inspects one frame on another reel")
    await LetterMouse.hit(p.get_node("Reel0/Pick"), MOUSE_BUTTON_WHEEL_DOWN)
    check(p.cursor == 0 and p.frame == at, "Wheel rewinds to the exact frame")
    var cuts := [{},{},{}]
    for frame in 24:
        await tap(KEY_W)
        for i in 3:
            var actor_frame: int = p.get_child(i).get_node("Window/Citizen/Walker").frame
            cuts[i][actor_frame] = true
    for i in 3:
        check(cuts[i].size() == (6 if i == p.forged else 24), "Forensic frame count")
    if p.cursor == p.forged: await tap(KEY_D)
    var keep: int = p.forged
    await reject()
    check(keep == p.forged, "Preserve evidence")
    await tap(KEY_Q)
    check(p.analyzed, "Replay tool works")
    for i in 3:
        if p.cursor == p.forged: break
        await tap(KEY_A)
    await tap()


func slips() -> void:
    var p = panel._board
    var choices := 0
    var target := Vector2i.ZERO
    for i in 3:
        for j in 3:
            if Archive.matches(p.orders[0][i], p.orders[1][j]):
                target = Vector2i(i,j)
                choices += 1
    check(choices == 1 and target != Vector2i.ZERO, "Exactly one unselected matching letter")
    await reject()
    await timed_retry()
    await tap(KEY_Q)
    check(p.magnify, "Inspect source")
    await LetterMouse.hit(p._card(0,target.x).get_node("Pick"))
    await LetterMouse.hit(p._card(1,target.y).get_node("Pick"))
    check(p.columns == target, "Both records selected")
    await tap()


func cipher() -> void:
    var p = panel._board
    var spent: Dictionary = city.state.invested()
    check(spent[p.blocked] == spent.values().max() and not p.blocked in p.tools and p.tools[0] != p.tools[1], "Investment-sensitive ban")
    check(p.solution[0] != p.solution[1] and p.solution[0] != p.solution[2] and p.solution[1] != p.solution[2], "Distinct digits")
    var code: Array = p.solution.duplicate()
    var tools_seen := []
    for tool in p.TOOLS.values():
        check(tool.icon and not tool.icon in p.symbols and not tool.icon in tools_seen, "Unique instrument: " + tool.label)
        tools_seen.append(tool.icon)
    for i in 2:
        var sheet: Node = p.get_node("Slip%d" % i)
        var instrument: Dictionary = p.TOOLS[p.tools[i]] if spent[p.tools[i]] else p.MANUAL
        check(sheet.get_node("ToolPic").texture == instrument.icon and sheet.get_node("Tool").text == instrument.label, "Tool matches its caption")
    var old := Keys.assigned.duplicate()
    Keys.apply(Keys.replacement(KEY_E,KEY_KP_1))
    await tap(KEY_KP_1)
    check(p.dials == [1,0,0] and p.cursor == 1 and not p.shown[0], "Keypad enters a digit before the rebound inspect action")
    await tap(KEY_BACKSPACE)
    Keys.apply(old)
    await LetterMouse.hit(p.get_node("Slip0/Scan"))
    await frames(18)
    await LetterMouse.hit(p.get_node("Slip1/Scan"))
    panel.key(KEY_E)
    panel.key(KEY_KP_ENTER)
    check(panel.phase == panel.Phase.OBSERVE and panel.get_node("Sheet/Action").disabled and not p.shown[1],
            "Discard early submission while the second scan is folding")
    await frames(18)
    check(p.shown == [true,true] and p.get_node("Slip1/Fact0").is_visible_in_tree()
            and p.get_node("Slip1").scale == Vector2.ONE and not panel.get_node("Sheet/Action").disabled,
            "Unlock only after both results are completely unfolded")
    await reject()
    await timed_retry()
    check(code == p.solution and p.shown == [true,true], "Numbers and scans survive retry")
    var digits: Array = p.dials.duplicate()
    await LetterMouse.hit(p.get_node("Dial2/Pick"), MOUSE_BUTTON_WHEEL_DOWN)
    check(p.cursor == 2 and p.dials[2] == posmod(digits[2]-1,10), "Wheel adjusts the hovered dial")
    await LetterMouse.hit(p.get_node("Dial2/Pick"), MOUSE_BUTTON_WHEEL_UP)
    check(p.dials == digits, "Wheel reverses without disturbing other digits")
    await LetterMouse.hit(p.get_node("Dial0/Pick"))
    for digit in [KEY_4,KEY_5,KEY_6]: await tap(digit)
    await tap(KEY_BACKSPACE)
    check(p.dials == [4,5,0] and p.cursor == 2, "Backspace clears the final typed digit first")
    await tap(KEY_BACKSPACE)
    check(p.dials == [4,0,0] and p.cursor == 1, "Backspace moves to the penultimate digit")
    for i in 3:
        if p.cursor == 0: break
        await tap(KEY_A)
    for digit in code:
        await tap((KEY_0 + int(digit)) as Key)
    check(p.dials == code, "Three digits")
    await tap()


func play() -> void:
    file = "user://three_letters_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
    await station()
    city.record.level = 6
    for zone in range(1,6):
        for event in city.record.REWARDS:
            city.record.mark("%d:%s" % [zone,event])
    city.state.migrate_city(6,city.record.flags,0,0,1270)
    city.state.last_badge = ""
    for i in 3:
        await visit(i*2+1,i)
        var start := Vector2i(city.state.stamps,city.state.xp)
        await enter_case(i)
        if not panel.visible: break
        await tap(KEY_ESCAPE)
        check(city.mode == city.Mode.FIELD and city.hero.can_move and not panel.visible, "Cancel and unlock")
        check(not city.state.has("ACH_COUNTER%d" % (i+1)), "No premature reward")
        no_credit(start)
        await visit(i*2+2,i)
        await enter_case(i)
        if not panel.visible: break
        start = Vector2i(city.state.stamps,city.state.xp)
        match i:
            0: await reels()
            1: await slips()
            2: await cipher()
        check(panel.phase == panel.Phase.SOLVED and city.state.runs.get("unread_case",0) == i+1, "Stored before closing")
        var prize: Vector2i = city.state.CATALOG.breach_reward[i]
        var paid := start + prize + Vector2i(2,15)
        check(city.state.claim_case(i).is_empty(), "No second claim")
        no_credit(paid)
        if i == 0:
            await unload()
            city = City.instantiate()
            city.save_path = file + ".city"
            root.add_child(city)
            await frames(7)
            check(city.mode == city.Mode.TALK and city.state.runs.get("unread_case",0) == 1, "Interrupted result resumes")
        else:
            await tap()
        check(city.hud._spoken == Archive.files[i].ending.get_slice("\n",0).get_slice("|",1), "Correct ending")
        await conversation()
        check(city.mode == city.Mode.FIELD and not city.state.runs.has("unread_case"), "Return to field after testimony")
        var marker = city.growth._letter
        check(not marker.visible and not marker.item.get_node("Trace").visible, "Ink fades on resolution")
        check(marker.item.visible != marker.take_record, "Only the note leaves the street")
        no_credit(paid)
    check(city.state.pending_case() == -1 and city.state.has("ACH_COUNTER3"), "All three resolved")
    check(city.state.backups() == 2, "Case and level both grant protection")
    await unload()
    await station()
    check(not city.state.runs.has("unread_case") and city.state.pending_case() == -1, "Persistence after reading")
    await unload()
    var sample := Growth.new()
    sample.migrate_city(6,{"6:won": true},0,0,1800)
    check(not sample.case_ready(0), "Companion gone")
    sample.unlock_old(["SYS_OWL"])
    check(sample.case_ready(0), "Companion restored")
    await drain_audio()
    print("Three letters, six districts, retries, interrupted reward, testimony, %d failures" % failures)
    quit(1 if failures else 0)
