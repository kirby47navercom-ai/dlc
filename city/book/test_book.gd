extends SceneTree
## godot --headless --script res://city/book/test_book.gd
## 렌더링 모드로 실행하고 뒤에 -- capture 를 붙이면 user://에 검수 이미지를 남긴다.

var book := preload("res://city/book/Book.tscn").instantiate()
var story := preload("res://city/story/Story.tscn").instantiate()
var record := preload("res://city/record.gd").new()
var failures := 0
var arrivals: Array[int] = []
var badges_requested := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, message: String) -> void:
    if not ok:
        push_error(message)
        failures += 1


func press(key: Key, repeat := false) -> void:
    var event := InputEventKey.new()
    event.physical_keycode = key
    event.pressed = true
    event.echo = repeat
    book.handle_key(event)


func capture(tag: String) -> void:
    if "capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
        await create_timer(0.3).timeout
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        image.resize(1120, 630, Image.INTERPOLATE_LANCZOS)
        var path := ProjectSettings.globalize_path("user://book_" + tag + ".jpg")
        image.save_jpg(path, 0.95)
        print(path)


func check_text(block: String, chapter: int) -> void:
    for line in block.split("\n"):
        var parts := line.split("|")
        check(parts.size() == 2 and not parts.has(""), "Invalid speech: " + line)
        check(parts[-1].length() <= 43, "Long speech: " + line)
        check(chapter >= 5 or not line.begins_with("!"), "Early red text: " + line)


func check_story() -> void:
    check(story.get_child_count() == 7, "District count")
    for key in ["delivery", "delivery_signal", "delivery_closed", "safe", "safe_closed", "finale", "arrival", "square", "repair", "bench"]:
        check_text(story.get(key), 0)
    for chapter in story.get_children():
        var i := chapter.get_index()
        for key in ["intro", "talk", "ask", "interview", "solved", "restored", "after", "bonus", "echo", "journal"]:
            check_text(chapter.get(key), i)
        if i < 4:
            check_text(chapter.diary, i)
        for key in ["diary_known", "echo_known", "echo_pair", "echo_pending", "journal_detail", "journal_known", "bonus_returned", "interview_return", "quiet_bonus", "quiet_journal"]:
            if chapter.get(key):
                check_text(chapter.get(key), i)
        check(chapter.clues.size() == 2 and chapter.notes.size() == 2 and chapter.clue_names.size() == 2, "Clues")
        for clue in chapter.clues:
            check_text(clue, i)
        for summary in chapter.notes:
            check(not summary.is_empty() and summary.length() <= 50, "Note: " + summary)
        if i > 0:
            check(not chapter.after_link.is_empty() and chapter.after_link.length() <= 50, "Epilogue " + chapter.region)
        check(not chapter.link.is_empty() and chapter.link.length() <= 50, "Link: " + chapter.link)


func click(button: Control) -> void:
    for down in [true, false]:
        var event := InputEventMouseButton.new()
        event.position = button.get_global_rect().get_center()
        event.pressed = down
        event.button_index = MOUSE_BUTTON_LEFT
        root.push_input(event, true)


