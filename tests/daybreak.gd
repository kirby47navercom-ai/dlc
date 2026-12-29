extends "res://tests/early_exit.gd"
## Observe the same dome before and after, independent of dialogue speed.
var options
var sky


func until(scene: StringName, line: int) -> void:
    for i in 68:
        if city.mode == city.Mode.TALK and city.hud._scene == scene and city.hud._line_number == line:
            return
        if city.mode == city.Mode.TALK:
            if city.get_node("HUD/Dispatch").visible:
                await recover_order()
                continue
            city.hud.finish_line()
            await tap()
        else:
            await frames(2)
    check(false, "did not reach %s line %d" % [scene, line])


func recover_order() -> void:
    var panel = city.get_node("HUD/Dispatch")
    var mouse = preload("res://tests/pointer_input.gd")
    check(not city.hud.talk.visible and not city._wound_down, "recover the original while Otto can help")
    var letter: Rect2 = panel.get_rect()
    check(is_equal_approx(letter.get_center().x, 800.) and letter.position.y >= 350. and letter.end.y < 900.,
            "the order is centered below the characters in the campaign HUD")
    await tap()
    check(panel.visible and panel.tool == panel.Tool.NONE, "a dialogue press cannot send a copy")
    await mouse.hit(panel.get_node("Keys/Heat/Caption"))
    check(panel.tool == panel.Tool.HEAT, "click thermal sight")
    var row: Control = panel.get_node("Keys")
    check(row.get_combined_minimum_size().x <= 1016, "the key row stays on the paper %s" % row.get_combined_minimum_size().x)
    await snap("dispatch_heat")
    await tap()
    check(panel.visible and not panel._sending,"reject roller heat")
    await mouse.hit(panel.get_node("Keys/Echo/Caption"))
    check(panel.tool == panel.Tool.ECHO, "switch to replay")
    await tap()
    check(panel.visible and not panel._sending,"reject the overwritten order")
    await mouse.hit(panel.get_node("Papers/Paper2"))
    await snap("dispatch_echo")
    await mouse.hit(panel.get_node("Keys/Send/Caption"))
    await frames(30)
    check(not panel.visible and city.hud._speaker == "부엉이" and "지시서" in city.hud._spoken, "send once to Leo")


func tower() -> void:
    await fixture(6)
    sky = city.horizon
    actor.position.x = city.points.get_node("reverse").position.x
    var camera: Camera2D = city.get_viewport().get_camera_2d()
    camera.reset_smoothing()
    camera.force_update_scroll()
    await frames(120)
    check(sky.cover == 0 and sky.unlit == 0, "the earlier clue does not extinguish the dome")
    await snap("sunrise_00_projector")
    city._reward("won", city.chapter.solved)
    await until(&"tower",1)
    check(city.state.has("ACH_FINAL") and not city.hud.notice.visible, "store the reward without naming the coming sky")
    await frames(24)
    check(sky.cover == 0.0 and sky.unlit == 0.0, "hold after the strike")
    await frames(56)
    check(sky.unlit > sky.cover and sky.cover > 0., "the lens goes dark before the clouds roll in")
    check(not city.hud.notice.visible, "no spoiler while the sky is still gold")
    await snap("sunrise_01_dim")
    await frames(86)
    check(sky.cover > .99 and sky.unlit > .99 and sky.beam == 0, "no sunlight")
    var wheel: Sprite2D = city.points.get_node("reverse/Icon")
    var frame := wheel.frame
    check(wheel.get_parent().modulate.r < .6, "both projections have lost their glow")
    var finale: int = city.chapter.solved.count("\n") + 1
    await until(&"tower", finale + 1)
    check(not city.hud.upper_dialogue,"sky stays clear")
    await frames(46)
    await snap("sunrise_02_overcast")
    var last: int = finale + city.story.finale.count("\n") + 1
    await until(&"tower",last-1)
    check(city.hud._speaker == "부엉이" and not city._wound_down, "Otto finishes his sentence first")
    await until(&"tower",last)
    await frames(94)
    check(city.hud.upper_dialogue and is_equal_approx(camera.zoom.x,city.film_focus.otto_zoom),"hold on Nora and Otto")
    check(city._wound_down and sky.beam > .85 and sky.unlit > .99, "one real beam reaches the street")
    check(wheel.frame == frame, "the editor no longer turns")
    await snap("sunrise_03_otto")


