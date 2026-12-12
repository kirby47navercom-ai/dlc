extends SceneTree
## godot --headless --fixed-fps 60 --script res://city/machines/test_devices.gd
## 그래픽 모드에서 마지막에 -- capture 를 붙이면 장치별 화면을 user://에 보관한다.

const INPUTS := {
    "board": [KEY_D, KEY_RIGHT, KEY_E],
    "rail": [KEY_RIGHT, KEY_E],
    "scale": [KEY_D, KEY_E, KEY_A, KEY_E],
    "type0": [KEY_D, KEY_E],
    "type1": [KEY_A, KEY_ENTER],
    "type2": [KEY_D, KEY_E],
    "lens0": [KEY_D, KEY_E],
    "lens1": [KEY_LEFT, KEY_E],
    "lens2": [KEY_D, KEY_E],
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
        await RenderingServer.frame_post_draw
        var screen := root.get_texture().get_image()
        screen.resize(960, 540, Image.INTERPOLATE_LANCZOS)
        screen.save_jpg("user://machine_" + id + ".jpg", 0.94)


func _exercise() -> void:
    machine = load("res://city/machines/Machines.tscn").instantiate()
    root.add_child(machine)
    machine.finished.connect(func(id: String, success: bool):
        results.append(id + ("+" if success else "-")))
    machine.sound.connect(func(id: StringName): cues.append(id))
    _expect(not machine.visible, "Startup")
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
        machine.open_device(id)
        await _capture(id)
        _press(KEY_X if id == "reverse" else KEY_E)
        _expect(cues.back() == &"error" and machine.visible, id + " wrong answer")
        if id == "reverse":
            await create_timer(1.5).timeout
            await _capture("gold")
        for key: Key in INPUTS[id]:
            _press(key)
            if cues.back() == &"reveal":
                await _capture("loaded")
                _press(KEY_E)
                _expect(cues.back() == &"error", "second load wrong")
        _expect(cues.back() == &"success", id + " success")
        _press(KEY_ESCAPE)
        await create_timer(0.59).timeout
        _expect(results == [id + "-", id + "+"] and not machine.visible, id + " complete")
    machine.open_device("board", 2)
    _press(KEY_ENTER)
    await create_timer(0.59).timeout
    _expect(results.back() == "board+", "Initial selection")
    print("Machine tests: %d devices, %d failures" % [INPUTS.size(), failures])
    quit(1 if failures else 0)
