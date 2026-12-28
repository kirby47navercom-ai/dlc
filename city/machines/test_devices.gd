extends SceneTree
## godot --headless --fixed-fps 60 --script res://city/machines/test_devices.gd
## 그래픽 모드에서 마지막에 -- capture 를 붙이면 장치별 화면을 user://에 보관한다.

class Campaign extends Node:
    var state := {"v0.1": true}


const INPUTS := {
    "board": [KEY_D, KEY_RIGHT, KEY_E],
    "rail": [KEY_RIGHT, KEY_E],
    "scale": [KEY_E, KEY_E, KEY_E],
    "type0": [KEY_D, KEY_E],
    "type1": [KEY_A, KEY_ENTER],
    "type2": [KEY_D, KEY_KP_ENTER, KEY_E],
    "lens0": [KEY_D, KEY_E],
    "lens1": [KEY_LEFT, KEY_E],
    "lens2": [KEY_LEFT, KEY_E],
    "reverse": [KEY_X],
}

var machine: CanvasLayer
var results: Array[String]
var cues: Array[StringName]
var failures := 0


func _initialize() -> void:
    _exercise.call_deferred()


func _expect(ok: bool, description: String) -> void:
    if not ok:
        push_error(description)
        failures += 1


func _press(key: Key, down := true, echo := false) -> void:
    var event := InputEventKey.new()
    event.pressed = down
    event.echo = echo
    event.physical_keycode = key
    machine.handle_key(event)


func _capture(id: String) -> void:
    if "capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
        if id in INPUTS:
            await create_timer(machine.entry_time + 0.02).timeout
        await RenderingServer.frame_post_draw
        var screen := root.get_texture().get_image()
        screen.resize(960, 540, Image.INTERPOLATE_LANCZOS)
        screen.save_jpg("user://machine_" + id + ".jpg", 0.94)


