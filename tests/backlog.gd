extends SceneTree
## 1화의 밀린 우편. 다섯 통을 줍고 재고 붙이는 과정을 두 언어와 실제 입력으로 끝낸다.
const CaseScene := preload("res://scenes/main.tscn")
const Mouse := preload("res://tests/pointer_input.gd")
const Stage := preload("res://case/investigation.gd").Stage
var game
var book
var mail
var actor
var failures := 0
var photos := 0
var file := "user://backlog_%d.json" % OS.get_process_id()


func _initialize() -> void:
    node_added.connect(preload("res://tests/checkpoint_guard.gd").watch)
    play.call_deferred()


func check(ok: bool, note: String) -> void:
    if not ok:
        failures += 1
        print("FAIL ", note)


func frames(n: int) -> void:
    for i in n:
        await physics_frame


func key(code: Key, down: bool) -> void:
    var event := InputEventKey.new()
    event.physical_keycode = code
    event.keycode = code
    event.pressed = down
    Input.parse_input_event(event)


func tap(code: Key = KEY_E) -> void:
    key(code, true)
    await frames(2)
    key(code, false)
    await frames(3)


func shot(id: String) -> void:
    await frames(24)
    if DisplayServer.get_name() == "headless":
        return
    await RenderingServer.frame_post_draw
    for option in OS.get_cmdline_user_args():
        if option.begins_with("--capture-dir="):
            check(root.get_texture().get_image().save_png(option.trim_prefix("--capture-dir=").path_join("backlog_%s.png" % id)) == OK, "photo")
            photos += 1


func start() -> void:
    game = CaseScene.instantiate()
    book = game.get_node("Investigation")
    book.save_path = file
    root.add_child(game)
    await frames(4)
    mail = game.world.backlog
    actor = game.world.hero


func listen(lines: String) -> void:
    check(game.mode == game.Mode.TALK and game.hud._spoken == lines.get_slice("\n", 0).get_slice("|", 1), "hear " + lines.left(20))
    for i in 20:
        if game.mode != game.Mode.TALK:
            break
        game.hud.finish_line()
        await tap()
    check(game.mode == game.Mode.FIELD, "back on the street")


func stand(spot: Node2D) -> void:
    actor.position = spot.global_position - Vector2(20, 0)
    actor.velocity = Vector2.ZERO
    await frames(12)
    check(game.world.nearby() == spot, "reach " + spot.name)


## 저울이 가운데 서는 추의 자리를 모두 찾는다. 0은 빈자리, 1은 반대쪽, 2는 캡슐 쪽이다.
func settings(board: Node, mass: int) -> Array:
    var out := []
    for a in 3:
        for b in 3:
            for c in 3:
                var sum := mass
                for pair in [[a, 0], [b, 1], [c, 2]]:
                    sum += [0, -1, 1][pair[0]] * board.loads[pair[1]]
                if sum == 0:
                    out.append([a, b, c])
    return out


func written(board: Node) -> void:
    for label: Label in board.find_children("*", "Label", true, false):
        if not label.is_visible_in_tree() or label.text.is_empty():
            continue
        var copy: String = label.tr(label.text) if label.can_auto_translate() else label.text
        var font := label.get_theme_font("font")
        var point := label.get_theme_font_size("font_size")
        for row in copy.split("\n"):
            check(font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x <= label.size.x + 1 or label.get_parent().name == "Command", "width %s: %s" % [label.get_path(), row])
        check(font.get_height(point) * copy.count("\n") + font.get_height(point) <= label.size.y + 8, "height %s: %s" % [label.get_path(), copy])


func pick_up(language: int) -> void:
    for i in mail.SITES.size():
        var spot: Node2D = mail.get_node(NodePath(mail.SITES[i]))
        check(spot.visible, "waiting " + spot.name)
        if spot.name == &"Runaway":
            # 걸어서 다가가면 달아나고, 달리면 잡힌다.
            actor.position = spot.global_position - Vector2(300, 0)
            await frames(10)
            var from: float = spot.position.x
            key(KEY_D, true)
            await frames(50)
            check(spot.position.x > from and not mail.nearby(actor.global_position), "a walk only drives it away")
            if language == 0:
                await shot("run")
            key(KEY_SHIFT, true)
            for n in 240:
                if mail.nearby(actor.global_position) == spot:
                    break
                await physics_frame
            await tap()
            key(KEY_D, false)
            key(KEY_SHIFT, false)
        else:
            await stand(spot)
            if spot.name == &"Drain":
                await tap()
                check(not mail.has(1 << i), "crouch first")
                key(KEY_S, true)
                await frames(12)
            await shot("find_%d_%d" % [language, i])
            await tap()
            key(KEY_S, false)
        await listen(game.text.mail_found[i])
        check(mail.has(1 << i) and not spot.visible, "collected " + spot.name)


