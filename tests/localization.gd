extends SceneTree
## Check source identity, puzzle formatting, marked phrases and live relayout.
const Lexicon := preload("res://interface/language/lexicon.gd")
const Preferences := preload("res://interface/front/preferences.gd")
const Paragraph := preload("res://interface/press/paragraph.gd")
const Bindings := preload("res://interface/keys/bindings.gd")
const Survey := preload("res://reconstruction/survey/survey.gd")
const Kit := preload("res://reconstruction/devices/kit.gd")
const Actions := preload("res://tests/reconstruction_inputs.gd")
const FilmTray := preload("res://casework/observations/tray.gd")
const FontBody := preload("res://interface/press/body.tres")
const WITNESSES := ["Post.talk.0","Station.talk.2","Foundry.talk.0","Greenhouse.talk.2",
        "Press.talk.2","Canal.talk.2","Tower.talk.2"]
const WINDOWS := {"맑음":49, "빈손":71, "모두 동의":96}
var failures := 0
var checked := 0
var hangul := RegEx.create_from_string("[가-힣ㄱ-ㅎㅏ-ㅣ]")
var placeholder := RegEx.create_from_string(r"%%|%(?:[0-9]+|\.[0-9]+)?[dfs]")
var key := RegEx.create_from_string(r"(?<![a-zA-Z0-9])(?:F1[01]|F[1259]|Shift|Space|Esc|Tab|Enter|[ADEFCBVGHLMNPQRTWXSZ])(?![a-zA-Z0-9])")


func _initialize() -> void:
    _check_all.call_deferred()


func expect(ok: bool, description: String) -> void:
    checked += 1
    if not ok:
        failures += 1
        printerr("FAIL ", description)


func fields(copy: String) -> Array:
    return placeholder.search_all(copy).map(func(m: RegExMatch): return m.get_string())


func preserves_keys(source: String, copy: String) -> bool:
    var items := key.search_all(copy).map(func(m: RegExMatch): return m.get_string())
    for command in key.search_all(source):
        if not items.has(command.get_string()):
            return false
        items.erase(command.get_string())
    return true


