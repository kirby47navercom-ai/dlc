extends SceneTree
## 펼친 수첩처럼 다른 씬에 들어간 Control도 원본과 내보낸 인스턴스의 배치가 같아야 한다.
var controls := {}
var scenes := PackedStringArray()
var failures := 0


func find_scenes(folder: String) -> void:
    for entry in ResourceLoader.list_directory(folder):
        if entry.begins_with("."):
            continue
        var path := folder.path_join(entry)
        if entry.ends_with("/"):
            if path not in ["res://tests/", "res://docs/", "res://exports/"]:
                find_scenes(path)
        elif entry.ends_with(".tscn"):
            scenes.append(path)


func record_layout(node: Node, path: String) -> void:
    if node is Control:
        var box: Control = node
        controls[path] = [box.offset_left, box.offset_top, box.offset_right, box.offset_bottom,
            box.anchor_left, box.anchor_top, box.anchor_right, box.anchor_bottom,
            box.pivot_offset.x, box.pivot_offset.y]
    for child in node.get_children():
        record_layout(child, path + "/" + child.name)


func compare(expected: Dictionary) -> void:
    for path in expected:
        if not controls.has(path) or expected[path] != controls[path]:
            failures += 1
            if failures <= 8:
                printerr("FAIL layout ", path, " in project ", expected[path], " in pack ", controls.get(path))
    if expected.size() != controls.size():
        failures += 1
        printerr("FAIL control count ", controls.size(), " expected ", expected.size())


func _initialize() -> void:
    var args := OS.get_cmdline_user_args()
    if args.size() != 2 or args[0] not in ["record", "check"]:
        printerr("FAIL expected record or check and a layout file")
        quit(1)
        return
    var baseline: Dictionary
    if args[0] == "record":
        find_scenes("res://")
        scenes.sort()
    else:
        var reference := FileAccess.open(args[1], FileAccess.READ)
        if not reference:
            printerr("FAIL missing layout inventory")
            quit(1)
            return
        baseline = reference.get_var()
        reference.close()
        scenes = baseline.scenes
    for path in scenes:
        var template: PackedScene = load(path)
        if not template:
            printerr("FAIL missing scene ", path)
            failures += 1
            continue
        # Keep the instances out of the tree. No dialogue, timers, saves or tweens run.
        var root_node := template.instantiate()
        record_layout(root_node, path)
        root_node.free()
    if scenes.is_empty() or controls.is_empty():
        printerr("FAIL empty layout inventory")
        quit(1)
        return
    if args[0] == "record":
        var file := FileAccess.open(args[1], FileAccess.WRITE)
        if not file:
            printerr("FAIL writing layout inventory")
            quit(1)
            return
        # Preserve subpixel offsets exactly across the two engine processes.
        file.store_var({"scenes": scenes, "controls": controls})
        file.close()
    else:
        compare(baseline.controls)
    if not failures:
        print("PASS layout ", args[0], " · ", scenes.size(), " scenes, ", controls.size(), " controls")
    quit(int(failures > 0))
