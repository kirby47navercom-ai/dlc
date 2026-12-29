extends Sprite2D
## 같은 발 위치에서 촬영한 노라와 감압기의 필름을 손잡이의 높이로 맞춘다.
@export_range(0.08, 0.30, 0.005, "suffix:s") var reach_time := 0.15
@export_range(0.15, 0.6, 0.005, "suffix:s") var return_time := 0.36
## 손잡이 각 칸에 대응하는 장갑 자세. 0부터 시작한다.
@export var contact_poses := PackedInt32Array([7, 10, 11, 11, 12, 12, 12, 13, 13, 14, 14, 15, 15, 16, 16])
@export var cadence := PackedInt32Array([10, 3, 2, 1, 1])
var _action: Tween
var _stride := 1
var _return_duration := 0.0


func begin(hero: CharacterBody2D, device: Node2D, quick: bool, restored: bool) -> void:
    var speed := 0.5 if quick else 1.0
    var level: int = clampi(hero.film_stage(), 0, 4)
    _stride = cadence[level]
    _return_duration = return_time * speed
    # 색을 되찾기 전에는 몸 전체가 흰 실루엣이다. 손잡이를 당길 때도 기계의 검정에 묻히지 않게 한다.
    material = hero.art.material if hero.art.material else hero.clip.material
    hero.art.hide()
    hero.facing = 1.0
    frame = 0
    show()
    _action = create_tween()
    _action.tween_method(_pose.bind(0, contact_poses[0]), 0.0, 1.0, reach_time * speed)
    _action.tween_callback(device.pull.bind(quick, restored))


func follow_valve(valve: Sprite2D) -> void:
    if visible:
        # 손으로 밀고 있는 구간은 두 필름을 같은 칸에서 넘겨 빠른 작동에도 손이 뜨지 않는다.
        frame = contact_poses[mini(valve.frame, contact_poses.size() - 1)]


func let_go(hero: CharacterBody2D) -> void:
    if not visible:
        return
    _action = create_tween()
    _action.tween_interval(_return_duration * 0.1)
    _action.tween_method(_pose.bind(frame, hframes * vframes - 1), 0.0, 1.0, _return_duration * 0.9)
    _action.tween_callback(clear.bind(hero))


func _pose(ratio: float, first: int, last: int) -> void:
    if ratio >= 1.0:
        frame = last
    else:
        frame = mini(last, first + roundi((last - first) * ratio / _stride) * _stride)


func clear(hero: CharacterBody2D) -> void:
    if _action:
        _action.kill()
    _action = null
    hide()
    frame = 0
    hero.art.show()