func _catalogs() -> void:
    var statements := {}
    var ids := {}
    for catalog in [Lexicon.STORY,Lexicon.UI,Lexicon.FRAGMENTS,Lexicon.DIALS,Lexicon.MARKS]:
        for id: String in catalog.lines:
            var item: PackedStringArray = catalog.lines[id]
            expect(not id.is_empty() and not ids.has(id), "Unique ID " + id)
            ids[id] = item
            if item.size() != 2 or item[0].is_empty() or item[1].is_empty():
                expect(false,"Missing text " + id)
                continue
            expect(not hangul.search(item[1]),"Korean in English text " + id)
            expect(fields(item[0])==fields(item[1]),"Substitution order " + id)
            if key.search(item[0]):
                expect(preserves_keys(item[0],item[1]), "Key sequence " + id)
            if catalog in [Lexicon.DIALS,Lexicon.MARKS]:
                continue
            expect(statements.get(item[0],item[1])==item[1],"Conflicting text " + id)
            statements[item[0]] = item[1]
            expect(tr(item[0])==item[1],"Runtime text " + id)
    expect(statements.size()>4800,"Complete game dictionary")
    # The hint, spoken name and actual purchase must point to the same feature.
    var mentions := {
        "단서 조합과 탐지":["ui.book.017"],
        "검열 역전":["ui.campaign.011","Canal.restored.1"],
        "검수 작업대":["ui.game.020","First.hints.3"],
        "설계자 일지":["ui.catalog.008","Station.diary.0","Foundry.diary.0","Greenhouse.diary.0"],
        "설계자":["Memo.0","Memo.1","Roof5.diary.1"],
        "실루엣 복구":["First.first_desk.1"],
        "기본 기동 복원":["First.first_desk.1"],
        "작업대":["First.first_desk.2"],
        "송장":["First.invoice.0","Case0.ink.result.2","Foundry.clues.0.0","Case4.edit.hint.0"],
        "유리 온실":["Foundry.quiet_journal.0","Case2.cart.result.1","Case4.paper.result.0",
            "Letter1.ending.3","Letter1.ending.4","Investigation3.b.0","Investigation3.tips.1"],
        "상자":["Case3.flower.opening.2","Case3.flower.result.0","Case3.flower.result.3",
            "Greenhouse.after_link","ui.garden.134","ui.garden.146"],
        "공중 인쇄소":["Greenhouse.solved.4","Case3.flower.result.2"],
        "태양 편집기":["Press.journal_detail.0","Press.journal_known.0","Tower.intro.0"],
        "수조":["Investigation1.start.1","Investigation1.cards.1","Investigation1.tips.1"],
        "배경":["Backup.lockgate.hints.1"],
        "기억 말소":["Tower.notes.1","Case6.order.follow_up.0"],
        "신원 미상":["ui.imprint.020","Investigation4.edited.0","ui.imprint.003"],
        "부고":["Investigation5.edited.2"],
        "모자":["Investigation5.original.3","Investigation5.edited.3"],
        "배달부":["Press.solved.0","Case4.roller.result.0","Investigation4.edited.0","Investigation4.original.0"],
        "모두 동의":["Investigation8.c.0","Investigation8.why.0","Investigation8.findings.2",
            "Crossing4.caption.1","Tower.interview.0","ui.tower.065"]
    }
    for term: String in mentions:
        for id: String in mentions[term]:
            var copy: String = ids[id][1]
            expect(tr(term).to_lower() in copy.to_lower(), "Shared term " + id)
    for item in ["ui.catalog.031", "ui.catalog.001"]:
        expect(ids[item][0] in ids["First.first_desk.1"][0], "Opening offer matches Korean button " + item)
    for id in ["Case4.roller.opening.1","Case4.roller.opening.2","Case4.roller.opening.3"]:
        for term in ["배달부","신원 미상","생존","수로로 탈출"]:
            expect(term not in ids[id][0] and tr(term).to_lower() not in ids[id][1].to_lower(),
                    "Read the press proof before Otto names the wording "+id)
    expect(tr("모|두|동|의").replace("|","")==tr("모두 동의").replace(" ","").to_upper(),"four seals")
    # These lines quote the three pieces of movable type the player just set.
    # Normal narration can still call the same person a courier.
    for word in ["배달부","생존","수로로 탈출"]:
        var printed := tr(word)
        for id in ["Case4.roller.result.0", "Press.solved.0", "ui.machines.017"]:
            expect(printed in ids[id][1], "Quoted type %s in %s" % [word, id])
    expect("empty capsule" in ids["Backup.wharf.observations.0"][1],
        "the wharf observation identifies which object triggered the trap")
    for index in 7:
        var header := "[Architect's Memo #%d]" % (index + 1)
        expect(ids["Memo.%d" % index][1].begins_with(header), "consistent memo header " + header)
    expect("until today" in ids["AfterStreet.2"][1], "Greta does smile after the last delivery")
    for source in WINDOWS:
        var small := tr(source,&"dial")
        expect(small!=tr(source) and not hangul.search(small), "Short plate " + source)
        expect(FontBody.get_string_size(small,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x<=WINDOWS[source],
                "Dial width " + small)


# These words are drawn directly on the blueprint, outside the Label tree.
func _press_windows(english: bool) -> void:
    var drawer := preload("res://reconstruction/view/Drawer.tscn").instantiate()
    var plot := drawer.get_node("Chart")
    var proof: Dictionary = Kit.instrument(4,2).chart()
    for i in proof.changes.size():
        for strip in [proof.cells,proof.target]:
            var label := tr(strip[i*2], &"dial")
            var width := FontBody.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
            expect(not label.is_empty() and width <= plot.proof_cell_width-4 and
                    (not english or not hangul.search(label)), "Proof window " + label)
    var correction: Dictionary=Kit.instrument(5,1).chart()
    for strip in [correction.voice,correction["print"]]:
        for source in strip:
            var label := tr(source,&"dial")
            expect(label==tr(source) and (not english or not hangul.search(label)),
                    "Correction matches manuscript at full size " + source)
    for source in preload("res://reconstruction/view/machines.gd").WIRE_EXITS:
        var label := tr(source, &"dial")
        var width := FontBody.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
        expect(not label.is_empty() and width <= plot.wire_label_width and
                (not english or not hangul.search(label)), "Wire exit " + label)
    drawer.free()


func _arguments() -> void:
    # A tempting wrong answer can differ from the later board claim, even
    # if both originally shared one translation. Check them independently.
    var reason := preload("res://casework/views/Reason.tscn").instantiate()
    for label in reason.find_children("*","Label",true,false):
        if hangul.search(label.text):
            expect(not hangul.search(tr(label.text)), "Reasoning sheet preview " + label.text)
    reason.free()
    for chapter in preload("res://casework/files.tres").files:
        for page in chapter.pages:
            var statements := [page.disputed, page.finding, page.brief, page.title, page.exhibit, page.approach,
                    chapter.title,chapter.title_before]
            statements.append_array(Array(page.captions))
            for part in [page,page.follow_up]:
                if part:
                    statements.append_array([part.question,part.observation,part.consistent,
                            part.alternative,part.contradiction])
                    statements.append_array(Array(part.objections))
            for line in statements:
                if hangul.search(line):
                    expect(not hangul.search(tr(line)),page.id+" reading "+line)


func _film_and_stamp_captions() -> void:
    var action := tr("A / D  한 장씩    W / S  속도    F  시쇄    R  정지    E  검증    X  실행 취소    H  도움    Esc  뒤로")
    expect(not hangul.search(action) and "Undo" in action and "Proof" in action and "Step" in action,
            "the brake and undo shortcuts stay distinct from settings reset")
    var match_keys := tr("A / D  장면 선택    W / S  줄 이동    F  핀    R  재생    E  검증    X  실행 취소    H  도움    Esc  뒤로")
    expect("Pin" in match_keys and "Row" in match_keys and not hangul.search(match_keys),"pin a frame or slip entry")
    # The same headline can appear on a strip, in a rubbing and on the type selector.
    var pen := preload("res://interface/press/tag.tres")
    for chapter in preload("res://casework/files.tres").files:
        for page in chapter.pages:
            for sample in page.samples:
                if sample.kind == "film":
                    # The first two strings identify the tracks at the left of the film.
                    for i in range(2,sample.labels.size()):
                        var caption := tr(sample.labels[i], &"dial")
                        var rows := FilmTray.film_lines(caption,FontBody)
                        expect(not hangul.search(caption) and rows.size() <= 2 and " ".join(rows) == caption,
                                "Complete film caption " + caption)
                        for row in rows:
                            var width := FontBody.get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
                            expect(width <= FilmTray.FILM_WIDTH, "Film cell width " + row)
                elif sample.kind == "stamp":
                    for source in sample.labels:
                        var word := tr(source, &"dial")
                        expect(not hangul.search(word)
                                and pen.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x <= 108
                                and FontBody.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x <= 110,
                                "Rubbing and imprint " + word)
    expect(tr("사고사",&"dial").to_lower() == tr("사고사").to_lower(), "Keep the fatal accident on film")
    expect("Accident" in tr("배달부  사고사") and "Accident" in tr("[             ]  사고사"),
            "False accident report stays on the first headline")


func _marked() -> void:
    var type_slug := tr("배달부").to_lower()
    for id in ["Press.solved.0","Case4.roller.result.0","Investigation4.original.0","Investigation4.edited.0","Crossing3.route_b.1"]:
        expect(type_slug in Lexicon.STORY.lines[id][1].to_lower(),"Printed type matches the quoted word "+id)
    var address := tr("유리 온실")
    for id in ["Errand0.notes.1","Errand0.replies.1.0","Errand1.notes.3","Errand1.found.1.0","Errand1.solved.0"]:
        expect(address in Lexicon.STORY.lines[id][1],"Station clue matches the tram map "+id)
    expect(address in tr("온실에서 쓰는 종이다"),"Paper stock matches the district")
    expect(tr("검수 작업대") in Lexicon.STORY.lines["First.hints.3"][1],"Point to the bench named in the street")
    expect(tr("◆ 이번 사건") == "◆ This case" and tr("◇ 오토의 관심") == "◇ Otto's pick",
            "Workshop badges survive a language switch")
    expect(tr("◇ 원본 선화 완성") == "◇ Full Line Art", "Workshop choices translate with badges")
    for n in 4:
        var leo: PackedStringArray=Lexicon.STORY.lines["Press.talk.%d"%n]
        expect("세 군데" not in leo[0] and "신원 미상" not in leo[0] and "three spots" not in leo[1].to_lower() and "unidentified" not in leo[1].to_lower(), "Let the player locate the edits")
    var body := RichTextLabel.new()
    body.bbcode_enabled = true
    for i in WITNESSES.size():
        var item: PackedStringArray = Lexicon.STORY.lines[WITNESSES[i]]
        var phrase: String = Survey.NEEDLES[i]
        var copy := tr(item[0].replace(phrase,"[color=#a3301a][b]"+phrase+"[/b][/color]"))
        expect("[b]" in copy and not hangul.search(copy),"Highlighted testimony " + WITNESSES[i])
        body.text = copy
        expect(body.get_parsed_text()==item[1],"Testimony intact " + WITNESSES[i])
    body.free()


func _field_prompts() -> void:
    var instructions := [
        "단서 가방 미복원    ·    " + Lexicon.STORY.lines["First.hints.4"][0],
        "단서 가방 미복원    ·    D   검수 작업대    ·    다음 조사에 필요한 기능   기본 기동 복원",
        "구역 전역   ·   부엉이 급송    우표 +2     XP +18",
        "균열 자동 회수   ·   우표 +1     XP +6   ·   의뢰 도장 1/2  다음은 제보",
        "황금 균열 자동 회수  주홍 파편 +2   ·   우표 +4     XP +6",
        "제보 반박   ·   합계  우표 +9     XP +42     ·     업적 달성  노미스 추리   ·   의뢰 완료",
        "중앙역   ·   부엉이 급송    우표 +1     XP +18",
        "피격과 추락 없이 완료하면 추가 보상    ·    반사 시간 +15%",
        "남은 기능 복원   ·   기본 기동 복원", "검토할 물증    ·    기본 기동 복원",
        "우체국 하역 골목    ·    관측 이어가기", "우체국 하역 골목   ·   균열 재생"
    ]
    var growth := preload("res://growth/Growth.tscn").instantiate()
    var timer: Label = growth.get_node("Overlay/Clock/Route")
    for direction in ["왼쪽","오른쪽","왼쪽 위","오른쪽 위"]:
        for rank in [tr("S등급 %.1f초 남음") % 13.9, tr("일반 완료 가능")]:
            for recipient in growth.mail_to:
                var mail := tr("%s · %.1f초 · %s %d m · %s · 고리 %d/3") % [tr(recipient),24.9,tr(direction),156,rank,3]
                instructions.append(mail)
                var width := timer.get_theme_font("font").get_string_size(mail,HORIZONTAL_ALIGNMENT_LEFT,-1,timer.get_theme_font_size("font_size")).x
                expect(width <= timer.size.x, "Delivery timer fits the slip " + mail)
    growth.free()
    for medium in ["도트","선화"]:
        var midair := tr("T   공중에서 %s로 바꿔 다음 발판을 연다." % medium)
        expect(midair.begins_with("T ") and tr(medium) in midair and not hangul.search(midair),
                "Midair ledge guide " + midair)
        var result := tr("T   %s로 바꿔 다음 발판을 연다." % medium)
        expect(result.begins_with("T ") and tr(medium) in result and not hangul.search(result),
                "Rooftop guide " + result)
    var story := preload("res://city/story/Story.tscn").instantiate()
    for episode in story.get_children():
        var place := tr("%s의 증언" % episode.speaker)
        expect(place == tr(episode.speaker) + "'s Testimony" and not hangul.search(place),
                "Location for an unasked witness " + place)
    story.free()
    var digits := RegEx.create_from_string("[0-9]+")
    var number := func(m: RegExMatch): return m.get_string()
    for source: String in instructions:
        var copy := tr(source)
        expect(not hangul.search(copy) and not copy.is_empty(), "Field notice " + source)
        expect(digits.search_all(copy).map(number) == digits.search_all(source).map(number),
                "Notice retained quantities " + source)


func _wrong_turns() -> void:
    # A perfect playthrough never asks the instruments how a wrong answer
    # failed. Submit each intermediate state on a copy, including late steps.
    var seen := {}
    for district in 9:
        for section in 3:
            var instrument = Kit.instrument(district,section)
            for input in Actions.route(district,section):
                var attempt = Kit.instrument(district,section,instrument.snapshot())
                attempt.input(KEY_E)
                var reason: String = attempt.indication()
                if reason and not seen.has(reason):
                    var localized := tr(reason)
                    expect(not hangul.search(localized) and not localized.is_empty(),
                            "Device feedback " + reason)
                    seen[reason] = true
                instrument.input(input)
    for source in ["골목","중앙역","주조소","온실"]:
        var plate := tr("%s 기록의 절단면이 열두 시에서 벗어났다. 이 판부터 안쪽으로 맞춘다." % source)
        expect(tr(source) in plate and not hangul.search(plate), "Named plate " + plate)
    for count in [0,1,2,11,21]:
        var beat := tr("%d박 전" % count)
        expect(beat == str(count) + (" beat ago" if count == 1 else " beats ago"), "Beat count " + beat)
        var slide := tr("사본을 왼쪽으로 %d칸 민다." % count)
        expect(slide.ends_with(str(count) + (" slot." if count == 1 else " slots.")), "Move count " + slide)
        var turns := tr("사본의 접힌 귀가 오른쪽 위로 가도록 %d번 돌린다." % count)
        expect(str(count) + (" time " if count == 1 else " times ") in turns, "Rotation count " + turns)


func _overlay_hints() -> void:
    # Labels are title case. The same directions read as adverbs inside a hint.
    var spread := preload("res://casework/views/spread.gd").new()
    var bench := preload("res://casework/models/bench.gd").new()
    var page: Resource = preload("res://casework/files.tres").page("punch")
    bench.configure(page,0,true,page.route_for(0))
    for i in 4:
        var direction := tr(["왼쪽","오른쪽","위","아래"][i])
        expect(direction == ["Left","Right","Up","Down"][i], "Control direction " + direction)
        for layer in 2:
            bench.plate = layer
            for distance in range(1,5):
                bench.values = bench.reference.duplicate()
                var axis := 0 if i < 2 else 1
                bench.values[layer*3 + axis] += distance if i%2 == 0 else -distance
                var clue := tr(spread._nudge(bench))
                expect(clue == "Slide the copy %s by %d %s." % [direction.to_lower(),distance,
                        "slot" if distance == 1 else "slots"], "Overlay hint " + clue)
    spread.free()


func _ink_width(label: Label) -> float:
    return label.get_theme_font("font").get_string_size(label.tr(label.text),
            HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x


func _typesetter() -> void:
    var machine := preload("res://city/machines/Machines.tscn").instantiate()
    root.add_child(machine)
    var press := machine.get_node("Console/Press")
    var extra: Label = press.get_node("Sheet/Extra")
    var divider: Control = press.get_node("Sheet/Hairline")
    var ink_end := extra.get_rect().get_center().x + _ink_width(extra) * 0.5
    expect(ink_end <= divider.position.x - 10, "Extra clears the newspaper rule")
    # One line in Otto's speech bubble. A second line falls off its lower edge.
    for id in ["board","scale","load","type2"]:
        var device = machine.get_node("Programs/"+id)
        for copy in [device.clue,device.correction,device.result,device.reveal]+Array(device.replies):
            machine.feedback.text = copy
            expect(_ink_width(machine.feedback) <= machine.feedback.size.x, "Bubble holds " + tr(copy))
    var row = machine.get_node("Programs/type2")
    for i in 3:
        var slug: Label = press.get_node("Chase/Bed/Block%d/Proof" % i)
        slug.write(row.options[i])
        expect(_ink_width(slug) <= slug.size.x, "Type fits its slug " + tr(row.options[i]))
    machine.free()


func _docket_notes() -> void:
    var plate := preload("res://city/story/negative/lockgate.tscn").instantiate()
    var docket := plate.get_node("Docket")
    plate.remove_child(docket)
    plate.free()
    root.add_child(docket)
    var exposure := preload("res://city/story/negative/exposure.gd").new()
    exposure.sheet = 2
    exposure.voices = 7
    exposure.aids = 1 << exposure.Aid.GLOSS
    docket.apply(exposure)
    for i in 3:
        var name_card: Label = docket.get_node("Names/Name%d" % i)
        var note: Label = docket.get_node("Gloss/Witness%d" % i)
        var size := note.get_theme_font_size("font_size")
        var width := note.get_theme_font("font").get_string_size(
                note.tr(note.text), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
        var name_bottom := name_card.get_rect().get_center().y + name_card.get_line_height() * 0.5
        var top := note.get_rect().get_center().y - note.get_line_height() * 0.5
        expect(note.is_visible_in_tree() and size >= 20 and width <= minf(note.size.x, 187),
                "Legible invoice note %d" % i)
        expect(top >= name_bottom + 2 and top + note.get_line_height() <= 201 + 84 * i,
                "Note clears the name and dashed rule %d" % i)
    docket.free()


func _witness_cards() -> void:
    # Use the actual card and fonts without starting a survey or moving its camera.
    var survey := preload("res://reconstruction/survey/Pane.tscn").instantiate()
    var panel: Panel = survey.get_node("Words")
    panel.get_parent().remove_child(panel)
    survey.free()
    root.add_child(panel)
    var story := preload("res://city/story/Story.tscn").instantiate()
    var claim: RichTextLabel = panel.get_node("Claim")
    var evidence: Label = panel.get_node("Evidence")
    var original: Label = panel.get_node("Original")
    original.show()
    evidence.show()
    for i in story.get_child_count():
        var chapter = story.get_child(i)
        var phrase: String = Survey.NEEDLES[i]
        evidence.text = Survey.FILES.page(Survey.PROOFS[i]).finding
        original.text = "원문    " + chapter.clues[0].get_slice("\n",0).get_slice("|",1)
        for line in chapter.talk.split("\n",false):
            if line.get_slice("|",0).trim_prefix("!").get_slice("@",0) != chapter.speaker:
                continue
            var words: String = line.get_slice("|",1)
            claim.text = words.replace(phrase,"[color=#a3301a][b]"+phrase+"[/b][/color]")
            expect(claim.get_parsed_text() == tr(words), "Verbatim observation " + words)
            expect(claim.get_content_height() <= claim.size.y and
                    claim.get_rect().end.y <= evidence.position.y, "Witness fits " + words)
        expect(evidence.get_rect().end.y <= original.position.y and
                original.get_rect().end.y <= panel.size.y, "Evidence and citation separated " + str(i))
    story.free()
    panel.free()


func _check_note(note: Label, speech: String) -> void:
    var speaker := speech.get_slice("|",0).get_slice("@",0)
    var expected := tr(speaker) + " · " + tr(speech.get_slice("|",1))
    expect(note.text.replace("\n"," ") == expected, "Printed dialogue " + expected)
    var rows := note.get_line_count()
    var height := rows * note.get_line_height() + (rows - 1) * note.get_theme_constant("line_spacing")
    expect(rows <= 2 and height <= note.size.y, "Note height " + expected)
    for line in note.text.split("\n"):
        var width := note.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT,
                -1, note.get_theme_font_size("font_size")).x
        expect(width <= note.size.x,"Note width " + line)


func _printed_pages(prefs: Preferences) -> void:
    # The tower and receipts are optional. Check both sides regardless of the
    # random draw, including an already open note after a language change.
    var growth := preload("res://growth/Growth.tscn").instantiate()
    var press = growth.press
    var overlay := growth.get_node("Overlay")
    growth.remove_child(press)
    growth.remove_child(overlay)
    growth.free()
    root.add_child(press)
    root.add_child(overlay)
    var receipt = overlay.get_node("Receipt")
    var clock: Panel = overlay.get_node("Clock")
    var route: Label = clock.get_node("Route")
    var template: String = Lexicon.UI.lines["ui.runtime.007"][0]
    for round_index in 3:
        prefs.change("locale",1 - round_index % 2,false)
        for side in 2:
            var card: Control = press.picks.get_node("Side%d" % side)
            var note: Label = card.get_node("Remark")
            if round_index > 0:
                _check_note(note,press.Data.remarks[-1])
            for i in press.Data.remarks.size():
                press._offer(card,i)
                _check_note(note,press.Data.remarks[i])
                expect(note.get_rect().end.y < card.get_node("Accent").position.y,
                        "Selected type underline clears both lines")
        for grade in [true,false]:
            receipt._banter(grade)
            var remarks: String = press.Data.perfect if grade else press.Data.normal
            _check_note(receipt.get_node("Owl"),remarks.get_slice("\n",0))
            _check_note(receipt.get_node("Detective"),remarks.get_slice("\n",1))
        for direction in ["왼쪽","오른쪽","왼쪽 위","오른쪽 위"]:
            route.text = template % [22.2,direction,898,23]
            var copy := tr(route.text)
            var width := route.get_theme_font("font").get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,
                    -1,route.get_theme_font_size("font_size")).x
            expect(width <= route.size.x and route.get_rect().end.x < clock.size.x,"Clock fits " + copy)
    press.free()
    overlay.free()


func _save_cards() -> void:
    var card := preload("res://interface/front/Entry.tscn").instantiate()
    root.add_child(card)
    var label: Label = card.get_node("Progress")
    var room := label.size.x
    var digits := RegEx.create_from_string("[0-9]+")
    var values := func(m: RegExMatch): return m.get_string()
    for progress in ["첫 의뢰   ·   검열 전","검열 후   ·   복원  0 / 33",
            "게임 Lv. 12     복원  32 / 33","게임 Lv. 15     복원  33 / 33"]:
        for backup in [false,true]:
            label.write("%s   ·   백업" % progress if backup else progress)
            var copy := label.tr(label.text)
            expect(not hangul.search(copy) and copy.ends_with("Backup") == backup, "Save status " + copy)
            expect(digits.search_all(copy).map(values) == digits.search_all(progress).map(values),
                    "Game level and restore count " + copy)
            var width := label.get_theme_font("font").get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,
                    -1,label.get_theme_font_size("font_size")).x
            expect(width <= room - 8 and label.size.x == room,"Save card edges " + copy)
    card.free()


