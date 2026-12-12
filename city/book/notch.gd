extends Node2D
## 지도의 잘린 마름모는 원본 세 장의 구멍을 확인한 뒤에만 나타난다.
@export_range(.5,4,.05) var period := 2.15
@export_range(.0,.35,.01) var lift := .14
var elapsed := 0.0


func _ready() -> void:
    visibility_changed.connect(_sync)
    _sync()


func _sync() -> void:
    set_process(is_visible_in_tree())
    elapsed=0


func _process(delta: float) -> void:
    elapsed+=delta
    var phase:=sin(elapsed*TAU/period)
    $Inset.scale=Vector2.ONE*(1.0+phase*lift)
    $Punch.modulate=Color.WHITE*(1.0+phase*lift)
    $Punch.modulate.a=1.0
