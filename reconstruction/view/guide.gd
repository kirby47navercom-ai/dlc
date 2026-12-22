extends Control
## 화면 가장자리에는 지금 갈 곳 한 곳만 그린다. 대상에 닿으면 기존 현장 키캡으로 넘긴다.
const Catalog=preload("res://growth/catalog.gd")
var _origin:Vector2
var _right:=true
var _shown:=""
var _metres:=-1
var _motion:Tween


func _ready() -> void:
    _origin=position
    hide()


func point(at:Vector2,title:String,gap:float,animate:=true) -> void:
    # 상호작용 범위까지의 수평 거리. 숫자만 바뀔 때 종이가 다시 펼쳐지지 않는다.
    var metres:=maxi(1,ceili(gap/Catalog.METRE))
    if _metres!=metres:
        _metres=metres
        $Distance.text="%d m"%metres
    var right:=at.x>800
    if _right==right and visible and title==_shown:return
    _right=right
    _shown=title
    $Label.text=title
    var x:=1600.0-size.x-_origin.x if right else _origin.x
    $Tip.scale.x=1.0 if right else -1.0
    $Tip.position.x=size.x-33 if right else 33
    $Label.position.x=18 if right else size.x-18-$Label.size.x
    $Distance.position.x=size.x-52-$Distance.size.x if right else 52
    $Rule.position.x=$Label.position.x+$Label.size.x+4 if right else $Label.position.x-6
    if _motion:_motion.kill()
    if not animate:
        position=Vector2(x,_origin.y)
        modulate.a=1.0
        show()
        return
    position=Vector2(x+(14 if right else -14),_origin.y)
    modulate.a=.24
    show()
    _motion=create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    _motion.tween_property(self,"position:x",x,.22)
    _motion.tween_property(self,"modulate:a",1.0,.18)
