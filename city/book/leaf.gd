extends Node2D
## 제본선을 중심으로 휘는 한 장. 다음 장은 실제 수첩을, 앞장은 직전 상태만 한 번 인쇄해 쓴다.
@export_group("종이")
@export var extent := Vector2(679,760)
@export_range(0,16,.5) var gutter := 6.0
@export_range(0,2.4,.01) var curl := 1.58
@export_range(0,.92,.01) var twist := .45
@export_range(0,.55,.01) var opacity := .28
@export_group("넘김 시간")
@export_range(.12,.65,.01,"suffix:s") var normal := .32
@export_range(.14,.72,.01,"suffix:s") var index_time := .38
@export_range(.09,.25,.01,"suffix:s") var quick := .17
@onready var cache: SubViewport = $LastSpread
var _animation: Tween
var _print: Control
var _last := -1
var _phase := 0.0


func _ready() -> void:
    hide()


func cancel() -> void:
    if _animation:
        _animation.kill()
    _finish()
    $Rustle.stop()


func _finish() -> void:
    hide()
    cache.render_target_update_mode = SubViewport.UPDATE_DISABLED
    if _print:
        _print.free()
        _print = null
    for face in [$Leaf,$Reverse,$Under]:
        face.material.set_shader_parameter("previous", null)


func _bend(value: float) -> void:
    _phase = value
    for face in [$Leaf,$Reverse,$Under]:
        face.material.set_shader_parameter("phase",value)


func begin(notes: Control, direction: int, index: bool) -> void:
    var rapid := visible
    var frame := Engine.get_process_frames()
    if _animation:
        _animation.kill()
    _finish()
    # A scriptless copy cannot accept input or execute the investigation twice.
    # Only the paper is cloned. No GPU readback, saved screenshot or whole game copy.
    _print = notes.duplicate(0) as Control
    _print.process_mode = Node.PROCESS_MODE_DISABLED
    cache.add_child(_print)
    cache.render_target_update_mode = SubViewport.UPDATE_ONCE
    var seconds := quick if rapid else (index_time if index else normal)
    for surface in [$Leaf,$Reverse,$Under]:
        var ink: ShaderMaterial = surface.material
        ink.set_shader_parameter("spine",position)
        ink.set_shader_parameter("extent",extent)
        ink.set_shader_parameter("gutter",gutter)
        ink.set_shader_parameter("curl",curl * (.8 if index else 1.0))
        ink.set_shader_parameter("twist",twist)
        ink.set_shader_parameter("direction",float(signi(direction)))
        ink.set_shader_parameter("previous",cache.get_texture())
    $Under.material.set_shader_parameter("opacity",opacity)
    _bend(0)
    show()
    if _last != frame:
        $Rustle.pitch_scale = 1.23 if rapid else (.88 if index else (1.014 if direction < 0 else 1.0))
        $Rustle.play()
    _last = frame
    _animation = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _animation.tween_method(_bend,0.0,1.0,seconds)
    _animation.tween_callback(_finish)
