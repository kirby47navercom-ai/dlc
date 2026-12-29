extends "res://tests/automation.gd"
## A completed reading stays skippable. Evidence that has not been read cannot be skipped.
var ink
var archive


func cue(ch: int, part: String, line: int, mark: String, shot := "") -> void:
    var text: String=city.story.get_child(ch).get(part)
    city._say(text)
    await frames(2)
    for i in line-1:
        await tap()
    check(ink.active==mark,"mark "+mark+" got "+ink.active)
    await frames(15)
    var body=city.hud.get_node("Screen/Talk/Body")
    check(body.get_content_height()<=body.size.y+2,"body "+mark)
    var english: bool = body.tr("해결") != "해결"
    if mark=="type":
        var altered := "same plate" if english else "같은 판"
        check("[u]"+altered+"[/u]" in body.text.replace("\n"," "),"ink overprint")
        var note: Label = ink.get_node("Annotation/Words")
        check(note.is_visible_in_tree() and altered in note.tr(note.text),"annotation recalls two editions without disclosing the edits")
        check(body.get_parsed_text().replace("\n"," ")==body.tr(city.hud._spoken),"overprint preserves testimony")
    if mark=="toby":
        check(("[u]newspaper" if english else "[u]신문사") in body.text,"unprompted defense")
    if shot:
        await snap("memory_"+shot)
    for i in 28:
        if city.mode!=city.Mode.TALK:
            break
        await tap()
    check(city.mode==city.Mode.FIELD and not ink.active,"finished "+part)


func test_lines() -> void:
    var talk: String=city.story.get_child(1).talk
    city._say(talk)
    await tap(KEY_SHIFT)
    check(city.mode==city.Mode.TALK and city.hud._line_number==1,"first read")
    for i in 2:
        await tap()
    check(not ink.active,"no signal before proof")
    await tap()
    await tap()
    check(city.mode==city.Mode.FIELD,"manual finish")
    city._say(talk)
    await tap(KEY_SHIFT)
    check(city.mode==city.Mode.TALK and not ink.may_skip(),"no watch")
    city._field()
    archive.prove("watch")
    archive.prove("pause")
    await cue(1,"talk",3,"pause","pause")
    city._say(talk)
    check(ink.may_skip(),"reread")
    await tap(KEY_SHIFT)
    check(city.mode==city.Mode.FIELD,"watch clears seen sequence")
    var extra: String=city.story.get_child(1).ask
    city._say(talk+"\n"+extra)
    await tap(KEY_SHIFT)
    check(city.mode==city.Mode.TALK and not ink.may_skip(),"changed dialogue")
    city._field()
    await cue(3,"talk",4,"pause")
    archive.prove("loop")
    await cue(3,"talk",4,"loop","loop")
    await cue(2,"talk",3,"")
    await cue(4,"talk",4,"")
    archive.prove("type")
    await cue(4,"talk",3,"type","type")
    check(ink._highlight("신원\n미상","신원 미상").contains("[u]신원\n미상[/u]"),"line wrap keeps the whole phrase")
    archive.prove("toby")
    await cue(5,"talk",3,"toby","toby")
    archive.prove("ledger")
    await cue(6,"talk",1,"ledger","ledger")
    archive.prove("diary")
    await cue(6,"journal",2,"diary","copy")
    var restored:=Growth.new()
    check(restored.restore(JSON.parse_string(JSON.stringify(city.state.snapshot()))),"reload reading states")
    ink.bind(restored,talk)
    check(ink.may_skip(),"reread survives")
    var former:=RegEx.new()
    former.compile("마르코@[1-3](>[1-3]/[0-9]+)?[|]")
    ink.bind(restored,former.sub(talk,"마르코|",true))
    check(ink.may_skip(),"old dialogue survives cue changes")
    ink.bind(restored,talk+"\n"+extra)
    check(not ink.may_skip(),"unfinished book is not read")
    ink.reset()


func check_mass(lines: String, restored: bool, capture := false) -> void:
    var body:RichTextLabel=city.hud.get_node("Screen/Talk/Body")
    var found:=false
    city._say(lines)
    for i in lines.get_slice_count("\n"):
        if i>0:
            await tap()
        var spoken:=lines.get_slice("\n",i).get_slice("|",1)
        check(city.mode==city.Mode.TALK and city.hud._spoken==spoken,"foundry dialogue order")
        var has_weight:="8kg" in spoken
        check(("[u]8kg[/u]" in body.text)==(restored and has_weight),"scale only marks recovered measurements")
        if has_weight:
            await frames(16)
            check(body.get_parsed_text().replace("\n"," ")==body.tr(spoken),"weight remains readable")
            check(body.get_content_height()<=body.size.y+2,"scale label fits")
            if capture and not found:
                await snap("memory_mass")
            found=true
    check(found,"foundry measurement is present")
    city._field()


