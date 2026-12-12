extends Node2D
## 현장 물증. 거리의 상호작용과 섞이지 않도록 착지한 사람만 받는다.
@export var id := ""
@export var title := ""
@export var location := ""
@export_multiline var description := ""
@export_multiline var dialogue := ""
@export var requires: PackedStringArray
## 이 기록을 추적할 때 이동할 난간의 순서. 위치와 너비는 해당 난간을 따른다.
@export var waypoints: PackedStringArray
@export var reach := Vector2(173,36)
var available := false
var _seconds := 0.0


func refresh(progress, level: int) -> void:
    visible = not progress.proved(id) and not progress.records.has(id)
    available = visible and progress.chapter(id) <= level
    for proof in requires:
        if not progress.proved(proof):
            available = false
    $Spark.visible = available
    $Paper.modulate.a = 1.0 if available else 0.36
    set_process(available)


func _process(delta: float) -> void:
    _seconds = fmod(_seconds+delta, TAU)
    $Spark.modulate.a = 0.61 + 0.21 * sin(_seconds * 3)
    $Spark.rotation = _seconds
    $Paper.position.y = -71.0 + 4.0*sin(_seconds * 2.0)


func near(actor: CharacterBody2D) -> bool:
    if not available or not actor.is_on_floor():
        return false
    var d := to_local(actor.global_position).abs()
    return d.x < reach.x and d.y < reach.y
