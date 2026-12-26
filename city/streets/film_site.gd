extends Node2D
## 원본이 남은 기계나 광원. 서 있는 층과 관찰 방법 모두 맞아야 필름을 꺼낸다.
enum Method { INSPECT, VENT, REFLECTION }
@export_enum("pause","replace","cups","flower","punch","paper","boots","wing","consent") var film := ""
@export var action: String
@export var method := Method.INSPECT
@export var reach := Vector2(96, 26)
@export_range(1.0, 2.0, 0.05) var hold := 1.0
@onready var paper: Node2D = get_node_or_null("Sample")
@onready var _rest: Vector2 = paper.position if paper else Vector2.ZERO
@onready var step: Marker2D = $Footing
@onready var caption: Marker2D = $Caption
@onready var _floor := get_parent() as StaticBody2D
@onready var _detail: CanvasItem = get_node_or_null("Detail")
@onready var _motion: AnimationPlayer = get_node_or_null("Motion")
@onready var _steam: CPUParticles2D = get_node_or_null("Trace/Steam")
@onready var _reflection: Sprite2D = get_node_or_null("Detail/Water/Otto")
var ready_to_read := false
var _owl: Sprite2D


func _ready() -> void:
    set_process(false)


## A carried specimen enters the light only while the detective handles it.
func expose(t: float) -> void:
    if not paper:
        return
    paper.visible = t > .001
    var lift := smoothstep(.0, .39, t)
    paper.position = _rest + Vector2(-36,54) * (1.0-lift)
    paper.rotation = -.24 * (1.0-lift)
    paper.modulate.a = smoothstep(.0, .18, t)
    paper.get_node("Rays").modulate.a = smoothstep(.29, .62, t)


func refresh(city: Node) -> void:
    # 필름이 남아 있는지는 수첩만 판정한다. 근접 거리에 따라 설비를 생성하지 않는다.
    var available: bool = city.growth.dossier.film_ready(film)
    if _floor and not _floor.available:
        available = false
    ready_to_read = available
    $Trace.visible = available
    if _detail:
        _detail.visible = available and (city.pixel if method == Method.REFLECTION else city.thermal)
    if _reflection:
        _owl = city.owl
        set_process(_detail.visible)
        if _detail.visible:
            _process(0.0)
    var moving: bool = available and city.state.people_restored() \
            and not (city.hud.preferences and city.hud.preferences.values.motion)
    if _steam:
        _steam.emitting = moving
        _steam.visible = moving
    if _motion:
        if not moving:
            if _motion.is_playing():
                _motion.play(&"RESET")
                _motion.advance(0.0)
                _motion.stop(true)
        elif _motion.current_animation != &"expose":
            _motion.play(&"expose")


func _process(_delta: float) -> void:
    # 오토의 실제 비행 그림을 수조 너비 안에만 비춘다. 높은 수문 위에서는 닿지 않는다.
    var above := to_local(_owl.global_position)
    _reflection.visible = above.y > -545 and absf(above.x) < 217.0
    if _reflection.visible:
        _reflection.position.x = above.x
        _reflection.texture = _owl.texture
        _reflection.flip_h = _owl.flip_h


func within(city: Node) -> bool:
    if not ready_to_read or not city.hero.is_on_floor():
        return false
    var distance: Vector2 = (city.hero.global_position - step.global_position).abs()
    if distance.x > reach.x or distance.y > reach.y:
        return false
    match method:
        Method.VENT:
            return city.thermal or city.hero.crouched
        Method.REFLECTION:
            return city.pixel
    return true
