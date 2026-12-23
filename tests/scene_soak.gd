extends "res://tests/automation.gd"
## Repeat a full seven-district circuit and reload the same test-only profile.
## Optional: -- --loops=20. Frame times are meaningful on a real renderer without --fixed-fps.
## --headless --script res://tests/scene_soak.gd -- --check-retention --loops=60
## Check memory after the same scene and audio have both been released.
const RETAINED_BYTES := 2 * 1024 * 1024
var check_retention := false
var initial_bytes := 0
var initial_resources := 0
var loops := 3
var live := DisplayServer.get_name() != "headless"
var worst_objects := 0
var orphans := 0
var elapsed := PackedInt64Array()
var interactions := PackedInt64Array()
var transitions := PackedInt64Array()
var previous := 0
var previous_draw := 0
var longest_draw := 0
var trip_draws := PackedInt64Array()
var control_ready := PackedInt64Array()
var phase := "reload"
var peaks := {}
var over_budget := {}
var visits := 0
var baseline: Array = []
var funds := Vector2i.ZERO


## Reuse this late-game fixture in the desktop load and motion probe.
static func restore_progress(town: Node, verify: Callable) -> void:
    town.state.earn(520,2200)
    for k in range(1,7):
        for id in town.record.REWARDS:
            town.record.mark("%d:%s" % [k,id])
        town.record.mark("%d:asked" % k)
    town.record.mark("square")
    town.record.level = 7
    town.state.research.inherit_until(7)
    town.state.can_fix_owl = true
    for entry in town.state.upgrades:
        if entry.id!="SYS_OWL" and not town.state.has(entry.id):
            verify.call(town.state.purchase(entry.id),"fixture " + entry.id)
    verify.call(town.state.purchase("SYS_OWL"),"fixture closing repair")
    town.state.runs.album = town.state.Album.CENTER


func prepare() -> void:
    await station()
    restore_progress(city, check)
    funds = Vector2i(city.state.stamps,city.state.xp)
    check(city.record.save_game(),"save restored game")
    await unload()


func measure() -> void:
    var now := Time.get_ticks_usec()
    if previous:
        var dt := now - previous
        elapsed.append(dt)
        if phase in ["travel", "reload", "unload"]:
            transitions.append(dt)
        else:
            interactions.append(dt)
        peaks[phase] = maxi(peaks.get(phase,0),dt)
        if dt > 16667:
            over_budget[phase] = int(over_budget.get(phase,0)) + 1
    previous = now


## An arrival can land between the process signal and the actual draw.
## Track the widest gap between completed draws once per trip as well.
func measure_draw() -> void:
    var now := Time.get_ticks_usec()
    if previous_draw and phase == "travel":
        longest_draw = maxi(longest_draw, now - previous_draw)
    previous_draw = now


func report_intervals(label: String, samples: PackedInt64Array) -> void:
    var count := samples.size()
    if not count:
        return
    # Keep scene rebuilds separate from stutter during an interaction.
    # Tally only after playback so sorting and output cannot affect the samples.
    samples.sort()
    var slow := 0
    var stalled := 0
    for usec in samples:
        if usec > 16667:
            slow += 1
        if usec > 50000:
            stalled += 1
    print("INTERVALS %s n=%d p50=%.3f p95=%.3f p99=%.3f max=%.3f over16=%d over50=%d" % [
        label, count, samples[count / 2] * .001, samples[int(count * .95)] * .001,
        samples[int(count * .99)] * .001, samples[-1] * .001, slow, stalled])


func footprint() -> Array:
    return [int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
        int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
        int(Performance.get_monitor(Performance.OBJECT_COUNT)),
        roundi(Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0),
        roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.0)]


func settle() -> void:
    for i in 16:
        if city.mode != city.Mode.TALK:
            return
        await tap()
    check(false,"unresponsive conversation")


