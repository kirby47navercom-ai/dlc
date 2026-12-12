extends Control
## ‘표정과 반사광’이 바꾸는 대화 원화를 실제 대화지와 같은 잘림 범위로 비교한다.
@export var cast: Resource
@export var sticker: ShaderMaterial
@export var witnesses := PackedStringArray(["마르코","그레타","클라라","레오","토비","베르너"])
@export_range(0.65,2.0) var interval := 1.18
@export_range(0.10,0.75) var anticipation := 0.32
@export var reactions := PackedInt32Array([6,5,7,8])
var _paper := {}
var _guest_count := 1
var _early := false
var _painted := true
var _seconds := 0.0
var _turn := 0
var _changed := false


func _ready() -> void:
    set_process(false)


func compare(enabled: bool, state) -> void:
    visible = enabled
    set_process(enabled)
    if not enabled: return
    _turn = 0
    _early = state.rank() < 6
    _painted = state.has("GFX_01")
    # 아직 만나지 않은 증인은 먼저 보여 주지 않는다.
    _guest_count = 0
    for i in witnesses.size():
        if state.has(state.STORY_BADGES[i]):
            _guest_count += 1
    $Current.visible = state.has("SYS_INTER") or state.has("UI_GUIDE")
    _next()


func _print(slot: TextureRect, pose: Texture2D, paint: bool) -> void:
    var key := [pose,paint]
    if not _paper.has(key):
        _paper[key] = cast.sticker_for(pose,sticker,paint)
    slot.texture = pose
    slot.material = _paper[key]


func _detective() -> bool:
    return _guest_count == 0 or (_early and _turn%2 == 0)


func _pair() -> Array:
    var index := (_turn/2 if _early else _turn) % _guest_count
    return cast.guests[witnesses[index]]


func _next() -> void:
    _seconds = 0
    _changed = false
    var first: Texture2D = cast.expressions[0] if _detective() else _pair()[0]
    _print($Current,first,_painted)
    _print($Next,first,true)


func _process(delta: float) -> void:
    if not is_visible_in_tree(): return
    _seconds += delta
    if _seconds >= interval:
        _turn += 1
        _next()
    if not _changed and _seconds >= anticipation:
        _changed = true
        if _detective() and not reactions.is_empty():
            var cycle := _turn if _guest_count == 0 else _turn/2
            var index := clampi(reactions[cycle % reactions.size()]-1, 0, cast.expressions.size()-1)
            # 레벨 6에서 먼저 되찾은 탐정의 표정은 양쪽에 함께 반영한다.
            if not _early and $Current.visible:
                _print($Current,cast.expressions[index],_painted)
            _print($Next,cast.expressions[index],true)
        elif not _detective():
            _print($Next,_pair()[1],true)
