extends "res://tests/automation.gd"
## The decoys, the reverse sweep and each interrupted plate use the actual
## input handler. Step the dial clock explicitly, independently of display FPS.
const Mouse := preload("res://tests/pointer_input.gd")
var panel
var dial
var lang := 0


func launch(reserve := 0) -> void:
    panel = city.machines
    dial = panel.plates
    if panel.finished.is_connected(city._finish_machine):
        panel.finished.disconnect(city._finish_machine)
    city._mode(city.Mode.MACHINE)
    panel.backups = reserve
    panel.open_device("reverse")
    panel.set_process(false)
    await frames(18)
    check(dial.active and not panel.assembly.fitting, "axis is already in place")


func sweep_to(ratio: float, back := false) -> void:
    panel._sweep = (2.0 - ratio if back else ratio) * panel.sweep_duration
    panel._process(0.0)


func inspect_plate(label: String) -> void:
    for line in [dial.get_node("Radio/Sentence"), panel.get_node("Console/Question"), panel.feedback,
            panel.get_node("Console/Section"), dial.get_node("Window"), dial.get_node("Beat")]:
        check(line.size.y <= 81 if line != dial.get_node("Radio/Sentence") else line.size.y <= 72, label + " " + line.name)
    var guide = panel.get_node("Console/Instructions")
    check(guide.position.x + guide.size.x < 1590, "commands fit on screen")
    await snap("impression_%d_%s" % [lang, label])


func reserve() -> void:
    await launch(2)
    check(panel.backups == 3, "three independent backups")
    check(not city.street_position().is_empty(), "quitting at the editor resumes at the editor")
    var before: float = panel._sweep
    await tap(KEY_X)
    await tap(KEY_X)
    check(panel.backups == 2 and panel._sweep == before and not dial.lost, "repeated input cannot buy time")
    await tap(KEY_ESCAPE)
    await launch(2)
    check(panel.backups == 2 and dial.spent == 1, "backups are not refilled by cancelling")
    await tap(KEY_X)
    await tap(KEY_ESCAPE)
    await unload()
    await station()
    await launch(2)
    check(panel.backups == 1, "spent backups survive a reload")
    sweep_to(0.5)
    panel._process(0.89)
    check(panel.backups == 0 and not dial.lost, "an unplayed beat consumes one backup")
    await tap(KEY_ESCAPE)


func brake_test() -> void:
    var saved: Dictionary = city.state.runs.duplicate(true)
    city._practice = true
    var facts: Dictionary = city.state.research.facts
    var prior = facts["time"]
    facts.erase("time")
    await launch()
    var lever = dial.brake.key
    check(not lever.visible, "no slowing before the station time is restored")
    await tap(KEY_T)
    check(not dial.brake.remaining, "no shortcut through a missing rule")
    await tap(KEY_ESCAPE)
    facts["time"] = prior
    await launch()
    var watch = dial.brake
    var reel: Control = dial.get_node("Axis/Mechanism")
    var ink = reel.material
    check(lever.is_visible_in_tree() and lever.clickable, "earned brake")
    sweep_to(.25)
    var at: float = panel._sweep
    if lang:
        await Mouse.hit(lever.get_node("Caption"))
    else:
        await tap(KEY_T)
    panel._process(.15)
    var left: float = watch.remaining
    check(is_equal_approx(panel._sweep,at+.15*watch.rate) and not panel._golden and reel.material==watch.printable, "brake just the press")
    await tap(KEY_T)
    check(is_equal_approx(left,watch.remaining) and not lever.clickable, "no stacking")
    await inspect_plate("slow")
    panel._process(left+.07)
    check(is_equal_approx(panel._sweep,at+watch.hold*watch.rate+.07) and reel.material==ink,"no rounding loss on the last frame")
    await tap(KEY_T)
    check(not watch.visible, "spent until the turn")
    sweep_to(.99)
    panel._process(.04)
    check(lever.clickable and panel._sweep>panel.sweep_duration,"recharged on the return stroke")
    await tap(KEY_T)
    check(watch.visible, "new stroke")
    await tap(KEY_H)
    check(not watch.visible and reel.material==ink and not lever.clickable and dial.untimed,"hold supersedes slow motion")
    await tap(KEY_ESCAPE)
    check(not lever.visible and not watch.visible and reel.material==ink,"no frozen editor on close")
    city.state.runs.errand5 = 193
    await launch()
    dial.phase = 1
    panel._load_row("reverse",0)
    sweep_to(.24, true)
    check(watch.tracking and watch.visible and watch._backward and not watch.remaining,"trace a return stroke without braking")
    sweep_to(1.0-dial.center())
    check(not watch._backward,"trace the new direction")
    await tap(KEY_T)
    panel._process(.09)
    check(dial.decoy and watch.visible and not panel._wing and not panel._golden,"braking a fake cannot turn it real")
    await inspect_plate("slow_bait")
    await tap(KEY_X)
    check(not panel._busy and dial.penalized,"a slowed decoy still counts as a miss")
    await tap(KEY_ESCAPE)
    city.state.runs.erase("errand5")
    check(not watch.visible and not watch.tracking,"no arrow under the next device")
    city._practice = false
    check(saved==city.state.runs,"no extra costs, trials or backups")


