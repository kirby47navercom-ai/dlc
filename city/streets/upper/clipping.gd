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
@export_range(.3,2.5,.1,"suffix:s") var echo_period:=1.7
@export_range(4,100,1,"suffix:px") var echo_lift:=42.0
@onready var _home: Vector2=$Paper.position
@onready var _shine: Vector2=$Echo.scale
var _red:=0
var available := false
var _seconds := 0.0


func refresh(progress, level: int, echoes:=0) -> void:
    visible = not progress.proved(id) and not progress.records.has(id)
    available = visible and progress.chapter(id) <= level
    for proof in requires:
        if not progress.proved(proof):
            available = false
    _red=echoes
    $Echo.visible=available and _red>0
    $Spark.visible = available
    $Paper.modulate.a = 1.0 if available else 0.36
    set_process(available)


func _process(delta: float) -> void:
    _seconds += delta
    $Spark.modulate.a = 0.61 + 0.21 * sin(_seconds * 3)
    $Spark.rotation = _seconds
    $Paper.position.y = _home.y + 4.0*sin(_seconds * 2.0)
    if $Echo.visible:
        var t:=fposmod(_seconds,echo_period)/echo_period
        $Echo.position=_home+Vector2.UP*echo_lift*t*(.8+_red*.2)
        $Echo.modulate.a=sin(t*PI)*.74
        $Echo.scale=_shine*(.71+float(_red)*.15+t*.43)
        $Echo.rotation=_seconds*.5


func near(actor: CharacterBody2D) -> bool:
    if not available or not actor.is_on_floor():
        return false
    # Measured from the paper itself: standing on its far side must still reach it.
    var d := (to_local(actor.global_position) - Vector2(_home.x, 0)).abs()
    return d.x < reach.x and d.y < reach.y


## Canvas point above the paper, where the press prompt belongs.
func anchor() -> Vector2:
    return get_global_transform_with_canvas() * Vector2(_home.x, 0)
