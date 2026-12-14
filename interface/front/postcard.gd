extends Control

@export_range(0, 90, 1) var drift := 28.0
@export_range(5, 60, 0.5) var cycle := 31.0
@export_range(0, 22, 1) var lift := 9.0
@export_range(0, 6, 0.1) var rest := 1.8
@onready var home: Vector2 = $Solbridge.position
@onready var perch: Vector2 = $Otto.position
var _time := 0.0
var _rest := 0.0
var _moving := true


func _ready() -> void:
    visibility_changed.connect(_sync)
    _sync()


func moving(enabled: bool) -> void:
    if _moving == enabled:
        return
    _moving = enabled
    _sync()


func _sync() -> void:
    var active := _moving and is_visible_in_tree()
    set_process(active)
    $Dust.emitting = active
    $Dust.visible = active
    if active:
        $Otto.answer(null)
    else:
        $Otto.set_process(false)
        $Otto._show_cell(0)
        $Solbridge.position = home
        $Return.position.x = home.x - $Solbridge.size.x
        $Otto.position = perch
    _time = 0.0


func _process(delta: float) -> void:
    _time += delta
    $Solbridge.position.x = home.x - drift * sin(TAU * _time / cycle)
    $Return.position.x = $Solbridge.position.x - $Solbridge.size.x
    $Otto.position.y = perch.y + sin(_time * 2.2) * lift
    if not $Otto.is_processing():
        _rest += delta
        if _rest >= rest:
            _rest = 0.0
            $Otto.answer(null)
