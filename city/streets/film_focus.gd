extends Node
## 거리에서 고른 물증으로 시선을 옮긴다. 수첩의 직접 재생과 동작 줄이기는 이 컷을 건너뛴다.
const Bindings := preload("res://interface/keys/bindings.gd")
@export_range(0.15, 1.2, 0.01, "suffix:s") var duration := 0.56
@export_range(1.0, 2.0, 0.01) var magnification := 1.48
@onready var city = get_parent()
@onready var camera: Camera2D = city.get_node("Detective/Follow")
var subject: Node2D
var _lens: Tween
var _direction: float
var _zoom: Vector2
var _offset: Vector2
var _target: Vector2


func inspect(site: Node2D) -> void:
    if not city.growth.dossier.film_ready(site.film):
        return
    if (city.hud.preferences and city.hud.preferences.values.motion) \
            or (city.state.has("ACH_TRAIN") and city.state.settings.skip):
        city.growth.dossier.develop_here(site.film)
        return
    city._mode(city.Mode.BUSY)
    subject = site
    city.reconstruction.prepare_page(site.film)
    _direction = city.hero.facing
    _zoom = camera.zoom
    _offset = camera.offset
    _target = site.get_node("Focus").global_position
    if absf(_target.x - city.hero.position.x) > 4:
        city.hero.facing = signf(_target.x - city.hero.position.x)
    city.hero.examining = true
    city.owl.set_perch(site.get_node("Perch").global_position, duration)
    _lens = create_tween()
    _lens.tween_method(_frame, 0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _lens.tween_callback(_finish.bind(true))


func _frame(t: float) -> void:
    camera.zoom = _zoom * lerpf(1.0, magnification, t)
    camera.force_update_scroll()
    var middle := camera.get_screen_center_position() - camera.offset
    var half := get_viewport().get_visible_rect().size * .5 / camera.zoom
    var corner := Vector2(camera.limit_left, camera.limit_top) + half
    var far := Vector2(camera.limit_right, camera.limit_bottom) - half
    var aim := (middle + _offset).lerp(_target, t)
    camera.offset = aim.clamp(corner, far.max(corner)) - middle
    _sync_view()


func _sync_view() -> void:
    # Tween은 일반 처리 뒤에 진행되므로 같은 프레임에 원경까지 맞춘다.
    camera.force_update_scroll()
    city.street.get_node("Vista").align_view()
    city.growth.get_node("Visuals").align_view()


func cancel() -> void:
    if not subject:
        return
    subject = null
    _lens.kill()
    camera.zoom = _zoom
    camera.offset = _offset
    _sync_view()
    city.hero.examining = false
    city.hero.facing = _direction
    city.owl.perch_time = 0


func _finish(screen: bool) -> void:
    var id: String = subject.film
    cancel()
    city._mode(city.Mode.FIELD)
    if not screen or not city.growth.dossier.develop_here(id):
        city.reconstruction.prepare_page("")
        city._field()


func handle(event: InputEvent) -> void:
    if not event.is_pressed() or event.is_echo():
        return
    var key := Bindings.code(event) if event is InputEventKey else 0
    var back := key == KEY_ESCAPE or Bindings.back_click(event)
    var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
    if back or click or key in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
        get_viewport().set_input_as_handled()
        _finish(not back)
