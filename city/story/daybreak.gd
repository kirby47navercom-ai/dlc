extends ColorRect
## This panel casts light on the street. Only the Vista material paints the
## weather, so the investigator, the control labels and the sky never share a mask.
@export_group("돔 소등")
@export_range(0.0,2.0,.05,"suffix:s") var stillness := 0.8
@export_range(0.2,3.0,.05,"suffix:s") var fade_time := 1.3
@export_range(0.2,3.0,.05,"suffix:s") var ray_time := 1.25
@export_range(0.0,1.0,.01) var cloud_gap := 0.76
@export var hand_offset := Vector2(-27,-58)
@export_group("골목 · 중앙역 · 주조소 · 온실 · 인쇄소 · 운하 · 의회 탑")
@export var cloud_cover := PackedFloat32Array([0.28,0.36,0.63,0.24,0.48,0.0,0.91])
@export var sun_break := PackedFloat32Array([0.46,0.49,0.16,0.33,0.21,0.0,0.15])
## 다섯 기록을 돌려준 뒤 벤치에 앉을 때. 구름양과 햇살.
@export var bench_sky := Vector2(0.62,0.30)

@onready var _vista: ShaderMaterial = $"../../Growth/Visuals".vista
@onready var _optics := $"../../PixelLayer/Optics"
var _zone := -1
var _editor: Sprite2D
var _passage := Vector3.ZERO
var cover := 0.0
var beam := 0.0
var unlit := 0.0
var _gentle := false


func arrive(district: int, street: Node2D, won: bool, assembled: bool) -> void:
    _zone = district
    _editor = street.get_node("Points/reverse/Icon") if district == 6 else null
    _aim(0.46)
    var sky := Vector3.ZERO
    if won and assembled:
        sky = Vector3(cloud_cover[district], sun_break[district], float(district == 6))
    elif won and district == 1:
        # The square is still in shadow when the train arrives.
        sky = Vector3(.94, 0.0, 0.0)
    _paint(sky)
    _passage = sky


## 오토가 비를 걱정하는 마지막 벤치에 맞춰 골목 하늘을 흐린다.
func cloud_over(animated: bool) -> void:
    _passage = Vector3(bench_sky.x,bench_sky.y,0.0)
    if not animated:
        _paint(_passage)
        return
    create_tween().tween_method(_paint,Vector3(cover,beam,unlit),_passage,ray_time)


func reduce(still: bool, gentle: bool) -> void:
    _gentle = gentle
    _vista.set_shader_parameter("still_clouds", still)
    _paint(_passage if still or gentle else Vector3(cover, beam, unlit))


func drop(animated: bool) -> Tween:
    if _zone != 6:
        return null
    _passage = Vector3(1,0,1)
    if not animated:
        _paint(_passage)
        return null
    var movement := create_tween()
    movement.tween_interval(stillness)
    movement.tween_method(_cut,0.0,1.0,fade_time)
    return movement


func _cut(progress: float) -> void:
    var shade := smoothstep(.12,1.0,progress)
    _paint(Vector3(shade,0.0,smoothstep(.0,.39,progress)))


func open_sky(animated: bool, clara: Node2D = null) -> Tween:
    if clara:
        # In case the player has reduced motion or finished the dialogue
        # quickly, measure where the actor actually stands on this frame.
        var hand := clara.get_global_transform_with_canvas().origin + hand_offset
        _aim(clampf(hand.x/size.x, .08, .92))
    _passage = Vector3(.44, 1.0, 0.0) if clara else Vector3(.88, .95, 1.0)
    if not animated:
        _paint(_passage)
        return null
    var movement := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    movement.tween_method(_paint,Vector3(cover, beam, unlit),_passage,ray_time)
    return movement


func _aim(target: float) -> void:
    var gap := cloud_gap if target < .55 else 1.0 - cloud_gap
    material.set_shader_parameter("break_at",gap)
    material.set_shader_parameter("reaches",target)
    _vista.set_shader_parameter("break_at",gap)


func _paint(values: Vector3) -> void:
    cover = values.x
    beam = values.y
    unlit = values.z
    var aperture := beam * (0.24 if _gentle else 1.0)
    _vista.set_shader_parameter("overcast",cover)
    _vista.set_shader_parameter("aperture",aperture)
    _vista.set_shader_parameter("projector_off",unlit)
    material.set_shader_parameter("overcast",cover)
    material.set_shader_parameter("aperture",aperture)
    _optics.street_sun = 1.0 - cover * .94
    modulate.a = lerpf(.47,1.0,cover)
    if is_instance_valid(_editor):
        _editor.get_parent().modulate = Color.WHITE.lerp(Color(.46,.51,.6), unlit)
        if unlit >= .999 and _editor.frame != 0:
            _editor.reset()


func stopped(device: Sprite2D) -> bool:
    return unlit >= .999 and device == _editor
