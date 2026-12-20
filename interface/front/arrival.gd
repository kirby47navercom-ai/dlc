extends Node
## Warm the real scene dependencies without running a game or touching a save.
## Image and sound imports can decode in parallel. Scripts/resources and nested
## scenes stay on the main thread, in dependency order and split across frames.
signal finished
const MAIN := "res://scenes/main.tscn"
const TOWN := "res://scenes/town_session.tscn"
# These enter through GDScript preloads, outside the .tscn dependency graph.
const ROOTS := ["res://growth/film/frames.tres", "res://art/inquiry/bundle.tres",
        "res://casework/files.tres", "res://city/campaign.tscn", MAIN]
const MEDIA := ["png", "webp", "svg", "wav", "ogg"]

@export_range(2, 24, 1) var parallel_files := 12
@export_range(2, 12, 1) var frame_budget_ms := 6
var scene: PackedScene
var town: PackedScene
var fraction := 0.0
var done := false
var _seen := {}
var _media := PackedStringArray()
var _queued := PackedStringArray()
var _scenes := PackedStringArray()
var _loaded: Array[Resource] = []
var _limit := 0


func _ready() -> void:
    if ResourceLoader.has_cached(MAIN):
        scene = load(MAIN) as PackedScene
        town = load(TOWN) as PackedScene
        done = true
        fraction = 1.0
    else:
        _prepare.call_deferred()


func _prepare() -> void:
    await get_tree().process_frame
    _limit = Time.get_ticks_msec() + frame_budget_ms
    for file in ROOTS:
        await _visit(file)
    _seen.clear()
    var count := maxi(1, _media.size())
    while not _media.is_empty() or not _queued.is_empty():
        _collect(false)
        while not _media.is_empty() and _queued.size() < parallel_files:
            var index := _media.size() - 1
            var file := _media[index]
            _media.remove_at(index)
            if ResourceLoader.load_threaded_request(file) == OK:
                _queued.append(file)
        fraction = 0.55 * (1.0 - float(_media.size() + _queued.size()) / count)
        await get_tree().process_frame
    _limit = Time.get_ticks_msec() + frame_budget_ms
    for i in _scenes.size():
        var file := _scenes[i]
        if not ResourceLoader.has_cached(file):
            _loaded.append(load(file))
        fraction = 0.55 + 0.44 * (i + 1) / _scenes.size()
        if Time.get_ticks_msec() >= _limit:
            await get_tree().process_frame
            _limit = Time.get_ticks_msec() + frame_budget_ms
    scene = load(MAIN) as PackedScene
    town = load(TOWN) as PackedScene
    _loaded.clear()
    _scenes.clear()
    fraction = 1.0
    done = true
    finished.emit()


func _visit(path: String) -> void:
    if _seen.has(path) or ResourceLoader.has_cached(path):
        return
    _seen[path] = true
    var extension := path.get_extension()
    if extension in MEDIA:
        _media.append(path)
        return
    if extension not in ["tscn","tres","scn","res"]:
        return
    if Time.get_ticks_msec() >= _limit:
        await get_tree().process_frame
        _limit = Time.get_ticks_msec() + frame_budget_ms
    for dependency in ResourceLoader.get_dependencies(path):
        var file := dependency.split("::")[-1]
        if file.begins_with("uid://"):
            file = ResourceUID.get_id_path(ResourceUID.text_to_id(file))
        if file.begins_with("res://"):
            await _visit(file)
    _scenes.append(path)


func _collect(exiting: bool) -> void:
    for file in _queued.duplicate():
        if not exiting and ResourceLoader.load_threaded_get_status(file) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
            continue
        _loaded.append(ResourceLoader.load_threaded_get(file))
        _queued.erase(file)


func _exit_tree() -> void:
    _collect(true)