func visit(zone: int, turn: int) -> void:
    phase = "travel"
    longest_draw = 0
    var start := Time.get_ticks_usec()
    await city.travel(zone)
    if live and turn > 0:
        control_ready.append(Time.get_ticks_usec() - start)
    check(city.hero.can_move and city.mode == city.Mode.FIELD, "controls ready at arrival %d" % zone)
    await frames(12)
    if live and turn > 0:
        check(longest_draw > 0, "no draw during trip %d" % zone)
        trip_draws.append(longest_draw)
    check(city.mode == city.Mode.FIELD and city.record.zone == zone,"travel %d" % zone)
    phase = "journal"
    await tap(KEY_TAB)
    var journal = city.get_node("Book")
    check(journal.visible,"journal %d" % zone)
    await tap(KEY_LEFT)
    await tap(KEY_RIGHT)
    await tap(KEY_DOWN)
    await tap(KEY_F2)
    await tap(KEY_ESCAPE)
    await tap(KEY_F1)
    await tap(KEY_ESCAPE)
    await tap(KEY_M)
    await tap(KEY_M)
    check(not journal.visible and not journal.get_node("Turn").visible,"no leaf left behind")
    phase = "workshop"
    city.growth.open()
    await tap(KEY_RIGHT)
    await tap(KEY_B)
    await tap(KEY_DOWN)
    await tap(KEY_ESCAPE)
    check(not city.growth.shop.visible and city.mode == city.Mode.FIELD,"close restored desk")
    phase = "reunion" if zone == 0 else "verdict"
    if zone == 0:
        check(not city.hud.cinema._queued and not city.hud.cinema.film, "no film for a street visit")
        city._say(city.story.bench,Callable(),city.duet.get_node("Bench"))
        await tap()
        await tap()
        check(city.hud.cinema.visible and city.hud.cinema.film, "bench film reached")
        await tap()
        await frames(8)
        await settle()
    else:
        city._say(city.chapter.solved,Callable(),null,true)
        check(city.hud.insight.visible,"deduction")
        if (turn+zone)%7 == 0:
            # Let one of the six cuts play to completion without a confirmation key.
            for frame in 240:
                if not city.hud.insight.visible:
                    break
                await frames(1)
            check(not city.hud.insight.visible and city.hud.talk.visible,"automatic transition into dialogue")
        else:
            await frames(7)
        await settle()
    await frames(7)
    check(not city.hud.insight.visible and not city.hud.insight.is_processing(),"cut stopped")
    var film = city.hud.cinema.film
    check(not city.hud.cinema.visible and (not film or not film.is_processing()), "film stopped")
    check(not city.hud.talk.visible and city.hero.can_move,"field accepts input")
    check(funds == Vector2i(city.state.stamps,city.state.xp),"no spurious income or spending")
    visits += 1


func circuit(index: int) -> void:
    phase = "reload"
    await station()
    check(city.record.level == 7 and city.state.resonance() == 3,"reload 33 upgrades")
    for zone in 7:
        if failures: break
        await visit(zone,index)
    phase = "unload"
    await unload()
    await frames(9)
    # Fixed ticks can run ahead of the audio mixer. Count retained objects
    # after it releases playback, without delaying live frame measurements.
    if not live:
        await drain_audio()
    var count := footprint()
    if index == 0:
        baseline = count
    if not live:
        var used := int(Performance.get_monitor(Performance.MEMORY_STATIC))
        var resources := int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
        if index == 0:
            initial_bytes = used
            initial_resources = resources
        elif index == loops:
            print("Released scene: static bytes ",initial_bytes," -> ",used," delta ",used - initial_bytes,
                ", resources ",initial_resources," -> ",resources)
            if check_retention:
                check(mini(initial_bytes,used) > 0, "static memory monitor unavailable")
                check(used - initial_bytes <= RETAINED_BYTES, "retained more than 2 MiB after unload")
                check(resources <= initial_resources, "extra resources after unload")
    check(count[0] == baseline[0],"live nodes after unload %s" % str(count))
    check(count[1] <= baseline[1],"new orphan nodes %s" % str(count))
    worst_objects = maxi(worst_objects,count[2] - baseline[2])
    orphans = maxi(orphans,count[1] - baseline[1])
    print("Circuit ",index," nodes/orphans/objects/RAM MiB/VRAM MiB ",count)


func play() -> void:
    file = "user://soak_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--loops="):
            loops = clampi(int(arg.trim_prefix("--loops=")),2,1000)
        elif arg == "--check-retention":
            check_retention = true
    if check_retention:
        if live:
            check(false,"retention requires --headless to exclude renderer and growing frame histories")
            quit(1)
            return
        loops = maxi(loops,50)
    print("Warm-up and ",loops," measured circuits")
    await prepare()
    await circuit(0)
    if live:
        process_frame.connect(measure)
        RenderingServer.frame_post_draw.connect(measure_draw)
    for index in range(1,loops+1):
        if failures: break
        await circuit(index)
    if live:
        process_frame.disconnect(measure)
        RenderingServer.frame_post_draw.disconnect(measure_draw)
        check(trip_draws.size() == 7 * loops, "one draw sample per measured arrival")
        report_intervals("controls_ready_per_trip", control_ready)
        report_intervals("longest_draw_per_trip", trip_draws)
    if not elapsed.is_empty():
        check(interactions.size() + transitions.size() == elapsed.size(), "every frame counted once")
        report_intervals("interactions", interactions)
        report_intervals("switching", transitions)
        print("Peak frame usec by phase ",peaks,"  >16.67ms counts ",over_budget)
        elapsed.sort()
        print("Render intervals incl. scene changes n=",elapsed.size()," ms median/p95/p99/max ",
            elapsed[elapsed.size()/2]*0.001," / ",elapsed[int(elapsed.size()*0.95)]*0.001,
            " / ",elapsed[int(elapsed.size()*0.99)]*0.001," / ",elapsed[-1]*0.001)
    await drain_audio()
    check(visits == 7*(loops+1),"all seven districts")
    check(Slot.clear(file,true),"isolated slots cleaned")
    print("Soak: ",visits," visits, ",loops+1," reloads, max added objects ",worst_objects,
        ", new orphans ",orphans,", ",failures," failures")
    quit(int(failures > 0))
