extends SceneTree

func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    var actor := preload("res://actors/detective.tscn").instantiate()
    var ground := StaticBody2D.new()
    var shape := CollisionShape2D.new()
    shape.shape = WorldBoundaryShape2D.new()
    ground.add_child(shape)
    root.add_child(ground)
    root.add_child(actor)
    for action in [actor.right_action, actor.left_action]:
        var direction := 1.0 if action == actor.right_action else -1.0
        var start: Vector2 = actor.position
        Input.action_press(action)
        for i in 12:
            await physics_frame
        var forward: Vector2 = actor.get_node("Art").global_transform.x
        if direction * (actor.position.x - start.x) <= 0 or direction * forward.x <= 0:
            printerr("Unexpected movement or facing with ", action)
            quit(1)
            return
        actor.can_move = false
        await physics_frame
        var stopped: Vector2 = actor.position
        for i in 6:
            await physics_frame
        if not actor.position.is_equal_approx(stopped) or absf(actor.position.y) > 1:
            printerr("Could not hold position on floor")
            quit(1)
            return
        Input.action_release(action)
        actor.can_move = true
    print("PASS left, right, facing, movement lock, floor")
    quit()
