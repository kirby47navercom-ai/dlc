extends "res://tests/early_exit.gd"
## Walk past the witness in the playable street. No question, reward or route is mandatory.


var language := 0


func picture(tag: String) -> void:
    var aside = city.growth.asides
    if aside.slip.visible:
        var english: bool = RegEx.create_from_string("[가-힣]").search(aside.words.tr(aside.words.text)) == null
        check(english == (language==1), "language of " + tag)
        check(aside.slip.position.x>=25 and aside.slip.get_rect().end.x<=1580, "print inside the window " + tag)
    await snap("streetbeat_%d_%s" % [language, tag])


func place_actor(x: float, y: float) -> void:
    actor.position = Vector2(x, y)
    actor.velocity = Vector2.ZERO
    actor.arrive()
    actor.get_node("Follow").reset_smoothing()
    await frames(12)


func pass_witness(district: int, tag: String, speaker: String, item: String) -> void:
    await city.travel(district)
    await frames(20)
    await read_out(tag)
    var show = city.growth.asides
    var witness: Node2D = city.points.get_node("NPC")
    var spot: float = witness.get_node("Icon").global_position.x
    var floor_y: float = witness.global_position.y
    var facts: Dictionary = city.state.research.facts
    var papers: Dictionary = city.state.research.records
    city.state.research.sealed &= ~(1 << city.record.level)
    facts.erase(item)
    papers[item] = true
    check(show._passing_line().is_empty(), "do not explain a paper on the way back")
    papers.erase(item)
    var seen: String = "4:visited" if item == "punch" else "6:npc"
    city.record.flags.erase(seen)
    check(show._passing_line().is_empty(), "no obituary or claim before it is heard")
    city.record.flags[seen] = true
    check(show._passing_line()==tag, "the witness can respond to the current case")
    show._rest = 45
    await place_actor(spot - 220, floor_y)
    check(not show.slip.visible, "standing by a witness does not start a conversation")
    await place_actor(spot - 390, floor_y)
    var wallet := Vector2i(city.state.stamps, city.state.xp)
    key(KEY_D, true)
    for i in 70:
        if show.slip.visible:
            break
        await physics_frame
    var triggered: float = actor.position.x
    await frames(16)
    key(KEY_D, false)
    check(show._pending == tag and show.guest == speaker and show.face.texture == city.hud.FACES[speaker][1],
            "the passing witness has their own portrait " + tag)
    check(show.slip.visible and actor.position.x > triggered + 8.0 and actor.can_move, "the walk continues " + tag)
    check(city.mode == city.Mode.FIELD and not city.hud.talk.visible, "no forced question " + tag)
    await picture(tag)
    for i in 300:
        if show._line == 2:
            break
        await physics_frame
    await frames(14)
    check(show.slip.visible and show.guest.is_empty() and show._line == 2, "companion response " + tag)
    check(show.slip.position.x >= 0 and show.slip.get_rect().end.x < 1600, "answer inside the screen")
    await picture("reply_" + tag)
    await tap(KEY_N)
    await frames(26)
    check(city.growth.dossier.visible and not show.slip.visible, "notebook takes priority")
    await tap(KEY_N)
    await frames(24)
    show._rest = 45
    check(not show.available(tag) and wallet == Vector2i(city.state.stamps, city.state.xp),
            "the optional exchange cannot repeat or give stamps " + tag)


func early_scale() -> void:
    await fixture(2)
    city.record.flags.erase("2:b")
    city.state.research.facts.erase("replace")
    city.state.research.sealed &= ~(1 << 2)
    var scale: Node2D = city.points.get_node("scale")
    await place_actor(scale.position.x, scale.position.y)
    city.state.runs.try_SYS_THERM = 1
    city.growth._trial_due = true
    check(city.growth._suggest_trial() and city.growth._trial_target(city.growth._trial) == scale,
            "try the restored heat reader at the counterweight")
    check(city._book_goal() == city.goal(), "the notebook keeps the case goal while a tool waits for its first use")
    check(not scale.get_node("WarmWeight").visible, "weight stays cold until inspected")
    await tap(KEY_Q)
    check(scale.get_node("WarmWeight").is_visible_in_tree() and city.growth.trial_goal().is_empty()
            and not city.growth._suggest_trial(), "one heat cue, retired on use")
    check(not city.hud.notice.visible or not city.hud.notice.get_node("Line").text.ends_with(
            city.state.entry("SYS_THERM").trial_text), "the old Q prompt retires with the objective")
    await snap("weight_%d" % language)
    await tap(KEY_Q)
    check(not scale.get_node("WarmWeight").visible, "return to the ordinary pan")
    var wallet := Vector2i(city.state.stamps, city.state.xp)
    await tap()
    check(city.mode==city.Mode.MACHINE and city.machines._trial,"open the actual scale before research")
    await tap()
    await frames(26)
    check(city.machines.get_node("Console/Scale/Balance").progress > .55,"8kg tips the pan")
    await tap()
    await frames(16)
    check(city.growth.asides._pending=="scale_check" and city.mode==city.Mode.FIELD and actor.can_move, "early inspection")
    check(scale.get_node("Icon").frame > 0, "the pan shifts")
    await picture("balance")
    await frames(58)
    check(scale.get_node("Icon").frame==0 and not city.has("scale") and wallet==Vector2i(city.state.stamps,city.state.xp),
            "the pan rests without giving away an answer")
    await unload()


func names() -> void:
    await fixture(5)
    for i in 4:
        city.record.mark("5:switch%d" % i)
    actor.position = city.points.get_node("Archive").position
    city._operate("Archive")
    var reward := Vector2i(city.state.stamps, city.state.xp)
    for k in 100:
        if city.hud.talk.visible:
            break
        await frames(2)
    await frames(46)
    check(city.music._reading_names and not city.hud.notice.visible and city.growth.get_node("Rifts").modulate.a == 0,
            "the family record has no receipt or rift markers")
    await picture("names")
    await read_out("names")
    check(not city.music._reading_names and city.growth.get_node("Rifts").modulate.a == 1.0,
            "the ordinary mix and markers return")
    check(city.hud.notice.visible and reward==Vector2i(city.state.stamps,city.state.xp),
            "display the receipt after reading, pay only once")
    await unload()


func play() -> void:
    var prefs = preload("res://interface/front/preferences.gd").new()
    prefs.storage = file + ".settings"
    prefs.use_window = false
    root.add_child(prefs)
    for locale in 2:
        language = locale
        prefs.change("locale", locale, false)
        await fixture(4)
        await pass_witness(1, "pass_news", "마르코", "punch")
        await unload()
        await fixture(6)
        city.state.research.sealed &= ~(1 << 6)
        city.state.research.facts.erase("consent")
        city.state.research.records.erase("consent")
        await city.travel(1)
        await read_out("station")
        check(city.points.get_node("NPC").position.x == city.lift_witness, "Marco waits on the way from the lift to the press")
        await pass_witness(1, "pass_station", "마르코", "consent")
        await pass_witness(3, "pass_garden", "클라라", "consent")
        await pass_witness(4, "pass_press", "레오", "consent")
        await unload()
        await early_scale()
        await names()
    prefs.queue_free()
    await drain_audio()
    print("Street beats · 4 passing witnesses, scale, family record · %d failures" % failures)
    quit(int(failures>0))
