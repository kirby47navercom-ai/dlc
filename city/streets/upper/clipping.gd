extends Node2D
## 현장 물증. 거리의 상호작용과 섞이지 않도록 착지한 사람만 받는다.
@export var id := ""
@export var title := ""
## 분배관이나 투사기는 조사한 뒤에도 설비에 붙어 있다. 종이나 필름 통만 수거한다.
@export var fixed_equipment := false
@export var location := ""
@export_multiline var description := ""
@export_multiline var dialogue := ""
@export var requires: PackedStringArray
## 인쇄된 시각은 바늘을 직접 확인한 뒤에 읽힌다.
@export var reveal_after := ""
## 이 기록을 추적할 때 이동할 난간의 순서. 위치와 너비는 해당 난간을 따른다.
@export var waypoints: PackedStringArray
@export var reach := Vector2(173,36)
@export_range(.3,2.5,.1,"suffix:s") var echo_period:=1.7
@export_range(4,100,1,"suffix:px") var echo_lift:=42.0
@onready var _home: Vector2=$Paper.position
@onready var _shine: Vector2=$Echo.scale
var _red:=0
var collected := false
var available := false
var _seconds := 0.0


func refresh(progress, level: int, echoes:=0, guide := false, calm := false) -> void:
    if reveal_after:
        $Paper/Arrival.visible = progress.proved(reveal_after)
    collected = progress.proved(id) or progress.records.has(id)
    visible = not collected or fixed_equipment
    available = not collected and progress.chapter(id) <= level
    for proof in requires:
        if not progress.proved(proof):
            available = false
    _red=echoes
    $Echo.visible=available and _red>0
    $Paper.modulate = Color.WHITE if available else Color(0.78, 0.76, 0.72)
    mark(guide or progress.tracking == id, calm)


func mark(guided: bool, calm: bool) -> void:
    $Spark.visible = available and guided
    $Spark.position = _home + Vector2(-12, -5)
    $Spark.modulate.a = 0.64
    $Spark.rotation = 0.0
    if $Echo.visible and calm:
        $Echo.position = _home + Vector2.UP * 7.0
        $Echo.scale = _shine * .8
        $Echo.modulate.a = .54
        $Echo.rotation = 0.0
    set_process(not calm and ($Spark.visible or $Echo.visible))


func _process(delta: float) -> void:
    _seconds += delta
    if $Spark.visible:
        $Spark.modulate.a = 0.61 + 0.21 * sin(_seconds * 3)
        $Spark.rotation = _seconds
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
