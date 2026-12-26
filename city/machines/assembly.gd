extends Control
## 각 증명의 결과가 마지막 장치에 직접 남는다. 잠금은 사건 기록, 장착은 게임 저장을 따른다.
@export_range(.06,.32,.01,"suffix:s") var turn_time:=.16
@export_range(.16,.7,.01,"suffix:s") var seat_time:=.38
@export_range(.04,.35,.01,"suffix:s") var early_flap:=.18
@export_range(12,120,1,"suffix:px") var stamp_drop:=67.0
@export_range(.2,.9,.01,"suffix:s") var guard_time:=.48
@onready var locks:=[$Chain/Lock0,$Chain/Lock1,$Chain/Lock2]
@onready var rotor: Node2D=$Seat/Rotor
@onready var owl: AnimatedSprite2D=$Otto
@onready var _perch: Vector2=owl.position
@onready var _halo: Vector2=$Spare.scale
@onready var _shine: Vector2=$Flare.scale
var fitting:=false
var protected:=false
var turn:=2
var _near:=false
var _move: Tween
var _shield: Tween
var _stamp: Control
var _origin:=Vector2.ZERO


func reset() -> void:
    if _move:
        _move.kill()
    if _shield:
        _shield.kill()
    if _stamp:
        _stamp.position=_origin
        _stamp=null
    hide()
    fitting=false
    protected=false
    _near=false
    owl.stop()
    owl.hide()
    $Flare.hide()
    $Spare.hide()
    $Seat.hide()
    $Chain.hide()


func engage(id: String, state, record, practice: bool, stamp: Control) -> void:
    if not id.begins_with("lens") and id!="reverse":
        return
    show()
    $Chain.visible=state.research.proved("order")
    for i in 3:
        var closed: bool=record.has("6:lens%d"%i)
        var lock=locks[i]
        lock.modulate=Color.WHITE if closed else Color(.85,.8,.68,1) if id=="lens%d"%i else Color(.56,.5,.47,1)
        lock.get_node("Item").visible=closed
        lock.get_node("Catch").position.y=27.0 if closed else 35.0
        lock.get_node("Outer").rotation=0.0 if closed else -.56
        lock.get_node("Disk").modulate=Color.WHITE
    if id!="reverse":
        return
    protected=state.research.proved("spare")
    fitting=not practice and state.research.proved("double") and not state.runs.has("fitted_axis")
    $Seat.visible=fitting
    if fitting:
        turn=2
        $Seat/Contact.hide()
        $Seat.scale=Vector2.ONE
        $Seat.modulate=Color.WHITE
        rotor.rotation=PI
        $Seat/Rotor/Core.frame=0
        $Seat/Projector.frame=0
    if state.research.proved("reverse"):
        _stamp=stamp
        _origin=stamp.position
        owl.position=_perch
        owl.visible=not fitting
        owl.play(&"rest")


func lock_lens(index: int, success: bool, duration: float) -> void:
    if not visible or not $Chain.visible:
        return
    if _move:
        _move.kill()
    _move=create_tween()
    var lock=locks[index]
    var outer=lock.get_node("Outer")
    var disk=lock.get_node("Disk")
    if not success:
        disk.modulate=Color(1,.51,.27)
        _move.tween_property(outer,"rotation",-.23,.09)
        _move.tween_property(outer,"rotation",-.56,.23).set_trans(Tween.TRANS_SINE)
        _move.parallel().tween_property(disk,"modulate",Color.WHITE,.21)
        return
    var item=lock.get_node("Item")
    item.show()
    item.modulate.a=0
    disk.modulate=Color.WHITE
    lock.modulate=Color.WHITE
    _move.tween_property(outer,"rotation",.0,duration*.55).set_trans(Tween.TRANS_CUBIC)
    _move.parallel().tween_property(item,"modulate:a",1.0,duration*.56)
    _move.tween_property(lock.get_node("Catch"),"position:y",27.0,duration*.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func rotate_core(direction: int) -> void:
    if _move:
        _move.kill()
    turn=wrapi(turn+direction,0,4)
    var target:=turn*PI/2.0
    var offset:=angle_difference(rotor.rotation,target)
    # Preserve input direction even on a very fast double tap.
    if offset*direction<0.0:
        offset+=TAU*direction
    $Seat/Contact.hide()
    _move=create_tween()
    _move.tween_property(rotor,"rotation",rotor.rotation+offset,turn_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    if turn==0:
        _move.tween_callback($Seat/Contact.show)


func seat(animation: Tween) -> void:
    if _move and _move.is_running():
        animation.tween_interval(turn_time)
    animation.tween_callback(_center)
    animation.tween_method(_fit_frame,0.0,1.0,seat_time)
    animation.parallel().tween_property($Seat,"scale",Vector2.ONE*.86,seat_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    animation.parallel().tween_property($Seat,"modulate:a",0.0,seat_time*.33).set_delay(seat_time*.67)


func _center() -> void:
    if _move:
        _move.kill()
    rotor.rotation=0
    $Seat/Contact.show()


func _fit_frame(t: float) -> void:
    for sprite: Sprite2D in [$Seat/Rotor/Core,$Seat/Projector]:
        sprite.frame=roundi(t*(sprite.hframes*sprite.vframes-1))


func fitted() -> void:
    fitting=false
    $Seat.hide()
    owl.visible=_stamp!=null


func guard() -> void:
    if not protected:
        return
    if _shield:
        _shield.kill()
    $Spare.show()
    $Spare.scale=_halo*.68
    $Spare.rotation=-.4
    $Spare.modulate=Color(.42,.97,1,.95)
    _shield=create_tween()
    _shield.tween_property($Spare,"scale",_halo*1.32,guard_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    _shield.parallel().tween_property($Spare,"rotation",.33,guard_time)
    _shield.parallel().tween_property($Spare,"modulate:a",0.0,guard_time*.68).set_delay(guard_time*.32)
    _shield.tween_callback($Spare.hide)


func reflecting() -> bool:
    return _stamp!=null and not fitting


func signal_impact(until_middle: float, radius: float, golden: bool, stutter := false, calm := false) -> void:
    if not _stamp or fitting:
        return
    var near:=absf(until_middle)<=radius+early_flap
    if near!=_near:
        _near=near
        owl.play(&"answer" if near else &"rest")
    var approach:=1.0-smoothstep(.0,radius+early_flap,absf(until_middle))
    # The source answer sequence dips back to a closed-eye pose. Scrub only
    # the open-eye spread here, so the cue stays true throughout both passes.
    if stutter:
        approach=roundf(approach*2.0)*0.5
    if near:
        owl.pause()
        owl.frame=2 if calm else roundi(lerpf(4.0,1.0,approach))
    if calm:
        approach=0.47
    owl.position=_perch+Vector2.UP*approach*13.0
    _stamp.position=_origin+Vector2.DOWN*(approach-.47)*stamp_drop
    $Flare.visible=golden and not calm
    $Flare.scale=_shine*(.45+.62*approach)


func counter(animation: Tween, duration: float) -> void:
    if not _stamp:
        return
    $Flare.hide()
    owl.play(&"flight")
    animation.parallel().tween_property(_stamp,"position",_origin+Vector2(-163,-75),duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
