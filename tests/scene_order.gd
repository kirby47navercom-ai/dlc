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
    for i in 200:
        if city.zone != 6 or city._wound_down:
            break
        await tap()
    check(city.zone == 6 and city._wound_down, "Otto winds down inside the last tower scene")
    await unload()


func errands() -> void:
    await fixture(6)
    await city.travel(1, false, true)
    await frames(20)
    check(absf(actor.position.x - city.points.get_node("Lift").position.x) < 400.0, "the tower lift opens at the station lift")
    await city.travel(4)
    await frames(20)
    var dossier: Node = city.growth.dossier
    dossier.page = dossier.FILES.page("consent")
    dossier._start_film()
    await frames(4)
    check(not city.reconstruction.active and city.mode == city.Mode.TALK, "the petition waits for the tower")
    await read_out("petition errand")
    await unload()


func play() -> void:
    await archive()
    await finale()
    await errands()
    await drain_audio()
    print("Scene order · archive, finale, lift, petition · %d failures" % failures)
    quit(1 if failures else 0)