func first_look() -> void:
    city._practice = true
    await launch(0)
    panel._process(dial.pull_time)
    var ink: ShaderMaterial = panel.get_node("Impression/Bleach").material
    check(not dial.lost and is_equal_approx(ink.get_shader_parameter("drain"),.55),"even a perfect run loses colour")
    var reserve_before: int = panel.backups
    for i in 3:
        sweep_to(0.5)
        panel._process(0.89)
        check(panel.backups == reserve_before - maxi(0, i - 1), "two free beats before the first X, pass %d" % i)
    panel._command(KEY_ESCAPE)
    city._practice = false


func practice() -> void:
    var saved: Dictionary = city.state.runs.duplicate(true)
    city._practice = true
    await launch(2)
    check(panel.backups == 3 and dial.phase == 0 and not dial.lost, "practice isolated from campaign")
    panel._command(KEY_X)
    panel._command(KEY_H)
    panel._command(KEY_ESCAPE)
    check(city.state.runs == saved, "practice cannot affect progress or spent backups")
    city._practice = false


func duel() -> void:
    for i in 3:
        if i == 0:
            await launch(2)
        else:
            await frames(93)
            panel.set_process(false)
        check(not panel._busy and dial.phase == i, "one plate per strike %d" % i)
        if i>0:
            panel._process(dial.pull_time)
            if i==1:
                var channel := AudioServer.get_bus_index(&"UnderSeal")
                check(channel>0 and city.music.get_node("Score/Sunloom").bus==&"UnderSeal"
                        and is_equal_approx(AudioServer.get_bus_volume_db(channel),-10.),"muffled preview, no missed beat")
            else:
                check(dial.stuttering() and city.music.get_node("Score/Sunloom").bus==&"Music","only decoration stutters")
        var guards := 3 if i == 0 else 0
        check(not dial.lost and panel.backups == 0 and dial.misses == guards, "no refill on advancement")
        check(is_equal_approx(2.0 * panel._gold_radius(), [1.08,0.80,0.65][i]), "distinct timing")
        if dial.untimed:
            panel._command(KEY_H)
        if i == 0:
            sweep_to(0.5)
            panel._process(0.84)
        else:
            sweep_to(1.0 - dial.center(), i == 2)
            check(dial.decoy and not panel._wing and not panel._golden, "false imprint")
            check(dial.get_node("Axis/Overprint/Scratch").visible == (i == 1), "two different forgeries")
            check(panel.assembly.owl.animation == &"rest", "folded wings")
            await inspect_plate("bait%d" % i)
            await Mouse.hit(dial.get_node("Counter"))
        check(dial.lost and not panel._busy, "temporary sensory loss")
        if i == 1:
            var muffled := AudioServer.get_bus_index(&"DistantMusic")
            check(city.music.get_node("Score/Sunloom").bus == &"DistantMusic"
                    and AudioServer.get_bus_volume_db(muffled) < dial.veil_db, "a miss deepens the partial loss")
        await tap(KEY_ESCAPE)
        check(not panel.visible and not panel.get_node("Impression").visible and
            city.music.get_node("Score/Sunloom").bus == &"Music", "no filter or loss in the street")
        await unload()
        await station()
        await launch(2)
        check(dial.phase == i and dial.lost and dial.misses == 1 + guards and panel.backups == 0, "exact interrupted state")
        check(panel.get_node("Impression").visible == (i == 0), "colour restricted to first plate")
        check((city.music.get_node("Life/Sunloom").bus == &"MuffledLife") == (i == 1), "sound only in second")
        check(dial.stuttering() == (i == 2), "motion only in third")
        sweep_to(0.04)
        await inspect_plate("loss%d" % i)
        if i == 0:
            panel._command(KEY_X)
            panel._process(panel.sweep_duration)
        var original: float = panel._gold_radius()
        panel._command(KEY_X)
        panel._process(panel.sweep_duration)
        check(is_equal_approx(panel._gold_radius() - original, 0.06), "each pair of misses widens by 0.12 s")
        await Mouse.hit(panel.get_node("Console/Instructions/Wait"))
        check(dial.untimed, "accessible hold can be selected by pointer")
        panel._sweep = 0.0 if i != 2 else panel.sweep_duration
        panel._process(2.45)
        var at: float = panel._sweep
        panel._process(9.0)
        check(panel._golden and panel._sweep == at, "wait at genuine mark only")
        check(panel.assembly.owl.animation == &"answer" and panel.assembly.owl.frame < 5, "wings stay open")
        await inspect_plate("hold%d" % i)
        var held: float = dial.get_node("Axis/Mechanism").progress
        await Mouse.hit(dial.get_node("Gauge"))
        check(panel._busy, "single pointer reflection")
        if i != 1:
            await frames(8)
            if i == 2:
                check(not is_equal_approx(held, dial.get_node("Axis/Mechanism").progress), "gear frees before the panel closes")
            await inspect_plate("reply%d" % i)
    await frames(92)
    check(not panel.visible, "exactly three plates")
    for key in dial.KEYS:
        check(not city.state.runs.has(key), "return borrowed senses")