func _check_all() -> void:
    var location := "user://locale_%s_%s" % [OS.get_process_id(),Time.get_ticks_usec()]
    if DirAccess.make_dir_absolute(location) != OK:
        quit(1)
        return
    var prefs := Preferences.new()
    prefs.storage = location.path_join("options.json")
    prefs.use_window = false
    prefs.system_language = "ko_KR"
    root.add_child(prefs)
    var label := Label.new()
    label.size = Vector2(220,250)
    root.add_child(label)
    var source := "모자·캡슐·배수구에서 E를 길게 눌러 A/D로 고른 뒤 E를 떼어 맞춘다."
    label.text = Paragraph.balance(label,source)
    var original := label.text
    var seal := preload("res://interface/seal.tscn").instantiate()
    root.add_child(seal)
    var mark: Label = seal.get_node("Mark")
    var original_size := mark.get_theme_font_size("font_size")
    var letter := preload("res://case/post/Writ.tscn").instantiate()
    root.add_child(letter)
    var recipient: Label = letter.get_node("Addressee")
    var original_recipient := recipient.get_theme_font_size("font_size")
    var address_box := recipient.get_rect()
    _press_windows(false)
    prefs.change("locale",1,false)
    _press_windows(true)
    var mark_font := mark.get_theme_font("font")
    var mark_size := mark.get_theme_font_size("font_size")
    var mark_width := mark_font.get_string_size(mark.tr(mark.text),
            HORIZONTAL_ALIGNMENT_LEFT, -1, mark_size).x
    # A descending search used to keep every atlas from 99 down to 54.
    # Check the actual face, independent of renderer memory counters.
    var intermediate := 0
    var server := TextServerManager.get_primary_interface()
    for size in server.font_get_size_cache_list(mark_font.get_rids()[0]):
        if mark_size < size.x and size.x < original_size:
            intermediate += 1
    expect(intermediate <= 4, "Stamp avoids caching unused intermediate font sizes")
    expect(mark_size == original_size or mark_font.get_string_size(mark.tr(mark.text),
            HORIZONTAL_ALIGNMENT_LEFT, -1, mark_size + 1).x > mark.size.x - 8.0,
            "Stamp still uses the largest size that fits")
    expect(mark.tr(mark.text) == "CENSORED" and mark_width <= mark.size.x - 8.0 and
            mark.position.x >= 78 and mark.get_rect().end.x <= 324,"Stamp clears both stars")
    var recipient_width := recipient.get_theme_font("font").get_string_size(recipient.tr(recipient.text),
            HORIZONTAL_ALIGNMENT_LEFT,-1,recipient.get_theme_font_size("font_size")).x
    expect(recipient.get_rect() == address_box and recipient_width <= 387 and
            recipient.position.x + recipient_width < 511, "Address clears the diamonds on the envelope")
    _catalogs()
    _marked()
    _save_cards()
    _typesetter()
    _arguments()
    _film_and_stamp_captions()
    _field_prompts()
    _printed_pages(prefs)
    _wrong_turns()
    _overlay_hints()
    _witness_cards()
    _docket_notes()
    prefs.language.trace = true
    expect(label.text.replace("\n"," ")==tr(source),"Open page reflowed")
    expect(tr("1장")=="1 Stamp" and tr("11장")=="11 Stamps","Stamp counter")
    expect(tr("Esc  보관")=="Esc  Close" and tr("보관")=="Store","File away the book or store an item")
    # The manual and shared actions are translated together, then separated
    # into individual labels when the player changes input devices.
    var lab_actions := "    E  검증    X  되돌리기    H  도움    Esc  뒤로"
    expect(tr("뒤로") == "Back", "Lab return caption after rebinding")
    var watch_commands := tr("W / S  항목    A / D  선택    F  앞뒤 보기" + lab_actions, &"commands")
    expect(not hangul.search(watch_commands) and "Flip" in watch_commands and "Row" in watch_commands, watch_commands)
    for keys in preload("res://casework/manual.tres").keys:
        var lab := tr(keys + lab_actions, &"commands")
        expect(not hangul.search(lab) and lab.ends_with("Esc  Back"), lab)
    for tasks in ["균열 + 제보", "완료 배달 + 균열", "역전 + 완료 배달"]:
        var display := tr("%s    ·    우표 2장과 25 XP" % tasks)
        expect(not hangul.search(display) and "25 XP" in display, display)
    var command := tr(source,&"commands")
    prefs.rebind(KEY_E,KEY_K)
    expect(" K" in tr(source) and " K" in label.text,"Rebound inspect key")
    expect(tr(source,&"commands")==command,"Illustrated controls retain logical keys")
    Bindings.using_pad = true
    prefs.keycaps_changed.emit()
    expect(" X" in tr(source) and " X" in label.text,"Controller inspect key")
    expect(tr("배달 S")=="Delivery S" and tr("배달 A")=="Delivery A","Delivery grades")
    var delivery := tr("배달 %.1f초 남음   ·   %s %d m   ·   %s") % [14.9,tr("왼쪽 위"),7,tr("S등급 %.1f초 남음") % 7.9]
    expect("S-Rank" in delivery and "↓" not in delivery, "Grade is not a controller direction " + delivery)
    expect(tr("T   선화로 바꿔 다음 발판을 연다.").begins_with("RT "), "Controller ledge prompt")
    Bindings.using_pad = false
    prefs.reset_keys()
    prefs.change("locale",0,false)
    _witness_cards()
    _docket_notes()
    expect(label.text==original and tr(source)==source,"Back to the Korean page")
    expect(mark.tr(mark.text) == "검 열" and mark.get_theme_font_size("font_size") == original_size,
            "Korean stamp returns to its authored size")
    expect(recipient.get_theme_font_size("font_size") == original_recipient and
            recipient.get_rect() == address_box, "Korean letter restores its original typesetting")
    letter.free()
    seal.free()
    prefs.rebind(KEY_A,KEY_D)
    expect("D/A" in label.text and not label.can_auto_translate(),"Swapped controls only applied once")
    var goal := "N   수사 수첩    ·    두고 간 꽃"
    label.text = Paragraph.balance(label,goal)
    Bindings.using_pad = true
    prefs.keycaps_changed.emit()
    expect(label.text.begins_with("L3 "),"Controller log key in Korean")
    prefs.language.missing.clear()
    prefs.change("locale",1,false)
    expect(label.text.begins_with("L3 Case Log") and not hangul.search(label.text),"Controller log key in English")
    expect(prefs.language.missing.is_empty(),"No stale controller prompt passed through translation")
    label.free()
    prefs.free()
    for file in DirAccess.get_files_at(location):
        DirAccess.remove_absolute(location.path_join(file))
    DirAccess.remove_absolute(location)
    print("Localization · %d checks, %d failures" % [checked,failures])
    quit(int(failures>0))
