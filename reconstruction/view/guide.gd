extends Control
## 화면 가장자리에는 지금 갈 곳 한 곳만 그린다. 대상에 닿으면 기존 현장 키캡으로 넘긴다.
var _origin:Vector2
var _right:=true
var _shown:=""
var _motion:Tween


func _ready() -> void:
    _origin=position
    hide()


func point(at:Vector2,title:String) -> void:
    var right:=at.x>800
    if _right==right and visible and title==_shown:return
    _right=right
    _shown=title
    $Label.text=title
    var x:=1600.0-size.x-_origin.x if right else _origin.x
    $Tip.scale.x=1.0 if right else -1.0
    $Tip.position.x=size.x-36 if right else 37
    $Label.position.x=20 if right else 56
    if _motion:_motion.kill()
    position=Vector2(x+(14 if right else -14),_origin.y)
    modulate.a=.24
    show()
    _motion=create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    _motion.tween_property(self,"position:x",x,.22)
    _motion.tween_property(self,"modulate:a",1.0,.18)
