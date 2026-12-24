@tool
extends Control
## 시계와 판독지 두 장의 위치, 크기, 넘김 시간은 Pocket.tscn에서 편집한다.
@export_range(0.0,0.5,0.02,"suffix:s") var turn_time := .24
@export_range(75.0,148.0,1.0,"suffix:px") var face_radius := 123.0
var _turn: Tween
var _back := false


func clear() -> void:
    if _turn:
        _turn.kill()
        _turn = null
    _back = false
    $Case.scale.x = 1.0
    _show_side(false)
    hide()


func display(study, animate: bool) -> void:
    show()
    var parts: PackedInt32Array = study.parts
    var labels: PackedStringArray = study.sample.labels
    $Time/Value.text = labels[parts[0]]
    $Cause/Value.write(labels[study.sample.rule[0] + parts[1]])
    for row in 2:
        var card := $Time if row == 0 else $Cause
        card.get_node("Edge").visible = study.focus == row
        card.get_node("Paper").modulate = Color.WHITE if study.focus == row else Color("e4d5b6")
    var back := parts[2] == 1
    if animate and back == _back:
        return
    _back = back
    if _turn:
        _turn.kill()
    var prefs := get_tree().get_first_node_in_group(&"player_preferences")
    if not animate or Engine.is_editor_hint() or is_zero_approx(turn_time) or (prefs and prefs.values.motion):
        _show_side(back)
        $Case.scale.x = 1.0
        return
    _turn = create_tween()
    _turn.tween_property($Case,"scale:x",.04,turn_time*.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
    _turn.tween_callback(_show_side.bind(back))
    _turn.tween_property($Case,"scale:x",1.0,turn_time*.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _show_side(back: bool) -> void:
    $Case/Dial.visible = not back
    $Case/Crown.visible = back
    $Case/Spring.visible = back
    $Flip/Words.text = "앞면 보기" if back else "뒷판 열기"


func hit(at: Vector2, study) -> int:
    if at.distance_to($Case.position) <= face_radius or $Flip.get_rect().has_point(at):
        return KEY_F
    for row in 2:
        var card := $Time if row == 0 else $Cause
        var bounds: Rect2 = card.get_rect()
        if bounds.has_point(at):
            study.focus = row
            return KEY_A if at.x < bounds.get_center().x else KEY_D
    return KEY_NONE
