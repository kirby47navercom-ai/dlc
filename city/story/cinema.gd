extends Node2D
## 화해 장면에서만 세 장의 원화 시트를 읽는다. 편집은 Reunion.tscn에서 한다.
@export_file("*.tscn") var scene := "res://city/story/Reunion.tscn"
@export_range(1, 32) var repair_question := 7
@export_range(1, 32) var bench_question := 3
## 벤치 장면 뒤 하늘의 흐린 정도. 수리 직후의 하늘은 맑게 둔다.
@export_range(0.0, 1.0, 0.05) var bench_overcast := 0.6
var _queued := false
var film: Node2D


func _ready() -> void:
    $Release.timeout.connect(_release)


func _prepare() -> void:
    # The first lines of either conversation give the loader a head start.
    # Passing the post office after the ending needs no film at all.
    if not film and not _queued:
        _queued = ResourceLoader.load_threaded_request(scene,"PackedScene") == OK


func cancel() -> void:
    if film:
        film.stop()
    hide()
    if (film or _queued) and $Release.is_stopped():
        $Release.start()


func _release() -> void:
    if _queued:
        # Skipping the conversation can outrun a cold disk. Drain the
        # request when it is ready without stalling the next street.
        if ResourceLoader.load_threaded_get_status(scene) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
            $Release.start()
            return
        ResourceLoader.load_threaded_get(scene)
        _queued = false
    if film:
        film.queue_free()
        film = null


func line(event: StringName, index: int, state: RefCounted) -> void:
    var start := 0
    match event:
        &"repair": start = repair_question
        &"bench": start = bench_question
        _:
            cancel()
            return
    if index > start + 1:
        cancel()
        return
    $Release.stop()
    if index < start:
        _prepare()
        return
    if not film:
        var resource: PackedScene = ResourceLoader.load_threaded_get(scene) if _queued else load(scene)
        _queued = false
        if not resource:
            return
        film = resource.instantiate()
        add_child(film)
    if not visible:
        film.get_node("Sky").material.set_shader_parameter("overcast", bench_overcast if event == &"bench" else 0.0)
        film.begin(state)
        show()
    if index == start+1:
        film.answer()


func _exit_tree() -> void:
    if _queued:
        ResourceLoader.load_threaded_get(scene)
        _queued = false
