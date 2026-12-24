extends SceneTree
## --headless --fixed-fps 60 --script res://tests/chain_fx.gd
## A live viewport with no campaign controller or save file. With a renderer,
## append -- --capture-dir=res://.godot for frames of each restoration tier.

class Field extends Node2D:
    enum Mode { FIELD, TALK }
    var mode := Mode.FIELD
    var hero = preload("res://actors/detective.tscn").instantiate()
    var owl = preload("res://actors/companion.tscn").instantiate()
    var street = preload("res://city/streets/station.tscn").instantiate()
    var hud := {"prompt": Label.new()}

var field := Field.new()
var state := preload("res://growth/state.gd").new()
var fx = preload("res://growth/world/Visuals.tscn").instantiate()
var capture := ""
var failed := false


func _initialize() -> void:
    for argument in OS.get_cmdline_user_args():
        if argument.begins_with("--capture-dir="):
            capture = argument.trim_prefix("--capture-dir=")
    _run.call_deferred()


func _check(ok: bool, message: String) -> void:
    if not ok:
        failed = true
        push_error(message)


func _frame(name: String) -> void:
    if not capture.is_empty():
        await RenderingServer.frame_post_draw
        var path := capture.path_join("chain-" + name + ".png")
        _check(root.get_texture().get_image().save_png(path) == OK, "capture " + path)


func _check_catch_layout(patch, card: Control) -> void:
    var action: Control = field.hud.prompt
    var rest := card.position
    var owl: Vector2 = field.owl.position
    action.size = Vector2(346, 62)
    action.position = rest + Vector2(80, -28)
    action.show()
    patch.follow()
    _check(card.position.x == rest.x and card.get_global_rect().end.y + patch.prompt_gap <= action.position.y,
            "high-five sits above a wide witness prompt")
    for side: float in [30.0, 1224.0]:
        action.position = Vector2(side, 114)
        field.owl.position = Vector2(side + 173.0, 126.0 + patch.catch_height)
        patch.follow()
        _check(not action.get_global_rect().grow(8.0).intersects(card.get_global_rect())
                and root.get_visible_rect().encloses(card.get_global_rect()) and card.position.y >= 114,
                "high platform leaves both actions visible near the viewport edge")
    field.owl.position = owl
    action.hide()
    patch.follow()
    _check(card.position == rest, "high-five follows Otto again on the open street")


