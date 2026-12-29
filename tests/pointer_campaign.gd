extends "res://tests/gamepad_campaign.gd"
## Optional end-to-end run. The controller drives the route. Every experiment,
## including its verification, goes through the visible mouse targets.
## godot --headless --fixed-fps 60 --script res://tests/pointer_campaign.gd

class PointerEvidence:
    extends "res://tests/evidence_input.gd"

    const Mouse := preload("res://tests/pointer_input.gd")
    const Steps := preload("res://tests/observation_steps.gd")
    var actions := 0
    var drops := 0
    var restores := 0
    var gauge
    var tray
    var subject := ""


    func solve_device(lab) -> void:
        trials += 1
        gauge = pages.spread.gauge
        tray = gauge.get_node("Tray")
        subject = "%s/%d %s" % [lab.page.id, lab.slot, lab.kind]
        await host.frames(29)
        if pages.on_site():
            await work_at_scene(lab.page.id)
        elif lab.study:
            await Steps.point(lab, tray, Steps.keys(lab), click_sample)
        elif lab.network:
            await route_light(lab.network)
        elif lab.kind == "overlay":
            await align_layers(lab)
        elif lab.kind == "order":
            await order_strips(lab)
        else:
            await set_readings(lab)
        expect(lab.solved(), "mouse solution " + subject)
        var saved: Dictionary = data.work.get(lab.page.id, {})
        var copy = pages.Lab.new()
        copy.configure(lab.page, lab.slot)
        expect(saved == lab.snapshot(), "journal matches " + subject)
        expect(copy.resume(JSON.parse_string(JSON.stringify(saved))) and copy.solved()
                and copy.snapshot() == saved, "read back " + subject)
        restores += 1
        await press_caption("E")
        await host.frames(5)
        expect(not pages.visible or pages.view != pages.View.LAB or pages.model != lab,
                "verify by mouse " + subject)


    func work_at_scene(id: String) -> void:
        var surface = pages.field_study.surface
        var points := []
        match id:
            "cups":
                points = [surface.places.get_child(0),surface.places.get_child(3)]
            "draft":
                points = [surface.get_node("Film/Track0/Slots/F2"),surface.get_node("Film/Track1/Slots/F3")]
            "roller":
                points = [surface.get_node("Bed/Ticks/T2"),surface.get_node("Print")]
            "punch":
                points = [pages.field_study.link,pages.field_study.replay,surface.cards.get_child(5)]
        for point in points:
            expect(point.is_visible_in_tree(), "hidden target on " + id)
            await Mouse.hit(point)
            actions += 1


    func press_caption(code: String) -> void:
        var commands = pages.field_study.bar if pages.on_site() else pages.spread.commands
        for button in commands.get_children():
            if button.is_visible_in_tree() and button.keys == code:
                await Mouse.hit(button.get_node("Caption"))
                actions += 1
                return
        expect(false, "missing button %s on %s" % [code, subject])


    func click_sample(point: Vector2) -> void:
        await Mouse.send(host, tray.get_global_transform_with_canvas() * point)
        actions += 1


    func click_gauge(point: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
        await Mouse.send(host, gauge.get_global_transform_with_canvas() * point, button)
        actions += 1


    func drag(start: Vector2, delta: Vector2) -> void:
        var transform: Transform2D = gauge.get_global_transform_with_canvas()
        for step in 7:
            var at := transform * (start + delta * step / 6.0)
            if step == 0 or step == 6:
                var button := InputEventMouseButton.new()
                button.button_index = MOUSE_BUTTON_LEFT
                button.position = at
                button.pressed = step == 0
                host.root.push_input(button, true)
            else:
                var move := InputEventMouseMotion.new()
                move.position = at
                move.relative = delta / 6.0
                move.button_mask = MOUSE_BUTTON_MASK_LEFT
                host.root.push_input(move, true)
            await host.frames(2)
        drops += 1


    func route_light(board) -> void:
        for i in board.path.size():
            var cell: int = board.path[i]
            var entry: int = board._side(board.path[i-1], cell) if i > 0 else 0
            var exit_side: int = board._side(cell, board.path[i+1]) if i+1 < board.path.size() else 0
            var center := Vector2(board.cell(cell)) + Vector2(0.5, 0.5)
            for attempt in 4:
                if board.turn(cell, entry) == exit_side:
                    break
                await click_gauge(gauge._start() + center * gauge._unit(),
                        MOUSE_BUTTON_LEFT if i % 2 else MOUSE_BUTTON_WHEEL_DOWN)
            expect(board.turn(cell, entry) == exit_side, "turn cell %d on %s" % [cell, subject])


    func align_layers(lab) -> void:
        for layer in range(lab.values.size() / 3):
            var shift := Vector2(4 - lab.values[layer*3], 4 - lab.values[layer*3+1])
            if not shift.is_zero_approx():
                await drag(gauge.size * 0.5, shift * gauge.sheet_spacing)
            for attempt in 4:
                if lab.layer_ready():
                    break
                await click_gauge(gauge.size * 0.5, MOUSE_BUTTON_WHEEL_DOWN)
            expect(lab.layer_ready(), "align " + subject)
            if (layer+1)*3 < lab.values.size():
                await press_caption("E")
                await host.frames(6)
                expect(lab.plate == layer+1, "next layer " + subject)


    func order_strips(lab) -> void:
        var height: float = gauge.size.y / 4.0
        for i in 4:
            var index: int = lab.values.find(i)
            if index != i:
                await drag(Vector2(gauge.size.x/2, height * (index+0.5)), Vector2(0, (i-index) * height))
            expect(lab.values[i] == i, "insert strip %d on %s" % [i, subject])


    func set_readings(lab) -> void:
        if lab.kind == "film" and not lab.paused:
            await press_caption("R")
            expect(lab.paused, "stop film on first click " + subject)
        for row in 4:
            for step in lab.period:
                var distance := posmod(lab.reference[row] - lab.values[row], lab.period)
                if distance == 0:
                    break
                var x: float = gauge.row_arrows.y if 2*distance <= lab.period else gauge.row_arrows.x
                await click_gauge(Vector2(x, gauge.size.y * (row+0.5) / 4))
            expect(lab.values[row] == lab.reference[row], "reading %d on %s" % [row, subject])


func _initialize() -> void:
    investigate = PointerEvidence.new()
    super._initialize()


func spawn() -> void:
    super.spawn()
    device_name = "controller and mouse"


func districts() -> void:
    await super.districts()
    var pointer := investigate as PointerEvidence
    check(pointer.trials == 50 and pointer.restores == 50 and pointer.drops > 0, "all mouse trials")
    print("PASS ", pointer.trials, " experiments, ", pointer.actions, " clicks and wheel steps, ",
            pointer.drops, " drags, ", pointer.restores, " restored measurements")
