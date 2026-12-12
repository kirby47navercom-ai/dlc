extends SceneTree

func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    var game := preload("res://scenes/main.tscn").instantiate()
    game.get_node("Investigation").save_path = "user://close_test_%d.json" % OS.get_process_id()
    root.add_child(game)
    await create_timer(0.22).timeout
    var music: AudioStreamPlayer = game.get_node("Sound/Station")
    if not music.playing or auto_accept_quit:
        printerr("Audio or window close handler inactive")
        quit(1)
        return
    game.get_node("Sound/Reward").play()
    root.close_requested.emit()
    if music.playing or game.get_node("Sound/Reward").playing:
        printerr("Audio still playing after close request")
        quit(1)
        return
    print("PASS normal window close with multiple active tracks")
    await create_timer(2.0).timeout
    printerr("Close request timed out")
    quit(1)
