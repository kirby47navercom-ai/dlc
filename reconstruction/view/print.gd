extends Control
## 36장의 필름을 대사의 지정한 줄에서 건다. 대사가 끝나면 필름도 즉시 정리한다.
@export_range(6,24) var rate:=12
@export_range(.08,1.4,.01) var unfold:=.34
@export_range(-10.0,10.0,.1) var tilt_degrees:=-1.6
@export_range(0,2,.01) var light_across:=.50
var _elapsed:=0.0
var _motion:Tween
var _base:=Vector2.ZERO
var _ran:=false
var _depth:=0


func _ready() -> void:
    _base=position
    $Art.material=$Art.material.duplicate()
    clear()


func roll(path:String,stage:int) -> void:
    if _ran:return
    _ran=true
    _depth=stage
    if _motion:_motion.kill()
    $Art.texture=load(path)
    $Art.frame=0
    $Art.material.set_shader_parameter("unveil",0.0)
    _elapsed=0
    position=_base+Vector2(12,38)
    scale=Vector2(.96,.91)
    rotation_degrees=tilt_degrees+4
    modulate.a=0
    show()
    set_process(true)
    _motion=create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    _motion.tween_property(self,"position",_base,unfold)
    _motion.tween_property(self,"scale",Vector2.ONE,unfold)
    _motion.tween_property(self,"rotation_degrees",tilt_degrees,unfold)
    _motion.tween_property(self,"modulate:a",1.0,unfold*.68)
    _motion.tween_property($Art.material,"shader_parameter/unveil",1.0,light_across)


func _process(delta:float) -> void:
    _elapsed+=delta
    var stride:=1 if _depth>=3 else (2 if _depth>=1 else 6)
    var cell:=int(maxf(_elapsed-.12,0.0)*rate)
    # 시작과 끝 원화가 같아도 마지막 표정의 숨이 가라앉는 구간을 보인다.
    $Art.frame=mini(35,cell-cell%stride)
    if cell>=36:
        set_process(false)


func clear() -> void:
    if _motion:_motion.kill()
    hide()
    _ran=false
    set_process(false)
    $Art.texture=null
