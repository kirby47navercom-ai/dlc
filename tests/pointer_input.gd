extends RefCounted
## Exercise real Control hit testing, including canvas transforms. Keep OS
## coordinates and the player's mouse untouched, even in a rendered run.
static func center(item: Control) -> Vector2:
    return item.get_global_transform_with_canvas() * (item.size * 0.5)


static func send(tree: SceneTree, at: Vector2, which := MOUSE_BUTTON_LEFT) -> void:
    var motion := InputEventMouseMotion.new()
    motion.position = at
    motion.relative = Vector2(20, 15)
    tree.root.push_input(motion, true)
    await tree.process_frame
    await tree.process_frame
    for down in [true, false]:
        var event := InputEventMouseButton.new()
        event.position = at
        event.button_index = which
        event.pressed = down
        tree.root.push_input(event, true)
        for frame in 3:
            await tree.process_frame


static func hit(item: Control, which := MOUSE_BUTTON_LEFT) -> void:
    await send(item.get_tree(), center(item), which)


## An up-event can be lost outside the window. A later one must not
## commit the cursor's new position after the free motion.
static func missed_release(tree: SceneTree, slider: HSlider, blur := false) -> float:
    var origin := center(slider)
    var delta := Vector2(slider.size.x * 0.30, 0)
    var key := InputEventMouseButton.new()
    key.button_index = MOUSE_BUTTON_LEFT
    key.position = origin - delta
    key.button_mask = MOUSE_BUTTON_MASK_LEFT
    key.pressed = true
    tree.root.push_input(key, true)
    await tree.process_frame
    var motion := InputEventMouseMotion.new()
    motion.position = origin
    motion.relative = delta
    motion.button_mask = MOUSE_BUTTON_MASK_LEFT
    tree.root.push_input(motion, true)
    await tree.process_frame
    var held := slider.value
    if blur:
        tree.root.focus_exited.emit()
        await tree.process_frame
        tree.root.focus_entered.emit()
    motion.position = origin + delta
    motion.button_mask = 0
    tree.root.push_input(motion, true)
    await tree.process_frame
    key.position = motion.position
    key.button_mask = 0
    key.pressed = false
    tree.root.push_input(key, true)
    await tree.process_frame
    return held


static func drag(tree: SceneTree, points: PackedVector2Array, finish_on_release := false) -> void:
    assert(points.size() >= 2)
    var down := InputEventMouseButton.new()
    down.position = points[0]
    down.button_index = MOUSE_BUTTON_LEFT
    down.button_mask = MOUSE_BUTTON_MASK_LEFT
    down.pressed = true
    tree.root.push_input(down, true)
    await tree.process_frame
    for i in range(1, points.size()):
        if finish_on_release and i == points.size() - 1:
            # A stationary hover update arrives without a mask. Only the
            # up-event below supplies the actual end of this drag.
            var hover := InputEventMouseMotion.new()
            hover.position = points[i - 1]
            tree.root.push_input(hover, true)
            await tree.process_frame
            break
        var move := InputEventMouseMotion.new()
        move.position = points[i]
        move.relative = points[i] - points[i - 1]
        move.button_mask = MOUSE_BUTTON_MASK_LEFT
        tree.root.push_input(move, true)
        await tree.process_frame
    var up := InputEventMouseButton.new()
    up.position = points[-1]
    up.button_index = MOUSE_BUTTON_LEFT
    tree.root.push_input(up, true)
    for i in 3:
        await tree.process_frame
