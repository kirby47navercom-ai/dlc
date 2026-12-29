extends "res://tests/automation.gd"
## Supplemental testimony is optional. Verify both kinds of notebook entry, real
## hit testing in both languages, replay, and the return to the newspaper office.
const Mouse := preload("res://tests/pointer_input.gd")
const Record := preload("res://city/record.gd")
const QUESTIONS := preload("res://casework/files.tres")
var language := 0
var scenes := 0
var cases := 0


func play() -> void:
    var prefs = preload("res://interface/front/preferences.gd").new()
    prefs.storage = file + ".settings"
    prefs.use_window = false
    root.add_child(prefs)
    prefs.change("type_size", 2, false)
    for locale in 2:
        language = locale
        prefs.change("locale", locale, false)
        await station()
        city.state.earn(200, 2200)
        city.state.unlock_old(["UI_BOARD","SYS_INTER","UI_MAP","SYS_ECHO","SYS_THERM","SYS_REVERT",
            "UI_GUIDE","GFX_03","GFX_04","GFX_05","GFX_06","GFX_07"])
        for district in range(1,7):
            city.record.level = district
            for flag in ["visited","npc","asked","a","b"]:
                city.record.flags["%d:%s" % [district,flag]] = true
            city.travel(district)
            await frames(9)
            check(not city._has_interview(), "unproved testimony %d" % district)
            await notebook(false)
            if district in [2,4,5]:
                await heat_reading(false)
            if district in [1,2]:
                await present_at_stand()
            city.state.research.inherit_until(district+1)
            city.apply_growth()
            await notebook(true)
            if district in [2,4,5]:
                await heat_reading(true)
            await testimony("interview")
            city.record.flags["%d:won" % district] = true
            if district == 5:
                city.travel(4)
                await frames(9)
                await testimony("interview_return")
        city._ending()
        var cue: int = city.chapter.solved.count("\n") + 1 + city.story.spring_line
        for i in range(1, cue):
            city.hud.finish_line()
            await tap()
            if city.get_node("HUD/Dispatch").visible:
                await tap(KEY_Q)
                await tap(KEY_D)
                await tap()
                await frames(30)
        check("태엽심" in city.hud._spoken and city.music.get_node("Resonance").voice == &"shell", "spring lands on the right line")
        check(not city._has_interview(), "no more interviews while Otto is stopped")
        city._field()
        city.record.level = 7
        city.record.flags.square = true
        city.state.unlock_old(["SYS_OWL"])
        city.travel(0)
        await frames(9)
        city.mark("after")
        check(not city._has_interview(), "meet the postmaster before showing him the request")
        city.mark("asked")
        city.apply_growth()
        city.hero.position = city.points.get_node("NPC").position - Vector2(62,0)
        city.hero.position.y = 772
        city.hero.velocity = Vector2.ZERO
        await frames(7)
        await tap()
        check(city.hud._scene == &"exchange", "the letter reaches Toby before the postmaster interview")
        for line in 15:
            if city.mode != city.Mode.TALK: break
            city.hud.finish_line()
            await tap()
        check(city.mode == city.Mode.FIELD and city.record.has("5:after"), "the letter has been read")
        await testimony("interview")
        for district in range(1,7):
            city.travel(district)
            await frames(6)
            await notebook(true)
        await unload()
        Slot.clear(file + ".city")
    prefs.queue_free()
    await frames(5)
    await drain_audio()
    print("Witness follow-up · %d conversations · %d notebook states · %d failures" % [scenes,cases,failures])
    quit(1 if failures else 0)


