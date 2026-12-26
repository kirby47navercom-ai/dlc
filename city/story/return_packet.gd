extends Node2D
## 사본과 편지는 필드의 두 손을 잇는다. 대사를 넘기면 기다리지 않고 지면을 걷는다.
@export var sheets: Array[Texture2D]
@export_range(96,184,1,"suffix:px") var distance := 118.
## 주민이 뒤쪽 난간을 떠나 앞쪽 보도에서 기다린다. 조사 판정과 그늘은 함께 유지한다.
@export_range(21,64,1,"suffix:px") var depth := 32.
@export_range(32,80,1,"suffix:px") var width := 55.
@export_range(.2,1,.01,"suffix:s") var pass_time := .62
@export_range(0,48,1,"suffix:px") var lift := 7.
var _nora: CharacterBody2D
var _guest: Sprite2D
var _side: float
var _move: Tween
var _still := false


func prepare(resident: Node2D) -> void:
    var shift: float = -depth - resident.get_node("Icon").position.y
    if not is_zero_approx(shift):
        for part: Node2D in resident.get_children():
            part.position.y += shift


func offer(hero, resident: Node2D, person: int, calm: bool) -> void:
    _still = calm
    _nora = hero
    _guest = resident.get_node("Icon")
    _side = 1. if hero.global_position.x <= _guest.global_position.x else -1.
    $Sheet.texture = sheets[person-1]
    $Sheet.scale = Vector2.ONE * width / $Sheet.texture.get_width()
    $Sheet.modulate.a = 0.
    show()
    var at := _guest.global_position.x - _side * distance
    if not calm:
        get_parent().film_focus.handover(Vector2(at + _side*distance*.5, _guest.global_position.y), pass_time+.42)
    await hero.take_place(at, _side)
    if not visible or not is_instance_valid(resident) or _guest != resident.get_node("Icon"):
        return
    if _still:
        settle()
        return
    _move = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _move.tween_method(_pass,0.,1.,pass_time)
    _move.tween_callback(settle)


func _pass(t: float) -> void:
    if not is_instance_valid(_guest) or not is_instance_valid(_nora):
        stop()
        return
    var side := Vector2(_side,1)
    var start: Vector2 = _nora.global_position + $Sender.position * side
    var end: Vector2 = _guest.global_position + $Receiver.position * Vector2(-_side,1)
    $Sheet.global_position = start.lerp(end,t) + Vector2.UP * lift * sin(PI*t)
    $Sheet.rotation = _side * lerpf(-.24,.12,t)
    $Sheet.modulate.a = smoothstep(0.,.18,t)


func settle() -> void:
    if not _nora:
        return
    _still = true
    if _move:
        _move.kill()
        _move = null
    _pass(1.)


func stop() -> void:
    if _move:
        _move.kill()
        _move = null
    _nora = null
    _guest = null
    hide()
