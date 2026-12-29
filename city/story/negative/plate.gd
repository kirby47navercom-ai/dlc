extends Control
const Trace := preload("res://city/story/negative/trace.gd")
@onready var trace: Trace = $Trace
## 움직이는 원화와 조사 지점은 같은 좌표계를 쓴다. 현재 원판만 재생한다.
@export var reels: Array[Texture2D]
@export_range(6, 24, 1) var fps := 12
@export_range(0.1, 2.0, 0.01) var aperture := 0.48
@export_range(0.1, 5.0, 0.05) var pause := 1.85
@export_range(6, 100, 1) var pointer_size := 67
@onready var film := $Picture
var _t := 0.0
var _frame := -1
var _screen := 1.0
var _flash := 0.0
var _still := false
var holding := false
var _aim := 0
var _tick := 0.0
var _preferences: Node
var _reduced := false


func _ready() -> void:
    film.material = film.material.duplicate()
    film.material.set_shader_parameter("develop", 0.0)
    _screen = film.material.get_shader_parameter("screen")
    _preferences = get_tree().get_first_node_in_group(&"player_preferences")
    if _preferences:
        _preferences.changed.connect(_lighting)
        _lighting()
    _frame_at(0)


func _lighting() -> void:
    _reduced = _preferences.values.motion != 0
    film.material.set_shader_parameter("reduced", _reduced)
    film.material.set_shader_parameter("gentle", _preferences.values.soft_light != 0)
    if _reduced:
        film.material.set_shader_parameter("develop", 1.0)


func _frame_at(i: int) -> void:
    if _frame == i:
        return
    _frame = i
    film.texture = reels[i / 9]
    film.frame = i % 9


func _process(delta: float) -> void:
    _t += delta
    if not _reduced and _t < aperture + delta:
        film.material.set_shader_parameter("develop", smoothstep(0.0, aperture, _t))
    if _flash > 0.0:
        _flash = maxf(_flash-delta*1.7, 0.0)
        film.material.set_shader_parameter("flare", 1.0-_flash)
    var sweep: float = film.material.get_shader_parameter("screen")
    if not is_equal_approx(sweep, _screen):
        film.material.set_shader_parameter("screen", move_toward(sweep, _screen, 1.35*delta))
    if holding: return
    if _still:
        _tick = move_toward(minf(_tick, 26.0), _aim, delta*fps*1.45)
        _frame_at(roundi(_tick))
    else:
        _tick = fmod(_tick + delta * fps, 27.0 + pause*fps)
        _frame_at(mini(26, int(_tick)))
    # 프레임 고정과 역재생 때는 필름 표면의 먼지와 바깥 빗방울도 그 자리에 붙는다.
    film.material.set_shader_parameter("reel_time", _tick / fps)


func at(i: int) -> Vector2:
    return $Pins.get_child(i).position


func nearest(p: Vector2) -> int:
    for i in $Pins.get_child_count():
        var pin := $Pins.get_child(i) as Node2D
        if (p-pin.position).length() <= pointer_size*pin.scale.x:
            return i
    if has_node("Docket") and $Docket.get_rect().has_point(p):
        for i in 4:
            if absf(p.y-at(i).y) < 41.0: return i
    if has_node("Strap") and (p.distance_to($Strap.position) < 99 or p.distance_to($Letter.position) < 100):
        return 2
    return -1


func refresh(reading, effect: bool) -> void:
    var p := at(reading.point)
    film.material.set_shader_parameter("chosen", (p - film.position) / size)
    if effect:
        _flash = 1.0
    _screen = reading.raised / float(reading.COATS) if reading.sheet == 1 else 1.0
    if reading.sheet == 0:
        _still = reading.side == 0 and not reading.found
        _aim = [0,8,20][reading.time]
        # 시계·정지·발톱을 짚는 동안에는 단서음 위로 빗소리가 겹치지 않는다.
        $Rain.listen(1. if reading.found else (.38 if _still else 0.))
    if reading.sheet == 1:
        film.material.set_shader_parameter("selvage", reading.has_aid(reading.Aid.SEAM))
        film.material.set_shader_parameter("overlay", reading.has_aid(reading.Aid.HALFWAY) and reading.raised==2)
    if has_node("Docket"):
        holding = reading.has_aid(reading.Aid.HOLD) and reading.side==1 and reading.raised>0 and not reading.found
        $Docket.apply(reading)
    trace.observe(reading, effect)
