extends Node
## 수첩에서 잠시 머문 한 기록만 준비한다. 장면 스크립트는 메인 스레드에서 읽는다.
@export_range(0.0, 0.4, 0.01, "suffix:s") var dwell := 0.08
var _delay := 0.0
var _room := ""
var _film := ""
var _scheduled := false
var _loading := PackedStringArray()
var _textures := {}


func _ready() -> void:
    set_process(false)


func prepare(room: String = "", film: String = "") -> void:
    if room == _room and film == _film: return
    _room = room
    _film = film
    _textures.clear()
    _scheduled = not room.is_empty() or not film.is_empty()
    _delay = dwell if room else 0.0
    set_process(not _loading.is_empty() or _scheduled)


func _queue(path: String) -> void:
    if path in _loading or _textures.has(path):
        return
    # The headless dummy renderer can lose a texture RID when worker
    # threads initialize several images together. Keep the same dwell,
    # selection and cache lifetime, but load on the main thread there.
    if DisplayServer.get_name() == "headless":
        var image := ResourceLoader.load(path, "Texture2D")
        if image:
            _textures[path] = image
        return
    if ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
        _loading.append(path)


func _collect(wait: bool) -> void:
    for path in _loading.duplicate():
        if not wait and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
            continue
        var file := ResourceLoader.load_threaded_get(path)
        _loading.erase(path)
        # A newer selection waits for the old batch. Never keep its results.
        if file and not _scheduled and (_room or _film):
            _textures[path] = file


func _process(delta: float) -> void:
    _delay = maxf(0.0, _delay - delta)
    _collect(false)
    if not _loading.is_empty(): return
    if _scheduled:
        if _delay > 0.0: return
        _scheduled = false
        if _film: _queue(_film)
        if _room:
            # Source scenes use paths. Exported scenes include a UID and type before the path.
            for dependency in ResourceLoader.get_dependencies(_room):
                var path: String = dependency.rsplit("::", true, 1)[-1]
                if path.get_extension() in ["webp","png"]:
                    _queue(path)
    set_process(not _loading.is_empty())


func prepared(path: String) -> bool:
    if path.is_empty() or _scheduled or not _loading.is_empty(): return false
    if path == _film: return _textures.has(path)
    return path == _room and _textures.size() > int(_textures.has(_film))


func take(path: String) -> Resource:
    if _scheduled or (path != _room and path != _film):
        # Old page loads are still drained by _process, not by an unrelated press.
        prepare()
        return load(path)
    # Immediate confirmation may arrive before the hover delay or mid-decode.
    _collect(true)
    _scheduled = false
    var file: Resource = _textures.get(path)
    if not file: file = load(path)
    if path == _room:
        _room = ""
        # The instantiated scene now owns its textures. Only the close-up is still needed.
        for key in _textures.keys():
            if key != _film: _textures.erase(key)
    else:
        _film = ""
        _textures.clear()
    set_process(false)
    return file


func _exit_tree() -> void:
    prepare()
    _collect(true)