func _run() -> void:
    root.add_child(field)
    for part in [field.street, field.hero, field.owl, field.hud.prompt,
            preload("res://growth/raw/Prototype.tscn").instantiate(), fx]:
        field.add_child(part)
    field.get_node("Prototype").hide()
    field.hud.prompt.hide()
    field.hero.position = Vector2(725,772)
    field.hero.set_physics_process(false)
    field.owl.position = Vector2(594,527)
    var camera := Camera2D.new()
    camera.name = "Follow"
    camera.enabled = false
    camera.limit_right = 6400
    field.hero.add_child(camera)
    fx.bind(field, state, 1)
    var patch: CanvasLayer = fx.get_node("Patch")
    var sound := patch.get_node("Sound")
    var scan := patch.get_node("Scan")
    var aura := patch.get_node("Aura")
    var prompt := patch.get_node("Catch")
    var scale := Engine.time_scale
    _check(not patch.visible and not scan.visible, "loading starts clean")
    fx.reward()
    field.hero.dashed.emit()
    _check(not sound.get_node("Chime").playing and not sound.get_node("Steam").playing, "rank 1 silence")
    state.xp = state.levels[1]
    fx.refresh()
    _check(scan.visible and scan.material.get_shader_parameter("previous_rate") == 6.0, "6 → 12 reveal")
    field.hero.dashed.emit()
    _check(not sound.get_node("Steam").playing, "rank 2 has no movement sound")
    await create_timer(.66).timeout
    _check(not scan.visible, "scan terminates")
    state.xp = state.levels[2]
    fx.refresh()
    _check(not scan.visible, "same rate leaves frame alone")
    field.hero.dashed.emit()
    _check(sound.get_node("Steam").playing, "movement sound unlocked")
    state.owned.MOV_AGILE = true
    fx.patch("MOV_AGILE")
    _check(scan.material.get_shader_parameter("tier") == 0 and sound.get_node("Windup").playing, "brass and clock")
    await create_timer(.30).timeout
    await _frame("brass")
    state.owned.MOV_BASE = true
    fx.patch("MOV_BASE")
    _check(scan.material.get_shader_parameter("tier") == 1 and sound.get_node("Bloom").playing, "essential chord")
    _check(patch.get_node("Impression").visible, "spring pop on the companion")
    await create_timer(.27).timeout
    await _frame("wave")
    state.owned.MOV_DASH = true
    fx.patch("MOV_AGILE")
    _check(scan.material.get_shader_parameter("tier") == 1, "synergy chord")
    await create_timer(.03).timeout
    state.owned.GFX_01 = true
    fx.refresh()
    fx.patch("GFX_01")
    _check(scan.material.get_shader_parameter("tier") == 2 and patch.get_node("Copy").visible, "wipe takes priority")
    _check(not patch.get_node("Impression").visible, "replacing a wave clears its gear")
    _check(scan.material.get_shader_parameter("previous_block") == state.CATALOG.pixels[0], "prior resolution")
    await create_timer(.30).timeout
    _check(scan.visible, "older tween cannot hide a new wipe")
    await _frame("wipe")
    await create_timer(.36).timeout
    _check(not scan.visible and not patch.get_node("Copy").visible, "no stale backbuffer")
    for i in 3:
        state.reward(["patrol", "mail", "inspect"][i])
        fx.reward()
        var player: AudioStreamPlayer = sound.get_node("Chime")
        _check(player.playing and is_equal_approx(player.pitch_scale, [1., 1.12, 1.25][i]), "chain chime %d" % i)
        _check(aura.visible and aura.material.get_shader_parameter("chain") == i+1, "gear step %d" % i)
        await _frame("aura%d" % (i+1))
    var tick := sound.get_node("Tick")
    state.runs.chain_time = 10.01
    fx.chain_tick()
    _check(not tick.playing, "no early tick")
    state.tick(.02)
    fx.chain_tick()
    _check(tick.playing, "crossing 10s")
    tick.stop()
    fx.reward() # A bonus pickup inside the warning window should not retrigger it.
    state.tick(.49)
    fx.chain_tick()
    _check(not tick.playing and aura.modulate.a < .5, "one tick, ongoing pulse")
    var duration: float = state.CATALOG.high_five_seconds
    fx.chain_tick(duration)
    fx.chain_tick(duration - .11)
    _check(prompt.visible and patch.get_node("Fragment").visible, "auto-collection arrives")
    await _frame("arrival")
    fx.chain_tick(duration * .5)
    _check(not patch.get_node("Fragment").visible and is_equal_approx(prompt.get_node("Time").value, .5), "timer ratio")
    _check_catch_layout(patch, prompt)
    field.mode = Field.Mode.TALK
    await process_frame
    await process_frame
    _check(not prompt.visible and not aura.visible, "dialogue hides feedback")
    field.mode = Field.Mode.FIELD
    state.tick(10.)
    fx.chain_tick()
    _check(not aura.visible and not prompt.visible, "expire and remove all")
    state.reward("mail")
    fx.reward()
    state.runs.chain_time = 9.
    fx.chain_tick()
    _check(tick.playing, "next run warns again")
    fx.bind(field, state, 1)
    _check(field.hero.dashed.get_connections().size() == 1 and not tick.playing, "no duplicate dash or leaked sound")
    fx.chain_tick()
    _check(not tick.playing, "same chain across travel keeps warning latch")
    _check(is_equal_approx(scale, Engine.time_scale), "clock untouched")
    field.queue_free()
    # The dummy audio mixer drains its queue in wall time, even with --fixed-fps.
    var until := Time.get_ticks_msec() + 220
    while Time.get_ticks_msec() < until:
        OS.delay_msec(3)
        await process_frame
    if not failed:
        print("chain_fx OK   3 patches, FPS, timer latch, high-five, movement and chain chimes")
    quit(1 if failed else 0)
