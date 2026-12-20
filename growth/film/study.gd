extends Node2D
## 같은 원화 한 장에 현장과 같은 재질을 적용한다. 동작 필름이나 필드 카메라는 재생하지 않는다.
@export_range(1,5,.1,"suffix:s") var crossing := 3.2
@export_range(1,5,.1,"suffix:s") var breeze := 2.2
@export_range(1,1.6,.05) var close_scale := 1.3
@export var paper: Texture2D
@onready var petal: Texture2D = $Petals.texture
@onready var base: Vector2 = $Detective.scale
@onready var coat: ShaderMaterial = $Detective.material
var grade := 0
var _cloth := false


func stop() -> void:
    for system: CPUParticles2D in [$Steam,$Petals]:
        system.emitting = false
        system.hide()
    _cloth = false


func compose(shot: int, level: int, block: int, street: Texture2D, shade: Color, sun: Color, metal: bool, petals: bool) -> void:
    grade = level
    $Raw.visible = level < 3
    $Raw.material.set_shader_parameter("grade",level)
    $Street.visible = level >= 3
    $Street.texture = street
    $Street.material.set_shader_parameter("glass",shot == 3)
    $Pipe.visible = shot == 2 and level >= 2
    $Towpath.visible = shot == 4 and level >= 4
    $Detective.visible = shot in [1,2,5,7]
    $Owl.visible = shot in [2,7]
    $Detective.scale = base * (close_scale if shot in [1,5] else 1.0)
    $Detective.position = $CloseUp.position if shot in [1,5] else ($ByPipe.position if shot == 2 else $ByOwl.position)
    _cloth = shot == 5 and grade >= 5
    coat.set_shader_parameter("eyes",level >= 2)
    coat.set_shader_parameter("enamel",metal)
    for ink: ShaderMaterial in [coat,$Owl.material]:
        ink.set_shader_parameter("print",grade > 0)
        ink.set_shader_parameter("rim",grade == 7)
    _emit($Steam,shot == 2 and level >= 2)
    $Petals.texture = petal if petals else paper
    _emit($Petals,shot == 6 and level >= 6)
    $Grade.visible = grade >= 6
    var color: ShaderMaterial = $Grade/Filter.material
    color.set_shader_parameter("shadow",shade)
    color.set_shader_parameter("sunlight",sun)
    color.set_shader_parameter("strength",.29)
    var lens: ShaderMaterial = $PixelLayer/Resolution.material
    lens.set_shader_parameter("grade",grade)
    lens.set_shader_parameter("block_size",float(block))
    lens.set_shader_parameter("daylight",grade >= 3)
    lens.set_shader_parameter("sky_tint",sun)
    lens.set_shader_parameter("shade_tint",shade)
    if not _cloth:
        coat.set_shader_parameter("swing",0.0)
        coat.set_shader_parameter("lift",0.0)
    pose(0.0)


func _emit(dust: CPUParticles2D, on: bool) -> void:
    dust.visible = on
    dust.emitting = on
    if on:
        dust.restart()


func pose(elapsed: float) -> void:
    if $Towpath.visible:
        var t := fposmod(.30 + elapsed / crossing,1.0)
        $Towpath/Train.position = $Towpath/Arrive.position.lerp($Towpath/Leave.position,t)
    if _cloth:
        var phase := TAU * elapsed / breeze
        coat.set_shader_parameter("swing",2.9 * sin(phase))
        coat.set_shader_parameter("lift",1.7 * cos(phase-.3))
