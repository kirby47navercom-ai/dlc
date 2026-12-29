extends "res://tests/early_exit.gd"
## 교환 중 이탈, 양방향 접근, 예전 후일담 및 우체국·수로의 수신인 한 명.
var prefs := preload("res://interface/front/preferences.gd").new()
var hangul := RegEx.create_from_string("[가-힣]")


func street_end() -> void:
    await fixture(6)
    check(city.record.recipient_at(1) < 0, "no parcels during the investigation")
    city.record.mark("6:won")
    city.record.mark("square")
    await city.travel(0)
    await read_out("post office")
    city.state.can_fix_owl = true
    check(city.state.purchase("SYS_OWL") and city.record.repair(), "final restoration")
    city.apply_growth()
    city._roll()
    await tap(KEY_ESCAPE)
    check(city.record.returned_count() == 0 and "0 / 5" in city.goal(), "the credits leave a first address")


func map_count(total: int, shot := "") -> void:
    await tap(KEY_M)
    await frames(28)
    check(city.mode == city.Mode.BOOK and city.notebook._map, "travel map opens")
    var pending := 0
    for pin in city.notebook._pins:
        var letter = pin.get_node_or_null("Point/ReturnSlip")
        if letter and letter.is_visible_in_tree():
            pending += 1
            check(letter.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the paper never eats a click")
    if city.record.hides_addresses():
        total = 0
    check(pending == total, "one pin per person, found %d" % pending)
    if shot:
        await snap("return_" + shot)
    await tap(KEY_ESCAPE)


func offer(i: int, from_right: bool) -> void:
    if city.zone != i:
        await city.travel(i)
    await frames(6)
    var person: Node2D = city.points.get_node("NPC")
    actor.position.x = person.position.x + (person.reach-4 if from_right else -63.)
    actor.get_node("Follow").reset_smoothing()
    await frames(5)
    var pressure := str(city._prompt(person))
    check("건네기" in pressure and city._nearest()==person, "address %d" % i)
    if prefs.values.locale:
        for s in [pressure,city.goal()]:
            check(not hangul.search(tr(s)), "English field: "+tr(s))
    await tap()
    for step in 8:
        if city.hud._scene == &"exchange": break
        city.hud.finish_line()
        await tap()
    check(city.mode == city.Mode.TALK and city.hud._scene == &"exchange", "a record at %d" % i)
    check(words() == city.story.copies[(5 if i==0 else i)-1].get_slice("|",1), "name and record match")
    check((city.story.delivered in city.hud._lines) == (city.record.returned_count()==4), "one bench invitation")
    await frames(36)
    check(city.get_node("ReturnPacket").visible, "the paper is on the street")
    check(actor.facing == (-1. if from_right else 1.), "face the recipient")
    check(is_equal_approx(city.hud.talk.position.y,city.hud.motion.exchange_y), "the dialogue clears the hands")


## 이름은 가리고 물증만 남긴다. H를 누르면 다음 한 통까지 이름과 지도가 돌아온다.
func addresses() -> void:
    var left := range(5).filter(func(i: int) -> bool: return city.record.recipient_at(i) > 0)
    var clue: String = city.story.addresses[city.record.recipient_at(left[0])-1]
    check(city.record.hides_addresses() and clue in city.goal() and clue in city._book_goal(), "a clue, no name")
    check(not hangul.search(tr(city.goal())) and not hangul.search(tr(city._book_goal())) if prefs.values.locale else true, "clue in English")
    await map_count(4,"clue%d" % prefs.values.locale)
    await tap(KEY_H)
    check(not city.record.hides_addresses() and "에게 기록" in city._book_goal() and "M   " in city.goal(), "H gives the address")
    await map_count(4)


func route(lang: int) -> void:
    prefs.change("locale", lang, false)
    prefs.change("type_size", lang*2, false)
    await street_end()
    await map_count(5,"map%d" % lang)
    if not lang:
        actor.position.x = city.points.get_node("Seat").position.x
        await frames(6)
        await tap()
        check(city.story.bench.split("\n")[-1] not in city.hud._lines, "save the last observation for the walk home")
        await read_out("short break")
        check(not city.record.has("last_bench"), "a break does not finish the route")
        await offer(1,false)
        await leave_and_return()
        check(city.record.recipient_at(1)==1 and city.record.returned_count()==0, "closing early keeps the address")
        await offer(1,false)
        await city.travel(2)
        await frames(35)
        check(not city.get_node("ReturnPacket").visible and city.record.recipient_at(1)==1,
            "changing streets cancels the film before its recipient leaves the tree")
    var done := 0
    for district in ([0,2,4,3,1] if not lang else [3,1,4,2,5]):
        var wallet := Vector2i(city.state.stamps,city.state.xp)
        await offer(district,(district+lang)%2 == 1)
        if district == 4:
            prefs.change("motion",1,false)
            await frames(3)
            check(actor.get_node("Follow").zoom == Vector2.ONE,"motion setting releases the camera")
        await snap("return_%d_%d" % [lang,district])
        await read_out("record %d" % district)
        done += 1
        if done == 1:
            await addresses()
        check(not city.get_node("ReturnPacket").visible and not actor.examining and not actor.positioning(), "free to leave")
        check(actor.get_node("Follow").zoom == Vector2.ONE, "camera reset")
        check(city.record.returned_count() == done and city.record.recipient_at(district) < 0, "once per recipient")
        check(wallet == Vector2i(city.state.stamps,city.state.xp), "no extra currency")
        prefs.change("motion",0,false)
    check(city.record.recipient_at(0)<0 and city.record.recipient_at(5)<0, "Toby has one letter")
    await leave_and_return()
    check(city.record.waiting_at_bench() and "5 / 5" in city.goal(), "invitation persists")
    if prefs.values.locale:
        check(not hangul.search(tr(city.goal())), "bench route in English")
    await map_count(0)
    await city.travel(0)
    actor.position.x = city.points.get_node("Seat").position.x
    await frames(6)
    await tap()
    check(city.hud._lines[-1]==city.story.bench.split("\n")[-1], "real sky")
    var sky: Node = city.horizon
    check(sky._passage.is_equal_approx(Vector3(sky.bench_sky.x, sky.bench_sky.y, 0.0)), "clouds over the bench match the words")
    await read_out("bench")
    await leave_and_return()
    check(city.record.has("last_bench") and "오버클럭" in city.goal(), "the original free-roam goals resume")
    await unload()
    Slot.clear(file+".city")


func play() -> void:
    prefs.storage=file+".settings"
    prefs.use_window=false
    root.add_child(prefs)
    await route(0)
    await route(1)
    prefs.free()
    await drain_audio()
    print("Return mail · 5 residents, 2 routes, 1 bench · %d failures" % failures)
    quit(int(failures>0))