func play() -> void:
    var prefs = preload("res://interface/front/preferences.gd").new()
    prefs.storage = file + ".settings"
    prefs.use_window = false
    root.add_child(prefs)
    prefs.change("type_size", 2, false)
    for locale in 2:
        lang = locale
        prefs.change("locale", locale, false)
        file = "user://counter_%d_%d" % [OS.get_process_id(), locale]
        await station()
        city.state.research.inherit_until(7)
        city.state.unlock_old(["UI_GUIDE","GFX_01","GFX_02","GFX_03","GFX_04","GFX_06"])
        city.state.runs.fitted_axis = 1
        city.state.runs.seen_Reverse = 1
        for i in 3:
            city.record.mark("6:lens%d" % i)
        city.apply_growth()
        var limits := {"stamp_set":3,"stamp_loss":2,"stamp_spent":4,"stamp_wait":2,"stamp_misses":13}
        for entry in limits:
            var bad: Dictionary = city.state.snapshot().duplicate(true)
            bad.runs[entry] = limits[entry]
            check(not Growth.new().restore(bad), "reject invalid press state")
        await brake_test()
        await first_look()
        await reserve()
        await practice()
        await duel()
        prefs.change("motion", 1, false)
        prefs.change("soft_light", 1, false)
        city._practice = true
        await launch()
        panel._process(dial.pull_time)
        await tap(KEY_T)
        check(dial.brake.visible and dial.get_node("Axis/Mechanism").material==dial.brake._wash,"motion reduction keeps the print still")
        check(not panel.get_node("Impression").visible and not dial.stuttering(), "no effect under reduced motion")
        sweep_to(0.5)
        check(panel._golden and dial.get_node("Axis/Focus").visible and not dial.get_node("Axis/Flash").visible and
                not panel.assembly.get_node("Flare").visible, "reduced light keeps a solid timing cue")
        await tap(KEY_ESCAPE)
        prefs.change("motion", 0, false)
        prefs.change("soft_light", 0, false)
        await unload()
        Slot.clear(file + ".city")
    prefs.queue_free()
    await drain_audio()
    print("Press · 3 plates, 2 languages, saved losses and optional hold · %d failures" % failures)
    quit(int(failures > 0))