func run() -> void:
    root.add_child(book)
    check_story()
    book.closed.connect(func(destination: int): arrivals.append(destination))
    book.badges_requested.connect(func(): badges_requested += 1)
    book.open(true, story, record, "")
    check(not book.visible, "Map locked at the station")
    book.open(false, story, record, "역장을 만나고 승강장에서 검열 열차의 흔적을 찾아보자.")
    check(book.visible and book.get_node("Notes").visible, "Initial journal")
    check(not book.has_node("Route"), "opening case notes skips the tram map")
    var memo: int = record.growth.research.sealed
    record.growth.research.sealed = 0
    press(KEY_A)
    check(book.get_node("Notes/Case/Stamp/Status").text == "조사 중", "The first case stays open until its memo is corrected")
    record.growth.research.sealed = memo
    book.open(false, story, record, "역장을 만나고 승강장에서 검열 열차의 흔적을 찾아보자.")
    press(KEY_M)
    check(book.get_node("Notes").visible, "Map shortcut locked")
    check(book.get_node("Notes").scale == Vector2.ONE, "Paper motion locked")
    await capture("start")
    var summary := book.get_node("Notes/Dispatch")
    check(not book.has_node("Notes/Ledger"), "initial summary does not open the ledger")
    check("중앙역" in summary.get_node("Next").text and "심문" in summary.get_node("Jobs").text, "Requirements before buying")
    click(summary.get_node("Open"))
    var ledger := book.get_node("Notes/Ledger")
    check(ledger.visible and not book.get_node("Notes/Case").visible, "Open evidence index by mouse")
    press(KEY_D)
    press(KEY_M)
    press(KEY_F1)
    check(ledger.visible and not book.get_node("Notes/Insert").visible, "Index owns input")
    await capture("ledger_open")
    click(ledger.get_node("Back"))
    check(not ledger.visible and book.get_node("Notes/Case").visible, "Return from index by mouse")
    press(KEY_F2)
    press(KEY_ESCAPE)
    check(book.visible and not ledger.visible, "Close only the ledger")
    var insert := book.get_node("Notes/Insert")
    check(not insert.visible and not book.get_node("Notes/Case/Washi").visible, "Initial stationery")
    click(book.get_node("Notes/Details"))
    check(insert.visible, "Mouse opens the insert")
    press(KEY_D)
    click(book.get_node("Notes/Record/ToBadges"))
    check(badges_requested == 0 and book.get_node("Notes/Case/Title").text == story.get_child(1).title, "Modal input")
    press(KEY_ESCAPE)
    check(book.visible and not insert.visible, "Escape dismisses only the insert")
    click(book.get_node("Notes/Record/ToBadges"))
    check(badges_requested == 1, "Open achievements by mouse")
    press(KEY_TAB)
    check(arrivals == [-1] and not book.visible, "Closing the journal")
    for i in range(1, 7):
        for key in record.REWARDS:
            record.mark("%d:%s" % [i, key])
        record.growth.research.inherit_until(i+1)
        record.repair()
        if i == 1:
            book.open(true, story, record, "")
            check(not book.visible, "Story progress cannot unlock a map")
            record.growth.unlock_old(["UI_GUIDE", "UI_MAP"])
            record.growth.archive["1"] = {"mask": 1}
            book.open(true, story, record, "")
            check(book.get_node("Route/Signal").visible and book.get_node("Route").scale.x < 1.0, "Map unfolding")
            check(book.get_node("Route/Stops/Tower").disabled, "Tower lock")
            check("균열  1개" in book.get_node("Route/Remaining").text, "Partially cleared area")
            record.growth.archive["1"] = {"mask":3, "delay":0.0, "away":true, "gold":0}
            book.open(true, story, record, "")
            check("균열  2개" in book.get_node("Route/Remaining").text, "Rifts ready for the next visit")
            record.growth.archive["1"] = {"mask": 1}
            book.open(true, story, record, "")
            press(KEY_D, true)
            check(not book.get_node("Route/Track").visible, "Hide route to current district")
            check(not book.get_node("Route/Stops/Tower/Point").visible, "Hide locked pin")
            await capture("early_route")
            press(KEY_D)
            check(book.get_node("Route/Track").visible, "Draw route to destination")
            await capture("transfer")
            press(KEY_E)
            check(arrivals.back() == 2 and not book.visible, "Train to the foundry")
    book.open(false, story, record, "가방을 열어 단서를 확인하자.")
    press(KEY_E)
    check("작업대" in book.get_node("Notes/Case/Connection").text, "Board requires purchase")
    for tag in record.RARE:
        record.mark(tag)
    check(not record.growth.has("ACH_100"), "Collection alone does not grant all upgrades")
    for item in record.growth.upgrades:
        record.growth.unlock_old([item.id])
    record.growth.completion()
    record.repair()
    book.open(false, story, record, "숨겨진 기록을 모두 찾았어. 우체국 벤치에서 부엉이와 잠깐 쉬어 가자.")
    check(book.get_node("Notes").scale.x < 1.0, "Journal unfolds")
    for i in 3:
        press(KEY_F1)
        press(KEY_ESCAPE)
        press(KEY_M)
        press(KEY_TAB)
    press(KEY_F1)
    check(insert.scale.x < 1.0 and not book.get_node("Route/Signal").visible, "Insert and pin reset")
    var details := insert.get_node("Details")
    check(insert.visible and details.get_node("Tools/Heat").visible and details.get_node("Tools/Heat").keys == "Q", "Restored commands")
    check(book.get_node("Notes/Case/Washi").visible, "Restored binding")
    for field in ["Move", "Action", "Tools", "Other"]:
        check(details.get_node(field).size.x <= 842, "Long command list " + field)
    await capture("details")
    click(details.get_node("Back"))
    check(not insert.visible, "Back to journal")
    for goal in ["단서 조합과 탐지   ·   게임 Lv. 12 필요    /    균열과 제보로 경험치 획득",
            "첫 차양 끝에서 점프 후 Shift    ·    옥상에서 R   호외 추적",
            "검수 작업대   ·   공중 연계 부스트    우표 12장 필요 / 보유 100장"]:
        book.open(false, story, record, goal)
        await process_frame
        check(book.get_node("Notes/Record/Goal").size.y <= 201, "Goal size " + goal)
    book.open(false, story, record, "숨겨진 기록을 모두 찾았어. 우체국 벤치에서 부엉이와 잠깐 쉬어 가자.")
    var medals := book.get_node("Notes/Record/Medals") as Label
    check("완전한 해상도" in medals.text and medals.get_line_count() <= 2, "Full set achievement")
    for i in range(7):
        var index := (i + record.zone) % 7
        press(KEY_DOWN)
        press(KEY_E)
        press(KEY_E)
        var link := book.get_node("Notes/Case/Connection")
        var expected: String = story.findings[story.conclusion(record)] if index == 0 else story.get_child(index).after_link
        check(link.text == expected, "Combined clues in district %d" % index)
        check(book.get_node("Notes/Case/Thread").visible, "Connection " + str(index))
        if "capture" in OS.get_cmdline_user_args():
            await create_timer(0.4).timeout
        await process_frame
        for slot in ["First","Second"]:
            var note: RichTextLabel = book.get_node("Notes/Case/" + slot + "/Note")
            var chapter := story.get_child(index)
            var n := 0 if slot == "First" else 1
            var original: String = chapter.notes[n]
            if index != 0:
                var verified: Resource = chapter.files.page(chapter.clue_proofs[n])
                original = verified.brief if verified.brief else verified.finding
                check(book.get_node("Notes/Case/" + slot + "/Heading").text == chapter.revealed_names[n], "Updated title")
            check(note.get_parsed_text().replace("\n", " ") == tr(original), "All evidence readable")
            if index == 1 and slot == "First":
                check("[b]10시 20분[/b]" in note.text and "열 분" in link.text, "Stopped watch and recovered testimony")
            check(note.get_content_height() <= note.size.y, "Evidence overflow %d %s" % [index, slot])
        check(link.size.y <= 111, "Deduction overflow %d" % index)
        check(book.get_node("Notes/Record/Goal").size.y <= 177, "Goal overflow")
        await capture("page_%d" % index)
        press(KEY_D)
    press(KEY_M)
    check("균열  3개" in book.get_node("Route/Remaining").text, "Upgraded route")
    check("미수집  0개" in book.get_node("Route/Remaining").text, "All records")
    await capture("route")
    click(book.get_node("Route/Stops/Tower"))
    check(arrivals.back() == 6 and not book.visible, "Travel by pin")
    book.open(true, story, record, "")
    click(book.get_node("Route/Stops/Post/Point"))
    check(arrivals.back() == 0 and not book.visible, "Travel by stop marker")
    book.open(true, story, record, "")
    press(KEY_TAB)
    click(book.get_node("Notes/Case/First"))
    click(book.get_node("Notes/Case/Second"))
    check(book.get_node("Notes/Case/Connection").text == story.get_child(1).after_link, "Mouse pairing after the delivery")
    press(KEY_ESCAPE)
    check(arrivals.back() == -1, "Cancel")
    check(book.get_node("Notes").scale == Vector2.ONE and book.get_node("Notes").rotation == 0.0, "Immediate close resets")
    book.open(false, story, record, "의회 탑    E   오버클럭    G   연쇄 역전    ·    Tab   수첩")
    record.growth.reward("patrol")
    for i in 3:
        book.open(false, story, record, "의회 탑    E   오버클럭    G   연쇄 역전    ·    Tab   수첩")
        press(KEY_F2)
        check(ledger.get_node("Step2/Done").visible, "All three effects")
        check(ledger.get_node("File%d/Status" % i).text == "수사 가능", "Current case")
        if i == 0:
            check("완료 균열" in summary.get_node("Jobs").text, "First commission seal")
        await capture("ledger_%d" % i)
        check(not record.growth.claim_case(i).is_empty(), "Solve red letter")
        press(KEY_F2)
    record.growth.runs.album = record.growth.Album.CENTER
    record.growth.runs.relay_wins = 5
    book.open(false, story, record, "의회 탑    E   오버클럭    G   연쇄 역전    ·    Tab   수첩")
    check("성공 5회" in summary.get_node("Next").text, "Tower history")
    await capture("active_note")
    press(KEY_F2)
    check("3 / 3" in ledger.get_node("Count").text and "밀로" in ledger.get_node("File2/Note").text, "Known keepsakes")
    await capture("ledger_final")
    press(KEY_TAB)
    check(book.visible and not ledger.visible, "Tab returns to cases")
    press(KEY_ESCAPE)
    book.queue_free()
    record.free()
    story.free()
    # Audio playback references are released by the mixer on its own clock.
    var deadline := Time.get_ticks_msec() + 250
    while Time.get_ticks_msec() < deadline:
        OS.delay_msec(2)
        await process_frame
    if not failures:
        print("PASS 7 districts, locked pins, map and journal, keyboard and button events")
    quit(failures)