func clock_readings() -> void:
    var pages=city.growth.dossier.FILES
    var body:RichTextLabel=city.hud.get_node("Screen/Talk/Body")
    city._say(pages.page("watch").result)
    await frames(16)
    var english := body.tr("해결") != "해결"
    check(("[u]10:20[/u]" if english else "[u]10시 20분[/u]") in body.text,"recovered clock marks the exact time")
    check(body.get_parsed_text().replace("\n"," ")==body.tr(city.hud._spoken),"watch testimony")
    city._field()
    # The watch only dates the impact. Comparing it with the timetable gives
    # the two boundaries of the missing interval in the next reconstruction.
    city._say(pages.page("time").result)
    await frames(16)
    var arrival := "10:20" if english else "10시 20분"
    var departure := "10:30" if english else "10시 30분"
    var gap := "ten-minute" if english else "십 분"
    var marked := body.text.replace("\n"," ")
    for term in [arrival,departure,gap]:
        check("[u]"+term+"[/u]" in marked,"the missing interval "+term)
    check(body.get_parsed_text().replace("\n"," ")==body.tr(city.hud._spoken),"no changes to testimony")
    city._field()


func measurements() -> void:
    var pages=city.growth.dossier.FILES
    await clock_readings()
    var previous := TranslationServer.get_locale()
    var english := preload("res://interface/language/lexicon.gd").new()
    english.configure(true)
    TranslationServer.add_translation(english)
    TranslationServer.set_locale("en")
    await clock_readings()
    await cue(4,"talk",3,"type")
    await cue(5,"talk",3,"toby")
    TranslationServer.remove_translation(english)
    TranslationServer.set_locale(previous)
    var field: String=city.story.get_child(2).clues[0]
    var notebook: String=pages.page("lead").opening
    await check_mass(field,false)
    await check_mass(notebook,false)
    archive.prove("replace")
    await check_mass(field,true)
    await check_mass(notebook,true,true)


func test_scrub() -> void:
    city.record.flags["1:echo"]=true
    await tap(KEY_R)
    await frames(15)
    await tap(KEY_R)
    check(not city.film_paused and actor.can_move,"no rewind without proof")
    ink.bind(city.state,"")
    check(ink.read("", "10시 20분","10시 20분",null,false,false)=="10시 20분","no timestamps before restoration")
    ink.reset()
    archive.prove("time")
    await frames(47)
    await tap(KEY_R)
    var frozen: float=city.echo_left
    var trace: Vector2=city.get_node("Echo").position
    var at: Vector2=actor.position
    await frames(24)
    check(city.film_paused and not actor.can_move and frozen==city.echo_left,"pause")
    await tap(KEY_A)
    check(city.get_node("Echo").position.x<trace.x and city.echo_left>frozen,"back one frame")
    await snap("memory_scrub")
    await tap(KEY_D)
    check(city.get_node("Echo").position.distance_to(trace)<.1 and actor.position.distance_to(at)<1,"one step")
    for i in 40:
        await tap(KEY_D)
    check(city.echo_left>0.0 and city.get_node("Echo").visible,"hold last frame")
    await tap(KEY_ESCAPE)
    await frames(12)
    check(not city.film_paused and actor.can_move and not city.get_node("Echo").visible,"resume")
    await tap(KEY_R)
    await tap(KEY_R)
    await tap(KEY_TAB)
    check(city.mode==city.Mode.BOOK and not city.film_paused,"book unfreezes")
    await tap(KEY_ESCAPE)
    check(actor.can_move,"field again")
    await tap(KEY_R)
    await tap(KEY_Q)
    check(actor.can_move and city.thermal and city.echo_left==0.0,"thermal clears paused film")
    await tap(KEY_Q)


func test_machine() -> void:
    var panel=city.machines
    var toggle=panel.get_node("Console/Instructions/Fast")
    city._mode(city.Mode.MACHINE)
    panel.open_device("type2")
    await tap(KEY_SHIFT)
    check(not toggle.visible and not panel._fast,"first press untouched")
    # Keep the machine local to this test. No press devices are mounted at the station.
    panel.finished.disconnect(city._finish_machine)
    for step in [KEY_S,KEY_S,KEY_A,KEY_A,KEY_S,KEY_E]: await tap(step)
    await frames(84)
    check(not panel.visible and city.state.runs.has("seen_Press"),"seen press")
    panel.open_device("type2")
    await tap(KEY_SHIFT)
    await frames(18)
    check(toggle.visible and panel._fast,"shared press movement")
    await snap("memory_fast")
    for step in [KEY_S,KEY_S,KEY_A,KEY_A,KEY_S,KEY_E]: await tap(step)
    await frames(22)
    check(not panel.visible,"accelerated replay")
    panel.finished.connect(city._finish_machine)
    city._field()


func play() -> void:
    file="user://remember_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
    await station()
    city.state.unlock_old(["UI_GUIDE","GFX_01","GFX_02","GFX_03","UI_BOARD","SYS_INTER","SYS_THERM","SYS_ECHO"])
    city.apply_growth()
    city.growth.refresh()
    ink=city.hud.imprint
    archive=city.state.research
    await test_lines()
    await test_scrub()
    await measurements()
    await test_machine()
    await unload()
    await drain_audio()
    print("Memory · watch, rewind, six testimony marks and press · %d failures" % failures)
    quit(int(failures>0))
