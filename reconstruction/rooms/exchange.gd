@tool
extends Sprite2D
## 한 장의 필드 시트에 두 사람과 펀치를 함께 그린다. 오른발 기준은 WitnessPlace다.
enum Beat { LISTEN, DRAW, OFFER, RECEIVE }
@export var page: Resource
@export_range(6,24,1,"suffix:fps") var rate := 12
@export_range(6,16,1,"suffix:fps") var idle_rate := 8
var beat := -1
var _elapsed := 0.0
var _stride := 1


func _validate_property(property: Dictionary) -> void:
    # 미리 본 큰 시트가 방에 저장되면 수첩의 미해결 기록까지 매번 읽게 된다.
    if property.name == &"texture":
        property.usage = PROPERTY_USAGE_NONE


func _ready() -> void:
    if Engine.is_editor_hint():
        if page and ResourceLoader.exists(page.film):
            texture = load(page.film)
    else:
        hide()


func stage(game, sheet: Texture2D) -> void:
    # 가설 지면이 열려 있을 때 두 사람을 배치한다. 그림만 교대하고 발밑 그림자는 유지한다.
    var hero = game.hero
    hero.global_position = $Nora.global_position
    hero.velocity = Vector2.ZERO
    hero.facing = 1.0
    hero.arrive()
    var camera: Camera2D = hero.get_node("Follow")
    camera.reset_smoothing()
    camera.force_update_scroll()
    game.owl.position = hero.position + Vector2(-game.owl_distance.x, game.owl_distance.y)
    game.owl.reset_flight()
    texture = sheet
    _stride = [0, 6, 4, 2, 1][clampi(game.state.motion_stage(), 0, 4)]
    frame = 0
    show()


## 토비가 내미는 줄을 0으로 삼는다. 이전 동작을 기다리지 않고 바로 앞 끝 자세에서 잇는다.
func follow_line(relative: int, delta: float) -> bool:
    var next := clampi(Beat.OFFER + relative, Beat.LISTEN, Beat.RECEIVE)
    var changed := beat != next
    if changed:
        beat = next
        _elapsed = 0.0
    else:
        _elapsed += delta
    var count := hframes * vframes / Beat.size()
    var idle := beat == Beat.LISTEN
    var cell := int(_elapsed * (idle_rate if idle else rate))
    if _stride == 0:
        cell = 0 if idle else count - 1
    elif idle:
        cell %= count
        cell -= cell % _stride
    elif cell < count - 1:
        cell -= cell % _stride
    else:
        cell = count - 1
    frame = beat * count + cell
    return changed and beat == Beat.DRAW
