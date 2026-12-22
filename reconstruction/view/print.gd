extends Control
## 물증 한 점과 그 위에 찍힌 자국을 같은 종이에 인화한다.
@export var press_scene: PackedScene
@export_range(6,24) var rate:=12
@export_range(.08,1.4,.01) var unfold:=.34
@export_range(-10.0,10.0,.1) var tilt_degrees:=-1.6
@export_range(0,2,.01) var light_across:=.50
var _elapsed:=0.0
var _motion:Tween
var _base:=Vector2.ZERO
var _ran:=false
var _stride:=0
var press: SubViewport
var marks: Node


func _ready() -> void:
    _base=position
    $Art.material=$Art.material.duplicate()
    clear()


# Keep the 896 × 512 print surface out of ordinary streets. A single
# press serves all subsequent films in this session.
func _mount_press() -> void:
    press = press_scene.instantiate()
    add_child(press)
    marks = press.get_node("Imprints")
    $Art.material.set_shader_parameter("proof_marks", press.get_texture())


func roll(sheet:Texture2D,stage:int,id:StringName) -> void:
    if _ran:return
    if not press:
        _mount_press()
    _ran=true
    _stride=[0,6,4,2,1][clampi(stage,0,4)]
    if _motion:_motion.kill()
    $Art.texture=sheet
    $Art.frame=0
    var printed:bool=marks.select(id)
    $Art.material.set_shader_parameter("has_marks",printed)
    if printed:
        marks.follow(0)
        press.render_target_update_mode=SubViewport.UPDATE_ONCE
    $Art.material.set_shader_parameter("unveil",0.0)
    _elapsed=0
    position=_base+Vector2(12,38)
    scale=Vector2(.96,.91)
    rotation_degrees=tilt_degrees+4
    modulate.a=0
    show()
    set_process(_stride>0)
    var preferences := get_tree().get_first_node_in_group(&"player_preferences")
    if preferences and preferences.values.motion:
        position=_base
        scale=Vector2.ONE
        rotation_degrees=tilt_degrees
        modulate.a=1.
        $Art.material.set_shader_parameter("unveil",1.0)
        return
    _motion=create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    _motion.tween_property(self,"position",_base,unfold)
    _motion.tween_property(self,"scale",Vector2.ONE,unfold)
    _motion.tween_property(self,"rotation_degrees",tilt_degrees,unfold)
    _motion.tween_property(self,"modulate:a",1.0,unfold*.68)
    _motion.tween_property($Art.material,"shader_parameter/unveil",1.0,light_across)


func _process(delta:float) -> void:
    _elapsed+=delta
    var cell:=int(maxf(_elapsed-.12,0.0)*rate)
    var next:=35 if cell>=35 else cell-cell%_stride
    if $Art.frame!=next:
        $Art.frame=next
        if marks.follow(next):
            press.render_target_update_mode=SubViewport.UPDATE_ONCE
    if cell>=35:
        set_process(false)


func clear() -> void:
    if _motion:_motion.kill()
    hide()
    _ran=false
    set_process(false)
    $Art.texture=null
    $Art.material.set_shader_parameter("has_marks",false)
    if press:
        press.render_target_update_mode=SubViewport.UPDATE_DISABLED
        marks.select(&"")
