extends "res://tests/last_proof.gd"
## 마지막 태엽은 유료 복원을 한 번만 기록하고, 각 손동작이 끝난 위치에서 이어진다.
var prefs := preload("res://interface/front/preferences.gd").new()
var hangul := RegEx.create_from_string("[가-힣]")


func spot(number: int) -> void:
    check(city.mode == city.Mode.WINDING and city.winding.turns == number, "resting at turn %d" % number)
    check(not city.hero.can_move and not city.growth.shop.visible and not city.get_node_or_null("LastProof"),
            "desk hands the input to Otto before the film")
    check(before == Vector2i(city.state.stamps,city.state.xp), "no charge for another turn")
    var h = city.winding
    check(h.owl.frame == (h.wingtip if number==2 else h.closed),"no response before the second turn")
    for n in 3:
        check(h.get_node("Desk/Note/Marks/Hole%d/Pin"%n).visible == (n<number),"completed turn")
    var reply: Label = h.get_node("Desk/Note/Reply")
    check(reply.get_visible_line_count() == reply.get_line_count(), "wrapped words")
    if prefs.values.locale:
        for item in ["Desk/Note/Title","Desk/Note/Reply","Desk/Note/Action/Command/Caption"]:
            check(not hangul.search(tr(h.get_node(item).text)), "English "+item)
    await snap("wind_%d_%d" % [prefs.values.locale,number])


func raised(number: int) -> void:
    for i in 220:
        if city.record.has(Model.WINDING[number]):
            break
        await physics_frame
    check(city.record.has(Model.WINDING[number]), "wound the spring to %d" % number)


func journey(lang: int) -> void:
    file = "user://wind_%d_%d.json" % [lang,Time.get_ticks_usec()]
    prefs.change("locale",lang,false)
    prefs.change("type_size",lang*2,false)
    prefs.change("motion",lang,false)
    prefs.change("soft_light",lang,false)
    await install_spring()
    await frames(72)
    await spot(0)
    var start: Vector2 = actor.position
    for k in [KEY_M, KEY_F, KEY_Q, KEY_X, KEY_C, KEY_TAB]:
        await tap(k)
    check(city.mode == city.Mode.WINDING and actor.position == start and city.winding.turns == 0,"no field action")
    var handle: Node2D = city.winding.get_node("Desk/Cup/Wheel")
    var angle := handle.rotation
    await click(handle.global_position)
    await frames(10)
    check((handle.rotation == angle) == bool(lang), "motion preference on the crank")
    await snap("wind_%d_key" % lang)
    if not lang:
        await unload_and_resume()
        check(city.winding.turns == 0, "unfinished wind can be repeated")
        await tap()
    await raised(1)
    await unload_and_resume()
    await spot(1)
    var button: Control = city.winding.get_node("Desk/Note/Action/Command/Caption")
    await click(button.get_global_transform() * (button.size*.5))
    await raised(2)
    await unload_and_resume()
    await spot(2)
    await tap(KEY_SPACE)
    for i in 180:
        if city.mode != city.Mode.WINDING or city.winding.owl.frame == city.winding.awake: break
        await physics_frame
    check(city.mode == city.Mode.WINDING and city.winding.owl.frame == city.winding.awake, "eyes open")
    await snap("wind_%d_open" % lang)
    await raised(3)
    check(city.mode==city.Mode.TALK and city.winding == null and city.get_node("LastProof"),"three turns lead into the film")
    await reload_film()
    check(city.mode==city.Mode.TALK and shot!=null, "jump straight to the introduction after the third")
    city.record.flags.erase(Model.WINDING[1])
    check(not Model.valid_roll(city.record.flags,7,true),"a gap cannot skip a turn")
    for key in Model.WINDING:
        city.record.flags.erase(key)
    check(city.record.save_game(), "legacy installed film")
    await reload_film()
    check(city.mode == city.Mode.TALK and shot!=null and not city.winding, "a pre-winding purchase stays on the old roll")
    await unload()
    Slot.clear(file+".city")


func unload_and_resume() -> void:
    await reload_film()
    await frames(24)


func play() -> void:
    prefs.use_window=false
    prefs.storage=file+".settings"
    root.add_child(prefs)
    for i in 2:
        await journey(i)
    prefs.free()
    await drain_audio()
    print("Mainspring · 3 turns, 2 languages, legacy repair, exits and clicks · %d failures" % failures)
    quit(int(failures>0))
