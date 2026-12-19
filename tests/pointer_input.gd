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
