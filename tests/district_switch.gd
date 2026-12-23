extends "res://tests/scene_soak.gd"
## Interrupt a real district swap before mounting, while paused and during
## disposal. A scene can also be retired by quick load or a return to title.

func _empty_street(before: int, label: String) -> void:
    await frames(6)
    await drain_audio()
    check(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) == before,
            label + " leaves no unattached district")


## Travel can be requested before the current frame renders. The next
## drawable street must already accept a fresh movement key.
func _first_input(destination: int, via_lift: bool, on_foot: bool) -> void:
    await physics_frame
    city.travel(destination, via_lift, on_foot)
    await process_frame
    var arrived: bool = city.zone == destination and city.mode == city.Mode.FIELD and city.hero.can_move
    check(arrived, "unlocked at the first safe frame %d" % destination)
    if not arrived:
        await frames(6)
        return
    var start: float = city.hero.position.x
    key(KEY_D, true)
    Input.flush_buffered_events()
    await frames(2)
    key(KEY_D, false)
    Input.flush_buffered_events()
    check(city.hero.position.x > start and city.record.zone == destination,
            "new movement reaches the destination %d" % destination)
    await frames(5)


func play() -> void:
    file = "user://switch_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
    await prepare()
    await drain_audio()
    var orphans_before := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
    await station()
    var old: int = city.zone
    var old_street: Node = city.street
    var old_x: float = city.hero.position.x
    var wallet := Vector2i(city.state.stamps, city.state.xp)
    city.travel(2)
    city.travel(5)
    check(city.mode == city.Mode.BUSY and not city.hero.can_move, "only one pending trip")
    check(old_street.is_inside_tree() and city.zone == old, "show departure until destination is ready")
    paused = true
    for i in 4:
        await process_frame
    check(city.zone == old and city.record.zone == old and city.hero.position.x == old_x,
            "a paused trip cannot advance the hero or checkpoint")
    paused = false
    await process_frame
    check(city.zone == 2 and city.mode == city.Mode.FIELD and city.hero.can_move, "resume exactly once")
    check(not old_street.is_inside_tree(), "remove collision shapes before the first draw")
    # A low render rate can put four physics ticks in one draw. Disposal
    # follows the first rendered destination, not a count of physics ticks.
    await process_frame
    await process_frame
    check(not is_instance_valid(old_street), "release the previous district")
    check(city.get_node("Block").get_child_count() == 1, "only destination colliders remain")
    check(wallet == Vector2i(city.state.stamps,city.state.xp), "no income from a paused trip")
    city.travel(4)
    await unload()
    await _empty_street(orphans_before, "cancel during preparation")
    await station()
    check(city.zone == 2 and city.record.zone == 2, "keep the last arrival on interruption")
    await _first_input(3, false, false)
    await _first_input(4, false, true)
    await _first_input(1, true, false)
    for dest in [0,5,1,4,3,2,6,0,2,1]:
        await city.travel(dest)
        check(city.zone == dest and city.record.zone == dest and city.mode == city.Mode.FIELD,
                "rapid arrival %d" % dest)
        check(city.get_node("Block").get_child_count() == 1, "single attached street %d" % dest)
    check(wallet == Vector2i(city.state.stamps,city.state.xp), "rapid swaps keep the same wallet")
    await unload()
    await _empty_street(orphans_before, "remove during disposal")
    await station()
    check(city.zone == 1 and city.hero.can_move, "reload the final destination")
    await unload()
    await _empty_street(orphans_before, "exit")
    check(Slot.clear(file,true), "remove temporary saves")
    print("District switch · ", failures, " failures")
    quit(int(failures > 0))