func _exercise() -> void:
    machine = load("res://city/machines/Machines.tscn").instantiate()
    var host := Campaign.new()
    root.add_child(host)
    host.add_child(machine)
    machine.finished.connect(func(id: String, success: bool):
        results.append(id + ("+" if success else "-")))
    machine.sound.connect(func(id: StringName): cues.append(id))
    _expect(not machine.visible, "Startup")
    var console: Control = machine.get_node("Console")
    var rest := console.position
    machine.open_device("board")
    _expect(console.position == rest and console.modulate.a == 1 and not machine.is_processing(),
        "unrestored device is still")
    _press(KEY_ESCAPE)
    host.state = {"UI_GUIDE": true, "GFX_03": true, "GFX_04": true, "GFX_06": true}
    machine.open_device("board")
    _expect(console.position.y == rest.y + machine.entry_lift and console.modulate.a == 0,
        "device enters from below")
    _press(KEY_D)
    _expect(machine._cursor == 1, "input during arrival")
    var board := console.get_node("Board")
    var first: String = board.get_node("Slip/Transfer/FirstTime").text
    var second: String = board.get_node("Slip/Transfer/SecondTime").text
    var minutes := second.get_slice(":",1).to_int() - first.get_slice(":",1).to_int()
    var row := machine.get_node("Programs/board")
    _expect(row.options == PackedStringArray(["1","3","6","7","9","10"]), "all intervals are plausible")
    _expect(minutes == 6 and row.options[row.answer].to_int() == minutes, "use freight times, not the ten-minute stop")
    _expect(board.get_node("Arrival/Value").text == "3", "flip wait time instead of the hour")
    _expect(not ("6분" in row.clue + row.question), "no early duration hint")
    await process_frame
    _press(KEY_ESCAPE)
    _expect(console.position == rest and console.modulate.a == 1, "cancel resets entrance")
    for id: String in INPUTS:
        results.clear()
        cues.clear()
        machine.open_device(id)
        _press(KEY_ESCAPE, false)
        _press(KEY_ESCAPE, true, true)
        _expect(machine.visible and results.is_empty(), id + " ignored events")
        _press(KEY_ESCAPE)
        _press(KEY_E)
        _expect(results == [id + "-"] and not machine.visible, id + " cancel")
        _expect(console.position == rest and console.modulate.a == 1.0, id + " no partial pose")
        machine.open_device(id)
        var reverse := id == "reverse"
        var guide := machine.get_node("Console/Instructions")
        _expect(guide.visible and guide.get_node("Adjust").visible == (id not in ["reverse","scale"]), id + " controls")
        _expect(guide.get_node("Accept/Caps/First/Top/Glyph").text == ("X" if reverse else "E"), id + " confirm key")
        await _capture(id)
        # The original edition is already under the middle axis. Select
        # the cap for the mistake, then return to the first socket.
        if id == "lens1":
            _press(KEY_RIGHT)
        if id != "scale":
            _press(KEY_X if id == "reverse" else KEY_E)
            _expect(cues.back() == &"error" and machine.visible, id + " wrong answer")
        if id == "reverse":
            await create_timer(machine.sweep_duration * 0.5 - machine._sweep).timeout
            await _capture("gold")
        for key: Key in INPUTS[id]:
            _press(key)
            if id=="type2" and key==KEY_KP_ENTER:
                _expect(machine.chase.visible and not machine._busy and results==[id+"-"],"the form locks before it prints")
                _expect(machine.chase.ink.visible_ratio==0.0 and not guide.get_node("Adjust").visible,"paper waits for the operator")
                _press(KEY_E,true,true)
                _expect(not machine._busy,"key repeat cannot send the extra to press")
            if cues.back() == &"reveal":
                _expect(guide.get_node("Accept/Caption").text == machine.get_node("Programs/load").accept,
                    "scale second step")
                await _capture("loaded")
            if id == "scale" and machine._covered and not machine._busy:
                _expect(machine.get_node("Console/Scale/Evidence").visible, "the outline fits around the smaller lead")
                await create_timer(0.36).timeout
                await _capture("outline")
        _expect(cues.back() == &"fit", id + " success")
        _expect(not guide.visible and machine._busy and not machine.has_node("Console/Success"),id + " no success badge")
        var train: TextureRect = machine.get_node("Console/Rail/Train")
        var start_x := train.position.x
        # Inspect the train after the switch has locked and the train has
        # reached its stop. A capture can start the tween one tick later.
        var phase := 0.62 if id == "rail" else 0.37
        var delay: float = machine.chase.print_time if id=="type2" else machine.success_duration
        await create_timer(delay * phase).timeout
        _expect(machine.visible and machine._busy, id + " answer held")
        match id:
            "rail":
                var stop: Control = machine.get_node("Console/Rail/Stop%d" % machine._cursor)
                var gap := stop.position.x - train.get_rect().end.x
                _expect(train.position.x > start_x+20 and gap >= 1.0 and gap <= 7.0,
                    "train brakes beside the selected stop")
            "board": _expect(machine.get_node("Console/Board/Arrival/Value").scale.y < 0.95, "flip time")
            "scale":
                var pans = machine.get_node("Console/Scale/Balance")
                _expect(pans.progress > 0.5 and pans.rotation == 0.0, "right pan settles on a fixed base")
            "reverse": _expect(machine.get_node("Console/Reverse/Seal").scale.x < 0.4,"stamp falls off")
            "type2":
                _expect(machine.chase.die.progress>.99 and machine.chase.ink.visible_ratio<1.0, "the lever drops before the ink appears")
                _expect(machine.get_node("Console/Press/Roller").progress>0.0, "the roller advances on the final impression")
            "type0","type1":
                _expect(machine.get_node("Console/Press/Selected").position.y < machine._press_rest, "type strikes paper")
                _expect(machine.get_node("Console/Press/Roller").progress > 0.0, "press advances the paper")
            _:
                _expect(machine.get_node("Console/Lens/Evidence").visible, "evidence enters lens")
                _expect(machine.get_node("Console/Lens/Projection").progress > 0.0, "brass rings turn")
        _press(KEY_ESCAPE)
        await create_timer(delay*0.79).timeout
        _expect(is_equal_approx(start_x,train.position.x) and machine.get_node("Console/Board/Arrival/Value").scale.y == 1.0, "restored after " + id)
        _expect(results == [id + "-", id + "+"] and not machine.visible, id + " complete")
    machine.assisted = true
    machine.backups = 1
    machine.open_device("reverse")
    _expect(machine.get_node("Console/Reverse/Axis/Window").scale.x > 1.0, "assist expands target")
    var indicator: Label = machine.get_node("Console/Reverse/Beat")
    var before := indicator.text
    _press(KEY_X)
    _expect(indicator.text != before, "spent backup clears indicator")
    _expect(machine.backups == 0 and cues.back() == &"reveal", "backup intercepts early stamp")
    _press(KEY_ESCAPE)
    machine.backups = 2
    machine.open_device("reverse")
    _expect("2회" in indicator.text, "Case and level protection stack")
    _press(KEY_X)
    _expect("1회" in indicator.text and machine.backups == 1, "Use one charge")
    _press(KEY_X)
    _expect(machine.backups == 0 and machine.visible, "Second interception keeps device open")
    _press(KEY_ESCAPE)
    machine.assisted = false
    machine.open_device("reverse")
    _expect(is_equal_approx(machine.get_node("Console/Reverse/Axis/Window").scale.x, 1.0), "reset target")
    _press(KEY_ESCAPE)
    machine.open_device("board", 2)
    _press(KEY_ENTER)
    await create_timer(0.59).timeout
    _expect(results.back() == "board+", "Initial selection")
    print("Machine tests: %d devices, %d failures" % [INPUTS.size(), failures])
    quit(1 if failures else 0)
