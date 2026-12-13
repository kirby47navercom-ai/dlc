extends Node2D
## 기록이 끝나고 오토가 움직인 순서를 잠깐의 반사와 어깨 옆 그림자로 보여 준다.
@export_range(0.06,0.4,0.01,"suffix:s") var half_beat := 0.19
@export_range(0.45,3.0,0.01,"suffix:s") var stay := 1.2
@export var landing := Vector2(-96,-131)
var clock := -1.0
var trailing := 0.0
var crossing := false
var _last := 0
var _side := 1.0
var _high := 0.0


func _ready() -> void:
    $Halo.hide()
    $Flecks.hide()
    $Shade.hide()


func mark(step: int, fast: bool) -> void:
    if step==_last: return
    if _last<3 and step==3 and not fast:
        clock = 0.0
        crossing = true
    _last = step
    if step<3 or fast:
        clock = -1.0
        crossing = false
        trailing = 0.0


func illuminate(owl: Sprite2D, hero: Node2D, delta: float) -> void:
    var lens := owl.get_node("Gold") as Sprite2D
    var active := _last==2 or clock>=0.0
    if active:
        _high = move_toward(_high,1.0,delta*5.0)
    if clock>=0.0:
        clock += delta
        if crossing:
            _side = hero.facing
            crossing = false
        if clock>=half_beat*2.0:
            trailing = stay
            owl.acknowledge()
            clock = -1.0
    var strength := _high*float(active)*lens.modulate.a
    if clock>=0.0:
        strength *= 1.0-smoothstep(half_beat,half_beat*2.0,clock)
    $Halo.global_position = lens.global_position
    $Halo.visible = strength>0.01
    $Halo.modulate.a = strength * 0.9
    $Flecks.visible = $Halo.visible
    $Flecks.global_position = lens.global_position
    $Flecks.modulate.a = strength
    if trailing>0.0:
        var offset := Vector2(landing.x*_side,landing.y)
        owl.set_perch(hero.global_position+offset,delta*1.5)
        trailing = maxf(0.0,trailing-delta)
        var remain := trailing/stay
        $Shade.global_position = hero.global_position+Vector2(-36.0*_side,-78)
        $Shade.modulate.a = smoothstep(0.0,0.22,remain) * (1.0-smoothstep(0.7,1.0,remain))*0.6
    $Shade.visible = trailing>0.0