func heat_reading(known: bool) -> void:
    var chapter: Node = city.chapter
    var foundry: bool = city.zone == 2
    var first_pickup := foundry and not known
    var id: String = "heat" if first_pickup else chapter.journal_site
    var spot: Node2D = city.points.get_node(id)
    var balance := Vector3i(city.state.stamps, city.state.xp, city.record.count_rare())
    if city.thermal:
        await tap(KEY_Q)
    if not (known and city.zone == 4):
        check(city._revisit(id).is_empty(), "no heat reading with lens off")
    await tap(KEY_Q)
    city.hero.position = spot.position - Vector2(68,0)
    city.hero.velocity = Vector2.ZERO
    await frames(4)
    check(city.thermal and city._nearest()==spot and not city.film_site(), "read the original site "+id)
    if first_pickup:
        check(city._revisit(chapter.journal_site).is_empty(), "pick up the real order first")
    else:
        check(city._prompt(spot)=="E   다시 조사", "offer the optional reading")
    await tap()
    var expected: String = (chapter.journal_detail + "\n" + chapter.journal_known) if known else chapter.journal
    var label := "thermal %d/%d/%s" % [language, city.zone, known]
    check(city.mode == city.Mode.TALK and first_line(expected), label)
    if city.mode != city.Mode.TALK:
        city._field()
        return
    for line in expected.split("\n",false):
        var words := line.get_slice("|",1)
        check(city.hud._spoken == words, "evidence order " + label)
        var shown: String = city.hud.tr(words)
        readable(shown,label)
        if not known:
            for term in ["유리 온실","태양 편집기","항의 편지","Glasshouse","Sun Editor","protests"]:
                check(term not in shown,"hidden answer "+term)
        city.hud.finish_line()
        await frames(3)
        await tap()
    check(city.mode == city.Mode.FIELD, "leave "+label)
    if first_pickup:
        check(city.has("heat") and city._revisit(chapter.journal_site).is_empty(), "return to the slip after proving the route")
    else:
        check(balance == Vector3i(city.state.stamps, city.state.xp, city.record.count_rare()), "no repeatable pickup "+label)
    if city.thermal:
        await tap(KEY_Q)


func readable(copy: String, label: String) -> void:
    check(not copy.is_empty(), "empty " + label)
    if language == 1:
        for ch in copy:
            if ch >= "가" and ch <= "힣":
                check(false, "untranslated %s %s" % [label,copy])
                break


func notebook(known: bool) -> void:
    var volume = city.notebook
    var area: Node = city.chapter
    await tap(KEY_TAB)
    await frames(18)
    check(volume.visible and volume._at == city.zone, "book at current district")
    for i in 2:
        var button: Button = volume._slots[i]
        var heading: Label = button.get_node("Heading")
        var note: RichTextLabel = button.get_node("Note")
        var expected: String = area.revealed_names[i] if known else area.clue_names[i]
        check(heading.text == expected and city.points.get_node("a" if i == 0 else "b").caption == expected,
            "notebook and street title %s" % expected)
        readable(heading.tr(heading.text), expected)
        readable(note.get_parsed_text(), expected)
        check(note.get_content_height() <= note.size.y, "note layout " + expected)
        if not known and not language:
            check(note.get_parsed_text().replace("\n", " ") == area.notes[i], "initial observation " + expected)
        volume._choose(i)
    var result: Label = volume.get_node("Notes/Case/Connection")
    var summary: String = area.link if known else QUESTIONS.page(area.link_proof).question
    if city.record.level == 7:
        summary = area.after_link
    check(result.text == summary, "deduction %s" % summary)
    if city.zone == 1 and city.record.level < 7:
        # The departure time is public. What the cut tape proves is when the cart arrived.
        var displayed := result.tr(result.text)
        var details := ["cart", "brakes", "departure", "slip"] if language else ["수레", "급제동", "출발", "전표"]
        for detail in details:
            check((detail in displayed.to_lower()) == known, "cart sequence waits for the tape: " + detail)
        check("10:20" not in displayed and "10시 20분" not in displayed, "keep the watch out of the tape summary")
    readable(result.tr(result.text), summary)
    check(result.get_line_count() <= result.get_visible_line_count(), "summary layout " + summary)
    cases += 1
    if city.zone in [1,4,6]:
        await frames(8)
        await snap("book_%d_%d_%d" % [language,city.zone,2 if city.record.level == 7 else int(known)])
    await tap(KEY_ESCAPE)
    await frames(6)


func first_line(lines: String) -> bool:
    var parts := lines.split("\n", false)
    return city.mode == city.Mode.TALK and city.hud._spoken == parts[0].get_slice("|",1) \
        and city.hud._lines == parts.slice(1)