func sort(language: int) -> void:
    var scale: Node2D = mail.get_node("Scale")
    await stand(scale)
    await tap()
    await listen(game.text.mail_scale)
    await tap()
    var board: Node = mail.balance
    check(game.mode == game.Mode.WEIGH and board.visible, "open the scale")
    written(board)
    await shot("board_%d" % language)
    await tap(KEY_F)
    check(board._line == game.text.mail_empty, "no empty shake")
    var samples := {}
    await tap(KEY_S)
    await tap()
    check("감으로" in board._line, "no guessing before weighing")
    await tap(KEY_W)
    for i in board.masses.size():
        await Mouse.send(self, board._capsules[i].get_global_transform_with_canvas() * (board._capsules[i].size * 0.5))
        check(board.held == i, "load capsule %d by mouse" % i)
        var way: Array = settings(board, board.masses[i])[0]
        while board.row != board.Row.WEIGHTS:
            await tap(KEY_W)
        while board.column:
            await tap(KEY_A)
        for w in 3:
            while board.sides[w] != way[w]:
                await tap()
            await tap(KEY_D)
        check(board.difference() == 0 and board._weighed(i), "weigh %d" % i)
        if i == 2:
            for candidate in [2, 4]:
                var blind: Control = board._labels[board.tag_order.find(candidate)]
                await Mouse.send(self, blind.get_global_transform_with_canvas() * (blind.size * 0.5))
                check(board._line == game.text.mail_listen and not board._tagged(i) and not board._heard(i), "cannot probe the two equal tags blindly")
        var muted := AudioServer.get_bus_index(&"Effects")
        var was_muted := AudioServer.is_bus_mute(muted)
        if language == 1:
            AudioServer.set_bus_mute(muted, true)
        await tap(KEY_F)
        AudioServer.set_bus_mute(muted, was_muted)
        check(board._line == game.text.mail_shake[i], "shake %d" % i)
        var speaker: AudioStreamPlayer = board.get_node("Desk/Contents")
        check(speaker.bus == &"Effects", "volume follows effects")
        var sample := speaker.stream as AudioStreamWAV
        var strip = board._capsules[i].get_node("Print")
        check(sample != null and not sample.stereo and sample.format == AudioStreamWAV.FORMAT_16_BITS, "readable mono track")
        check(strip.visible and strip.sample == sample and Array(strip.peaks).max() == 1.0, "ink corresponds to heard sample")
        check(not samples.has(sample.resource_path), "individual recording")
        samples[sample.resource_path] = strip.peaks
        written(board)
        await shot("weigh_%d_%d" % [language, i])
        # 틀린 꼬리표를 먼저 붙인다. 같은 무게의 통은 소리가 다르다고 말한다.
        for other in board.masses.size():
            if other != i and not board._tagged(other):
                board.row = board.Row.TAGS
                board.column = board.tag_order.find(other)
                board._print()
                await tap()
                check(board._line == game.text.mail_wrong[int(board.masses[other] == board.masses[i])], "why %d is not %d" % [other, i])
                check(not board._tagged(i) and board.held == i, "a wrong tag costs nothing")
        written(board)
        if i == 2:
            await shot("wrong_%d" % language)
            # 도중에 닫고 다시 읽어도 재어 둔 무게와 붙인 꼬리표가 남는다.
            await tap(KEY_ESCAPE)
            check(game.mode == game.Mode.FIELD and not board.visible, "leave the scale")
            var kept: int = mail.bits()
            game.queue_free()
            await frames(4)
            await start()
            check(mail.bits() == kept, "resume the sorting")
            await tap()
            await stand(mail.get_node("Scale"))
            await tap()
            board = mail.balance
            for command in [KEY_H, KEY_H]:
                await tap(command)
                written(board)
            check(board._line == game.text.mail_hints[1], "two hints")
            await Mouse.send(self, board._capsules[i].get_global_transform_with_canvas() * (board._capsules[i].size * 0.5))
            check(board._heard(i) and board._capsules[i].get_node("Print").visible and board._labels[board.tag_order.find(4)].get_node("Pencil").visible, "comparison survives reload")
        if i == 4:
            var glass: PackedFloat32Array = samples["res://audio/parcels/glass.wav"]
            var paper: PackedFloat32Array = samples["res://audio/parcels/paper.wav"]
            var active := func(w): return w > 0.25
            check(Array(glass).filter(active).size() * 2 < Array(paper).filter(active).size(), "short clinks and long rustle differ with audio muted")
        var label: Control = board._labels[board.tag_order.find(i)]
        await Mouse.send(self, label.get_global_transform_with_canvas() * (label.size * 0.5))
        check(board._tagged(i), "tag %d" % i)
    var before := Vector2i(book.stamps, book.xp)
    await listen(game.text.mail_done)
    check(mail.has(mail.DONE) and before.x > 0, "finished")
    await shot("shelf_%d" % language)
    await tap()
    await listen(game.text.mail_after)
    check(before == Vector2i(book.stamps, book.xp), "paid once")


func play() -> void:
    var prefs = preload("res://interface/front/preferences.gd").new()
    prefs.storage = file + ".settings"
    prefs.use_window = false
    root.add_child(prefs)
    for language in 2:
        prefs.change("type_size", 2 * language, false)
        prefs.change("locale", language, false)
        await start()
        check(not mail.get_node("Awning").visible and mail.nearby(mail.get_node("Awning").position) == null, "nothing before the release")
        var seed: RefCounted = book.growth
        seed.earn(60, 700)
        seed.unlock_old(["MOV_BASE", "UI_LENS", "UI_RING", "SYS_PRESS", "GFX_01", "GFX_02", "GFX_03", "GFX_04", "ANI_01"])
        seed.research.inherit_until(1)
        book.evidence = 31
        book.solved = 7
        book.stage = Stage.RELEASED
        book.save_at(3480)
        game.queue_free()
        await frames(4)
        await start()
        check(book.stage == Stage.RELEASED and game.mode == game.Mode.RESUME, "an older released save opens")
        await tap()
        await pick_up(language)
        await sort(language)
        game.queue_free()
        await frames(4)
        for tail in ["", ".bak"]:
            DirAccess.remove_absolute(ProjectSettings.globalize_path(file + tail))
    prefs.queue_free()
    var until := Time.get_ticks_msec() + 250
    while Time.get_ticks_msec() < until:
        OS.delay_msec(2)
        await process_frame
    print("Backlog · %d captures, %d failures" % [photos, failures])
    quit(1 if failures else 0)