func square() -> void:
    var clara: int = city.story.arrival.count("\n") + 1 + city.story.clara_line
    await until(&"square",clara-1)
    check(city.hud.upper_dialogue and not city.film_focus.still_otto,"clear the pair and reset the camera")
    await frames(54)
    check(city.zone == 1 and sky.beam == 0 and sky.cover > .9 and sky.unlit == 0, "clouds in the square")
    await snap("sunrise_04_square")
    await until(&"square",clara)
    await frames(90)
    var hand: Vector2 = city.street.get_node("Square/Guest3").get_global_transform_with_canvas().origin + sky.hand_offset
    check(city.hud._speaker == "클라라" and sky.beam > .95 and sky.cover < .5, "Clara sees the break in the clouds")
    check(absf(sky.material.get_shader_parameter("reaches") * sky.size.x - hand.x) < 4., "light reaches Clara")
    check(not city.hud.notice.visible, "let Clara finish without a receipt")
    var paid := Vector2i(city.state.stamps, city.state.xp)
    await snap("sunrise_05_clara")
    for i in 60:
        if city.zone != 1 and not city.changing_district():
            break
        if city.mode == city.Mode.TALK:
            city.hud.finish_line()
            await tap()
        else:
            await frames(2)
    check(city.zone == 0 and city.record.has("square"), "walk home")
    await frames(48)
    var bench: Node2D = city.points.get_node("Desk")
    var gap: float = bench.global_position.x - actor.global_position.x
    check(gap > 260.0 and gap < 560.0 and actor.facing > 0 and city.growth.nearest() == -1,
            "see the repair bench without landing on a pickup")
    check(city.hud.notice.visible and city.hud.notice.get_node("Line").text == city.goal().strip_edges(),
            "the way home leads back to Otto without a receipt")
    check(Vector2i(city.state.stamps, city.state.xp) == paid, "unchanged pay after the square")
    await snap("sunrise_06_way_back")


func revisit() -> void:
    actor.position.x = city.points.get_node("Desk").position.x
    await frames(5)
    city.state.can_fix_owl = city._nearest() == city.points.get_node("Desk")
    check(city.state.purchase("SYS_OWL") and city.record.repair(), "finish the spring at the workbench")
    check(city.record.save_game(), "save with the complete set of tools")
    for i in 7:
        await city.travel(i)
        await frames(51)
        check(is_equal_approx(sky.cover, sky.cloud_cover[i]) and is_equal_approx(sky.beam, sky.sun_break[i]),
                "authored light in district %d" % i)
        check(is_equal_approx(sky.unlit, float(i == 6)), "the sun never reignites")
        if i == 5:
            check(not sky.visible and sky.cover == 0 and sky.beam == 0, "no beam leaks underground")
        await snap("sunrise_1%d_return" % i)
    await unload()


func quick_reader() -> void:
    await fixture(6)
    city._reward("won",city.chapter.solved)
    await until(&"tower",city.chapter.solved.count("\n")+2)
    check(city.horizon.unlit == 1.0, "Werner can point to the smoke even on fast advance")
    options.change("motion", 1, false)
    await leave_and_return()
    await until(&"tower",1)
    check(city.horizon.cover == 1.0 and city._daybreak == null, "still weather on replay")
    options.change("motion", 0, false)
    await until(&"tower",city.chapter.solved.count("\n")+city.story.finale.count("\n")+2)
    options.change("soft_light",1,false)
    await frames(5)
    check(city._daybreak == null and city.horizon.material.get_shader_parameter("aperture") < .25,
            "a gentle sky settles immediately, even mid-cue")
    await unload()


func play() -> void:
    options = preload("res://interface/front/preferences.gd").new()
    options.use_window = false
    options.storage = file + ".settings"
    root.add_child(options)
    await tower()
    await square()
    await revisit()
    await quick_reader()
    options.queue_free()
    await drain_audio()
    print("Daybreak · 7 districts, tower, square, quick readers and resume · %d failures" % failures)
    quit(int(failures > 0))
