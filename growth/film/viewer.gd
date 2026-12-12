extends Control
## 현장과 동일한 SpriteFrames, 동일한 위상에서 재생하는 2구 필름 판독기.
const Film = preload("res://growth/film/frames.tres")
@export var hero_scene: PackedScene
@export var resident: SpriteFrames
@export var owl: SpriteFrames
@export_range(0.5, 3.0) var period := 1.16
@export_range(0.1, 0.5) var detective_scale := 0.307
@export_range(0.1, 0.6) var citizen_scale := 0.35
@export_range(0.1, 0.7) var owl_scale := 0.39

var _books := {}
var _bank: SpriteFrames
var _action: StringName
var _phase := 0.0
var _stages := [-1,0]
var _count := 0
var _row := -1


func _ready() -> void:
    # 장면에 캐릭터나 카메라를 추가하지 않고 원본 리소스만 공유한다.
    var body := hero_scene.instantiate()
    for sprite: AnimatedSprite2D in body.get_node("Art").get_children():
        for key in sprite.sprite_frames.get_animation_names():
            _books[key] = sprite.sprite_frames
    body.free()
    set_process(false)


func show_pair(row: int, model) -> void:
    if _row != row:
        _phase = 0
    _row = row
    _action = [&"walk", &"run", &"land", &"talk", &"walk", &"flight"][row]
    _stages = [[0,1],[1,2],[2,3],[0,4],[3,4],[-1,4]][row]
    var owned: bool = model.has("ANI_%02d" % (row+1))
    var scale_factor := detective_scale
    var offset := Vector2(-512,-720)
    var base_y := 167
    if row == 3:
        _bank = resident
        scale_factor = citizen_scale
        offset = Vector2(-176,-425)
        _stages[0] = 1 if model.has("GFX_03") else 0
    elif row == 5:
        _bank = owl
        scale_factor = owl_scale
        offset = Vector2(-224,-224)
        base_y = 97
    else:
        _bank = _books[_action]
    _count = _bank.get_frame_count(_action)
    for copy: Sprite2D in [$Draft, $Proof]:
        copy.offset = offset
        copy.position.y = base_y
        copy.scale = Vector2.ONE * scale_factor
    if row == 3:
        $DraftText.text = "원화 일부" if _stages[0] else "정지"
        $ProofText.text = "주민 몸짓"
    elif row == 5:
        $DraftText.text = "압수 직후"
        $ProofText.text = "원본 판독"
    else:
        $DraftText.text = "이전 %d프레임" % Film.cuts(_action, _stages[0], _count)
        $ProofText.text = "%s %d프레임" % ["보유" if owned else "복원", Film.cuts(_action, _stages[1], _count)]
    if model.prior_film and row != 5:
        $ProofText.text = "원화 보존"
        _stages[1] = 4
    show()
    set_process(true)
    _process(0.0)


func _index(frame: int, stage: int) -> int:
    if _action == &"talk":
        if stage == 0:
            return 0
        return Film.pose_index(frame, _count, Film.expressions) if stage < 4 else frame
    return Film.sample(_action, frame, _count, stage)


func _process(delta: float) -> void:
    if not is_visible_in_tree():
        return
    _phase = fposmod(_phase + delta / period, 1.0)
    var frame := floori(_phase * _count)
    $Draft.texture = _bank.get_frame_texture(_action, _index(frame, _stages[0]))
    $Proof.texture = _bank.get_frame_texture(_action, _index(frame, _stages[1]))
