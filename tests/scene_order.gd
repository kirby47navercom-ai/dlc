extends "res://tests/early_exit.gd"
## Speakers stand in the scene they speak in, and a trip never opens a room of another street.


func beside(label: String) -> void:
    var icon: Node2D = city.points.get_node("NPC/Icon")
    check(icon.is_visible_in_tree() and absf(icon.global_position.x - actor.position.x) < 700.0, label)


func archive() -> void:
    await fixture(5)
    for i in 4:
        city.record.mark("5:switch%d" % i)
    actor.position = city.points.get_node("Archive").position
    city._operate("Archive")
    check(city.mode == city.Mode.TALK and city.has("won"), "the archive closes the canal case")
    beside("Toby reads his own record beside Nora")
    await unload()


func finale() -> void:
    await fixture(6)
    actor.position.x = 6930
    city._reward("won", city.chapter.solved)
    await frames(4)
    beside("Werner answers beside the editor")
    check(not city._wound_down, "Otto still moves while he speaks")
    var dispatches := 0
    for i in 200:
        if city.zone != 6 or city._wound_down:
            break
        if city.get_node("HUD/Dispatch").visible:
            dispatches += 1
            check(city.hud._speaker == "탐정" and "굴뚝" in city.hud._spoken, "the sky is visible before recovering the order")
            await tap(KEY_R)
            await tap(KEY_A)
            await tap()
            await frames(30)
            check(not city._wound_down and "지시서" in city.hud._spoken, "Otto sends the recovered order himself")
            continue
        await tap()
    check(dispatches == 1, "recover the order once before Otto stops")
    check(city.zone == 6 and city._wound_down, "Otto winds down inside the last tower scene")
    await unload()


func errands() -> void:
    await fixture(6)
    await city.travel(1, false, true)
    await frames(20)
    check(absf(actor.position.x - city.points.get_node("Lift").position.x) < 400.0, "the tower lift opens at the station lift")
    await city.travel(4)
    await frames(20)
    await read_out("press")
    await outside(6, "consent", "의회 탑")
    await unload()


func outside(ch: int, item: String, place: String) -> void:
    var dossier = city.growth.dossier
    var research = city.state.research
    research.facts.erase(item)
    research.sealed &= ~(1 << ch)
    research.negatives.entries.erase(item)
    research.records[item] = true
    check(not dossier.develop_here(item), "no off-site film of " + item)
    dossier.open(item)
    await frames(22)
    check(place in dossier.spread.get_node("Index/Note").text.replace("\n", " "), "the log names " + place)
    dossier.key(KEY_L)
    check(dossier.visible and not city.reconstruction.active, "the projector cannot open " + item)
    dossier.key(KEY_E)
    await frames(12)
    check(not city.reconstruction.active and city.mode == city.Mode.FIELD, "return to the site for " + item)
    var film: int = research.negatives.PAGES.find(item)
    check(research.negatives.choose(film, 1) and dossier.film_ready(item), "keep an observation begun in an old save")


func carry_paper() -> void:
    await fixture(4)
    await city.travel(0)
    await frames(20)
    await read_out("post")
    await outside(4, "punch", "보관실")
    await unload()
    await fixture(2)
    await city.travel(1)
    await frames(20)
    await read_out("station")
    var research = city.state.research
    var dossier = city.growth.dossier
    research.sealed &= ~(1 << 2)
    research.crossings.pages.erase("2")
    check(dossier.registry.return_for_survey(2), "Greta is still at the Foundry")
    dossier.open()
    await frames(22)
    check(dossier.choice == 6 and "선반" in dossier.spread.get_node("Index/Note").text, "the log points back to the shelf")
    dossier.key(KEY_L)
    check(city.mode == city.Mode.FIELD and not city.reconstruction.active, "the replay key respects the route")
    research.crossings.remember(2, {"step":1})
    check(not dossier.registry.return_for_survey(2), "a partly examined survey still opens")
    await unload()


func handwritings() -> void:
    await fixture(6)
    var dossier: Node = city.growth.dossier
    var research = city.state.research
    var order: Resource = dossier.FILES.page("order")
    var safe: String = city.story.safe_note
    dossier.page = order
    # A player may pick up the orders before meeting Werner, or in the other order.
    research.facts.erase("order")
    city.record.flags.erase("6:asked")
    check(not dossier.registry.can_open(order) and dossier.registry.target(order) == city.points.get_node("NPC"),
        "the orders need Werner's denial first")
    city.record.flags["6:asked"] = true
    city.record.flags.erase("6:b")
    check(not dossier.registry.can_open(order) and dossier.registry.target(order) == city.points.get_node("b"),
        "a denial is not physical proof")
    city.record.flags["6:b"] = true
    check(dossier.registry.can_open(order), "compare the station slip after both observations")
    check(dossier._reading() == order.result and "온실" in order.result and "필체" in order.result,
        "identify both guests without opening the safe")
    city.record.mark("0:safe")
    check(dossier._reading() == order.result + "\n" + safe, "only the extra signature needs the safe")
    dossier.page = dossier.FILES.page("spare")
    check(safe not in dossier._reading() and safe not in order.result, "leave the printed page unchanged")
    await unload()


func play() -> void:
    await archive()
    await finale()
    await errands()
    await carry_paper()
    await handwritings()
    await drain_audio()
    print("Scene order · archive, finale, lift, shelf, test sheet, petition, handwritings · %d failures" % failures)
    quit(1 if failures else 0)