func present_at_stand() -> void:
    var witness: Node = city.chapter
    var file_index: int = city.state.research.negatives.PAGES.find(witness.challenge_until)
    var director = city.reconstruction
    var account: Resource = director.Kit.file(file_index)
    director.episode = file_index
    check(director._testimony(account.start,account.admitted,2)==account.start,"original statement before confrontation")
    city.state.research.prove(witness.challenge_proof)
    city.apply_growth()
    check(city.challenge_open() and city._new_interview(),"the fact opens an optional confrontation")
    await tap(KEY_TAB)
    await frames(30)
    check(city.notebook._challenge_zone==city.zone and city.notebook._page.get_node("Snapshot/Place").text ==
            tr("%s  ·  증언 반박 가능") % tr(witness.speaker), "the notebook marks the witness")
    await tap(KEY_ESCAPE)
    await frames(24)
    var before := Vector2i(city.state.stamps,city.state.xp)
    actor.position = city.points.get_node("NPC").position - Vector2(80,0)
    actor.velocity = Vector2.ZERO
    actor.get_node("Follow").reset_smoothing()
    await frames(18)
    await tap()
    await frames(22)
    check(city.mode==city.Mode.ASK and city._choice==2 and witness.challenge_label in city.hud._body,"third question")
    await tap()
    var hud = city.hud
    if city.mode!=city.Mode.PROOF or not hud.statement:
        check(false,"missing statement")
        city._field()
        return
    await tap(KEY_ESCAPE)
    check(city.mode==city.Mode.ASK and not hud.statement.visible and not city.has("challenged"),"do not auto-submit")
    check(hud.ring.get_node("Slot1/Icon").texture==preload("res://art/slices/strap.tres"),"put back Toby's chinstrap")
    await tap(KEY_ESCAPE)
    director.begin(witness.challenge_until,Callable())
    for i in 10:
        if city.mode!=city.Mode.TALK:break
        hud.finish_line()
        await tap()
    check(director.part==director.Part.INVEST and director.bag.visible,"offer an on-site confrontation before spending the seal")
    check(director.bag.get_node("Page/Note").text=="복원하면 반박 기회가 끝난다.", "warn before the film takes the opportunity")
    await frames(31)
    await tap(KEY_D)
    var option=director.bag.get_node("Commands/Help")
    check(option.visible and option.keys=="F" and director.choice==1,"keep the option when changing channels")
    await frames(21)
    await snap("hearing_%d_%d"%[language,city.zone])
    await Mouse.hit(option.get_node("Caption"))
    check(city.mode==city.Mode.PROOF and director.active,"choose evidence on site")
    await tap(KEY_ESCAPE)
    check(city.mode==city.Mode.INQUIRY and director.choice==1 and director.journal.path(file_index)<0,"back out to the same choice, no cost")
    var in_room: bool = (language==0)==(city.zone==1)
    if in_room:
        await tap(KEY_F)
    else:
        await tap(KEY_ESCAPE)
        await frames(10)
        await tap()
        await tap()
    check(city.mode==city.Mode.PROOF and director.active==in_room,"street and room both offer the same four exhibits")
    var seen := {}
    var answer: int = witness.challenge_wrong.find("")
    check(answer in [2,3] and witness.challenge_pages[answer]==witness.challenge_proof,"active answer matches the proof")
    for step in 4:
        var index: int = (answer+step+1)%4
        await frames(17)
        if step==0:
            await tap(KEY_LEFT)
            check(city._proof==3,"wrap clockwise")
        await Mouse.hit(hud.ring.get_node("Slot%d"%index))
        await frames(17)
        check(city._proof==index and hud.statement.visible and hud.ring.visible,"selection")
        for path in ["Words","Name","Note","Header/Witness","Header/Region"]:
            var line: Label = hud.statement.get_node(path)
            var localized := line.tr(line.text) if line.can_auto_translate() else line.text
            readable(localized, path)
            check(line.get_visible_line_count()>=line.get_line_count(),"statement fit "+path)
        await snap("dispute_%d_%d_%d"%[language,city.zone,index])
        await Mouse.hit(hud.ring.get_node("Instruction/Apply/Caption"))
        var denial: String = witness.challenge_wrong[index]
        if index!=answer:
            check(first_line(denial) and not seen.has(denial) and not city.has("challenged"),"distinct reply for "+str(index))
            seen[denial] = true
            hud.finish_line()
            await tap()
            check(city.mode==city.Mode.PROOF and city._proof==index and hud.statement.visible,"retry the same claim")
        else:
            check(first_line(witness.challenge_answer) and city.has("challenged") and seen.size()==3,"admission")
            for beat in 2:
                hud.finish_line()
                await tap()
    if in_room:
        check(city.mode==city.Mode.INQUIRY and director.choice==1 and not option.visible and director.journal.path(file_index)<0,
                "same room, same choice, no second confrontation")
        check(director.bag.get_node("Page/Note").text=="현장에 남은 의문", "no stale warning after the admission")
        await tap(KEY_ESCAPE)
    var after: String = director._testimony(account.start,account.admitted,2)
    check(after.get_slice("\n",2)==account.admitted and after.count("\n")==account.start.count("\n"),"film remembers the admission")
    check(city.mode==city.Mode.FIELD and not city.challenge_open() and Vector2i(city.state.stamps,city.state.xp)==before,"no penalty, payout or repeat")
    var saved := Record.new()
    saved.save_path = city.save_path
    check(saved.restore() and saved.has("%d:challenged"%city.zone),"save the change of testimony")
    saved.free()
    director.episode = -1


