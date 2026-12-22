extends Node
## Warm the real scene dependencies without running a game or touching a save.
## Decode independent media in parallel. A single reader then loads dependent
## resources in order. Only the main thread touches nodes or creates a scene.
signal finished
signal practice_ready
const PRACTICE_END := 0.14
const MAIN := "res://scenes/main.tscn"
const TOWN := "res://scenes/town_session.tscn"
# These enter through GDScript preloads, outside the .tscn dependency graph.
const ROOTS := ["res://growth/film/frames.tres", "res://art/inquiry/bundle.tres",
        "res://casework/files.tres", "res://city/campaign.tscn", MAIN, TOWN]
const MEDIA := ["png", "webp", "svg", "wav", "ogg"]

@export_range(2, 24, 1) var parallel_files := 12
@export_range(2, 12, 1) var frame_budget_ms := 6
@export_file("*.tscn") var actor_scene := "res://actors/detective.tscn"
var actor: PackedScene
var scene: PackedScene
var town: PackedScene
var fraction := 0.0
var done := false
var warm_opening := true
var opening_failed := false
var _seen := {}
var _media := PackedStringArray()
var _queued := PackedStringArray()
var _scenes := PackedStringArray()
var _loaded: Array[Resource] = []
var _limit := 0
var _reader: SceneReader
var _stopping := false


class SceneReader:
    var thread := Thread.new()
    var _lock := Mutex.new()
    var _position := 0
    var _cancelled := false

    func read(files: PackedStringArray) -> Array[Resource]:
        var resources: Array[Resource] = []
        for i in files.size():
            _lock.lock()
            var stop := _cancelled
            _position = i
            _lock.unlock()
            if stop:
                break
            if not ResourceLoader.has_cached(files[i]):
                resources.append(load(files[i]))
        return resources

    func progress() -> int:
        _lock.lock()
        var position := _position
        _lock.unlock()
        return position

    func cancel() -> void:
        _lock.lock()
        _cancelled = true
        _lock.unlock()


func _ready() -> void:
    if ResourceLoader.has_cached(MAIN):
        actor = load(actor_scene) as PackedScene
        scene = load(MAIN) as PackedScene
        town = load(TOWN) as PackedScene
        done = true
        fraction = 1.0
    else:
        _prepare.call_deferred()


func _prepare() -> void:
    await get_tree().process_frame
    # Opening the tutorial must never force a synchronous load of every pose.
    _limit = Time.get_ticks_msec() + frame_budget_ms
    await _visit(actor_scene)
    if not await _batch(0.11, PRACTICE_END):
        return
    actor = load(actor_scene) as PackedScene
    practice_ready.emit()
    await _prepare_scenes(warm_opening)


## Only the first street uses the lever reel and the alley scenery. A
## town session can release them until a new game or an older save needs them.
func leave_opening() -> void:
    scene = null


func can_enter(record: Dictionary = {}) -> bool:
    if not record.get("city", {}).is_empty():
        return town != null
    if not scene and ResourceLoader.has_cached(MAIN):
        scene = load(MAIN) as PackedScene
    if not scene and done and not opening_failed:
        done = false
        fraction = 0.0
        _prepare_scenes.call_deferred(true)
    return scene != null


func _prepare_scenes(include_opening: bool) -> void:
    _limit = Time.get_ticks_msec() + frame_budget_ms
    if town:
        await _visit(MAIN)
    else:
        for file in ROOTS:
            if file != MAIN or include_opening:
                await _visit(file)
    _seen.clear()
    if not await _batch(0.55, 0.99):
        return
    if include_opening:
        scene = load(MAIN) as PackedScene
        opening_failed = scene == null
    if not town:
        town = load(TOWN) as PackedScene
    _loaded.clear()
    fraction = 1.0
    done = true
    finished.emit()


func _batch(media_end: float, scene_end: float) -> bool:
    if _stopping:
        return false
    await _decode(media_end)
    if _stopping:
        return false
    await _read_scenes(scene_end)
    return not _stopping


func _decode(end: float) -> void:
    var start := fraction
    var count := maxi(1, _media.size())
    while not _media.is_empty() or not _queued.is_empty():
        _collect(false)
        while not _media.is_empty() and _queued.size() < parallel_files:
            var index := _media.size() - 1
            var file := _media[index]
            _media.remove_at(index)
            if ResourceLoader.load_threaded_request(file) == OK:
                _queued.append(file)
        fraction = lerpf(start, end, 1.0 - float(_media.size() + _queued.size()) / count)
        await get_tree().process_frame
    fraction = end


func _read_scenes(end: float) -> void:
    var start := fraction
    _reader = SceneReader.new()
    if _reader.thread.start(_reader.read.bind(_scenes.duplicate())) == OK:
        while _reader.thread.is_alive():
            fraction = lerpf(start, end, float(_reader.progress()) / maxi(1, _scenes.size()))
            await get_tree().process_frame
        _loaded.append_array(_reader.thread.wait_to_finish())
    else:
        # A machine without a spare thread can still reach the game.
        _limit = Time.get_ticks_msec() + frame_budget_ms
        for i in _scenes.size():
            if _stopping:
                break
            if not ResourceLoader.has_cached(_scenes[i]):
                _loaded.append(load(_scenes[i]))
            fraction = lerpf(start, end, float(i + 1) / _scenes.size())
            if Time.get_ticks_msec() >= _limit:
                await get_tree().process_frame
                _limit = Time.get_ticks_msec() + frame_budget_ms
    _reader = null
    _scenes.clear()
    fraction = end


func _visit(path: String) -> void:
    if _stopping or _seen.has(path) or ResourceLoader.has_cached(path):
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


func shutdown() -> void:
    # A resource being read may still need the render thread. Keep pumping
    # frames until its owner has collected the result, before asking to quit.
    _stopping = true
    _media.clear()
    if _reader:
        _reader.cancel()
    while _reader or not _queued.is_empty():
        await get_tree().process_frame


func _exit_tree() -> void:
    if _reader and _reader.thread.is_started():
        _reader.cancel()
        _reader.thread.wait_to_finish()
    _collect(true)
