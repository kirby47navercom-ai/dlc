extends Control
## 현장과 동일한 SpriteFrames, 동일한 위상에서 재생하는 2구 필름 판독기.
const Film = preload("res://growth/film/frames.tres")
@export var hero_scene: PackedScene
@export var resident: SpriteFrames
@export var walker: PackedScene
var meetings := {}
var _guest: SpriteFrames
@export var owl: SpriteFrames
@export_range(0.5, 3.0) var period := 1.16
@export_range(0.1, 0.5) var detective_scale := 0.25
@export_range(0.1, 0.6) var citizen_scale := 0.35
@export_range(0.1, 0.7) var owl_scale := 0.39
@export_group("전환 비교 · 동작 이름과 재생 시간(초)")
@export var running := PackedStringArray(["run","run","ease","walk","brake","turn","walk","shift"])
@export var sprint_seconds := PackedFloat32Array([0.54,0.54,0.20,0.73,0.22,0.21,0.73,0.20])
@export var jump := PackedStringArray(["launch","up","apex","down","land","idle"])
@export var jump_seconds := PackedFloat32Array([0.09,0.36,0.29,0.39,0.31,0.32])
@export_range(0,32) var lift := 17.0
@export_range(135,175) var baseline := 164.0
var _elapsed := 0.0
var _left := false
var _step := 0
var _owned := false

var _books := {}
var _bank: SpriteFrames
var _action: StringName
var _phase := 0.0
var _stages := [-1,0]
var _count := 0
var _row := -1


func _ready() -> void:
    set_process(false)


func _read_reels() -> void:
    # 장면에 캐릭터나 카메라를 추가하지 않고 원본 리소스만 공유한다.
    var body := hero_scene.instantiate()
    for sprite: AnimatedSprite2D in body.get_node("Art").get_children():
        for key in sprite.sprite_frames.get_animation_names():
            _books[key] = sprite.sprite_frames
    body.free()
    var street := walker.instantiate()
    _guest = street.get_node("Walker").sprite_frames
    street.free()


func show_pair(row: int, model) -> void:
    if _books.is_empty():
        _read_reels()
    if _row != row:
        _phase = 0
        _elapsed = 0.0
        _left = false
        _step = 0
    _row = row
    _action = [&"walk", &"run", &"land", &"talk", &"walk", &"flight"][row]
    _stages = [[0,1],[1,2],[2,3],[0,4],[3,4],[-1,4]][row]
    _owned = model.has("ANI_%02d" % (row+1))
    var scale_factor := detective_scale
    var offset := Vector2(-512,-720)
    var base_y := baseline
    if row == 3:
        # 역장과 만나기 전에는 이름 없는 행인의 필름으로 시연한다.
        var seen: bool = meetings.get("1:npc",false)
        _bank = resident if seen else _guest
        _action = &"talk" if seen else &"Guest"
        scale_factor = citizen_scale
        offset = Vector2(-176,-425) if seen else Vector2(-176,-424)
        _stages[0] = 1 if model.has("GFX_03") else 0
    elif row == 5:
        _bank = owl
        scale_factor = owl_scale
        offset = Vector2(-224,-224)
        base_y = 85
    else:
        _bank = _books[_action]
    _count = _bank.get_frame_count(_action)
    for copy: Sprite2D in [$Draft, $Proof]:
        copy.scale.x = absf(copy.scale.x)
        copy.offset = offset
        copy.position.y = base_y
        copy.scale = Vector2.ONE * scale_factor
    if row == 2:
        $DraftText.text = "기본 도약"
        $ProofText.text = "보유 동작" if _owned else "복원 동작"
    elif row == 3:
        $DraftText.text = "원화 일부" if _stages[0] else "정지"
        $ProofText.text = "주민 몸짓"
    elif row == 5:
        $DraftText.text = "압수 직후"
        $ProofText.text = "원본 판독"
    else:
        $DraftText.text = "이전 %d프레임" % Film.cuts(_action, _stages[0], _count)
        $ProofText.text = "%s %d프레임" % ["보유" if _owned else "복원", Film.cuts(_action, _stages[1], _count)]
    if model.prior_film and row != 5:
        $ProofText.text = "원화 보존"
        _stages[1] = 4
    show()
    set_process(true)
    _process(0.0)


func _index(frame: int, stage: int) -> int:
    if _action == &"Guest":
        if stage == 0: return 0
        return Film.loop_index(frame,_count,Film.crowd_steps) if stage < 4 else frame
    if _action == &"talk":
        if stage == 0:
            return 0
        return Film.pose_index(frame, _count, Film.expressions) if stage < 4 else frame
    return Film.sample(_action, frame, _count, stage)


func _process(delta: float) -> void:
    if not is_visible_in_tree():
        return
    if _row in [1,2]:
        _sequence(delta)
    else:
        _phase = fposmod(_phase + delta / period, 1.0)
    var frame := clampi(floori(_phase * _count),0,_count-1)
    if _action == &"run":
        frame = (frame + 2) % _count
    $Draft.texture = _bank.get_frame_texture(_action, _index(frame, _stages[0]))
    $Proof.texture = _bank.get_frame_texture(_action, _index(frame, _stages[1]))


# 두 장의 필름이 한 시계를 쓴다. 방향과 공중 위치까지 공유하고 원화 수만 바꾼다.
func _sequence(delta: float) -> void:
    var gait := _row == 1
    var actions := running if gait else jump
    var times := sprint_seconds if gait else jump_seconds
    if actions.is_empty() or actions.size() != times.size():
        return
    _elapsed += delta
    while _elapsed >= maxf(times[_step],0.01):
        _elapsed -= maxf(times[_step],0.01)
        if actions[_step] in ["turn","pivot","walk_turn"]:
            _left = not _left
        _step = (_step + 1) % actions.size()
    _phase = _elapsed / maxf(times[_step],0.01)
    var next := StringName(actions[_step])
    if not _books.has(next):
        return
    _action = next
    _bank = _books[_action]
    _count = _bank.get_frame_count(_action)
    var height := 0.0
    if not gait and _step in [1,2,3]:
        var air := 0.0
        var before := 0.0
        for i in range(1,mini(4,times.size())):
            air += times[i]
            if i < _step: before += times[i]
        var time := (_elapsed + before) / maxf(0.01,air)
        height = 4.0 * lift * time * (1.0-time)
    for image: Sprite2D in [$Draft,$Proof]:
        image.scale.x = absf(image.scale.x) * (-1 if _left else 1)
        image.position.y = baseline - height