func testimony(tag: String) -> void:
    var topic: String = city.chapter.interview_return_label if tag == "interview_return" else city.chapter.interview_label
    var lines: String = city.chapter.get(tag)
    var npc = city.points.get_node("NPC")
    city.hero.position = npc.position - Vector2(62,0)
    city.hero.position.y = 772
    city.hero.velocity = Vector2.ZERO
    await frames(7)
    check(city._new_interview() and npc.visible and npc.get_node("Glint").visible, "new " + topic)
    var balance := Vector2i(city.state.stamps, city.state.xp)
    await tap()
    await frames(23)
    check(city.mode == city.Mode.ASK and city._choice == 2, "focus on new question " + topic)
    if city.mode != city.Mode.ASK:
        city._field()
        return
    var body: RichTextLabel = city.hud.card.get_node("Body")
    var content := body.get_parsed_text()
    readable(content, topic)
    check(body.tr(topic) in content, "printed question " + topic)
    check(body.get_content_height() <= body.size.y, "question height " + topic)
    check(body.get_theme_font_size("normal_font_size") > 24 and
            body.get_theme_font_size("bold_font_size") == body.get_theme_font_size("normal_font_size"),
            "large text for both current and other questions "+topic)
    await snap("ask_%d_%d_%s" % [language,city.zone,tag])
    await tap(KEY_DOWN)
    check(city._choice == 0, "wrap to first")
    await tap(KEY_UP)
    check(city._choice == 2, "wrap back to supplementary question")
    await tap(KEY_UP)
    check(city._choice == 1, "middle question")
    var y := maxf(0.0, (body.size.y-body.get_content_height()) * 0.5) + body.get_paragraph_offset(2) + 10
    await Mouse.send(self, body.get_global_transform_with_canvas() * Vector2(140,y))
    check(first_line(lines), "third row " + topic)
    check(city.has(tag) and not city._new_interview() and not npc.get_node("Glint").visible, "read once " + topic)
    if city.zone == 0:
        var paper = city.hud.exhibit
        check(paper.shot == paper.Shot.SIGNED and paper.get_node("Letter/Imprint").visible and not paper.get_node("Ask").visible,
            "the returned letter is already stamped")
    if city.zone == 4 or city.zone == 0:
        await frames(27)
        await snap("talk_%d_%d_%s" % [language,city.zone,tag])
    for line in lines.split("\n", false):
        check(city.mode == city.Mode.TALK and city.hud._spoken == line.get_slice("|",1), "line " + line)
        city.hud.finish_line()
        await tap()
    check(city.mode == city.Mode.FIELD, "back to field " + topic)
    var restored := Record.new()
    restored.save_path = city.save_path
    check(restored.restore() and restored.has("%d:%s" % [city.zone,tag]), "save question " + topic)
    restored.free()
    if city.errand and city.errand.offers():
        # 새 질문이 끝나야 부탁이 나온다. 여기서는 끝낸 뒤의 다시 듣기를 본다.
        city.state.runs["errand%d" % city.zone] = 193
    await tap()
    await frames(20)
    check(city.mode == city.Mode.ASK and city._choice == 0, "regular question after reading " + topic)
    await tap(KEY_LEFT)
    await tap()
    check(first_line(lines), "replay " + topic)
    check(balance == Vector2i(city.state.stamps, city.state.xp), "no repeat reward " + topic)
    city._field()
    scenes += 1
