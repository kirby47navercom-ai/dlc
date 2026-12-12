extends Node2D
## 복구된 증거만 종이 위로 배어 나온다. 단서 위치를 편집하면 자국도 함께 움직인다.
@export_enum("iron","mold","key","wall","cups","edit","boots","diary","ledger","sun","replace","draft") var law := "iron"
@export var before_opening := false
@export_range(.05,.95,.01,"suffix:s") var fade_in := .42
@export_range(0.0,1.0,.05) var untinted := .84
@export_range(0.0,1.0,.05) var examined := 1.0
var _fade: Tween
var _readable := false
var _target := 0.0


func _ready() -> void:
    hide()


func reveal(city: Node) -> void:
    var evidence=city.state.research
    var available: bool=evidence.proved(law)
    if before_opening and city._all("prism",3):
        available=false
    var layer: float=examined if city.thermal or city.echo_left>0 else untinted
    if not available or layer<=.001:
        if _fade:
            _fade.kill()
        _readable=false
        hide()
        return
    if _readable and is_equal_approx(_target,layer):
        return
    if _fade:
        _fade.kill()
    if not _readable:
        modulate.a=0.0
    _target=layer
    _readable=true
    show()
    _fade=create_tween()
    _fade.tween_property(self,"modulate:a",layer,fade_in).set_trans(Tween.TRANS_SINE)
