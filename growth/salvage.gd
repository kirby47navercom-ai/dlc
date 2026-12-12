extends Node2D
## 일반 균열과 별개인 잔류 파편. 수동 이동과 자율 회수 모두 필드 시계만 쓴다.
const Rules = preload("res://growth/catalog.tres")
@export_range(0.05, 0.3) var tap_limit := 0.25
@export var pickup_radius := 86.0

@onready var field := get_parent()
var game
var state
var _last_x := 0.0
var _held := -1.0
var _bonus := Vector2i.ZERO
var catch_left := 0.0


func bind() -> void:
    if state != field.state:
        catch_left = 0
        _held = -1
    game = field.game
    state = field.state
    reset_distance_origin()
    $Shard.hide()


func reset_distance_origin() -> void:
    _last_x = game.hero.position.x


func _ground_clear() -> bool:
    var mask: int = field._regular_mask() & 7
    return field.zone == -1 and (int(field.area.mask) & mask) == mask


func refresh() -> void:
    $Shard.hide()
    if not _ground_clear():
        return
    var runs: Dictionary = state.runs
    if not runs.has("shard_cd"):
        runs.shard_cd = Rules.shard_seconds
    if runs.has("shard_site") and not field.emergency:
        $Shard.position = field.routes.get_child(int(runs.shard_site)).position - Vector2(0,84)
        $Shard.show()


func near_shard() -> bool:
    return $Shard.visible and $Shard.position.distance_to(game.hero.position - Vector2(0,84)) < pickup_radius


func collect() -> void:
    if not near_shard():
        return
    var runs: Dictionary = state.runs
    runs.erase("shard_site")
    runs.shards = int(runs.get("shards",0)) + 1
    runs.shard_walk = 0.0
    runs.shard_cd = Rules.shard_seconds if runs.shards < Rules.shard_limit else Rules.shard_late_seconds
    var amount: Vector2i = Rules.shard_reward
    if state.has("ANI_01"):
        amount.y += Rules.motion_shard_xp
    var precise: bool = game.hero.precision_pickup()
    if precise:
        amount.y = roundi(amount.y * (1.0 + Rules.precision_gain))
    _grant("정밀 회수  ·  미세 파편" if precise else "미세 파편", amount)


func _shard_tick(distance: float) -> void:
    if not _ground_clear() or field.emergency:
        return
    var runs: Dictionary = state.runs
    if runs.has("shard_site"):
        $Shard/Fragment.rotation = sin(field._clock*3) * 0.18
        $Shard.modulate.a = 0.45 if near_shard() else 1.0
        return
    runs.shard_walk = minf(Rules.shard_walk, runs.get("shard_walk",0.0) + distance)
    if runs.shard_walk < Rules.shard_walk or runs.shard_cd > 0:
        return
    var farthest := -1.0
    for i in 3:
        var dx: float = field.routes.get_child(i).position.x - game.hero.position.x
        if absf(dx) > farthest:
            farthest = absf(dx)
            runs.shard_site = i
    refresh()
    var direction := "왼쪽" if $Shard.position.x < game.hero.position.x else "오른쪽"
    game.hud.hint("%s 골목에 미세 파편 발생    ·    E   수거" % direction)
    game.save_now()


func field_tick(delta: float) -> void:
    var dx: float = game.hero.position.x - _last_x
    _last_x = game.hero.position.x
    # Count actual progress in the input direction. Wind, walking into a wall,
    # scripted wire movement and station transfers cannot wind the spring.
    var axis := Input.get_axis(game.hero.left_action, game.hero.right_action)
    var moved := absf(dx) if axis * dx > 0 and not field._wire_collect else 0.0
    if field.zone == -1:
        _shard_tick(moved)
    var tier: int = state.tune("OC_AUTO")
    if tier == 0:
        return
    catch_left = maxf(0.0, catch_left - delta)
    if moved == 0:
        return
    var runs: Dictionary = state.runs
    var distance: float = state.sweep_distance()
    runs.sweep_walk = minf(distance, runs.get("sweep_walk",0.0) + moved)
    if runs.sweep_walk < distance or runs.get("sweep_cd",0.0) > 0 or catch_left > 0:
        return
    var origin := _source(Rules.sweep_radius[tier-1])
    if origin.is_empty():
        return
    runs.sweep_cd = state.sweep_time(tier)
    runs.sweep_walk = 0.0
    catch_left = state.catch_seconds()
    _bonus = state.sweep_yield(tier)
    _grant(origin + "   ·   부엉이 급송", _bonus)


func _source(radius: int) -> String:
    if radius < 0 and field.zone >= 0:
        # Sample only places actually visited in this file, never locked districts.
        var visited := PackedInt32Array()
        for key in state.archive:
            if int(key) >= 0 and int(key) != field.zone:
                visited.append(int(key))
        if visited.size():
            visited.sort()
            var index := int(state.runs.get("dispatch",0)) % visited.size()
            state.runs.dispatch = index + 1
            return game.story.get_child(visited[index]).region
    if radius <= 0:
        return "구역 전역"
    for i in 4:
        if field._regular_mask() & (1 << i) and game.hero.position.distance_to(field.routes.get_child(i).position) <= radius:
            return "잔류 파편"
    return ""


func _grant(title: String, amount: Vector2i) -> void:
    var old := [state.stamps, state.xp, state.rank()]
    state.earn(amount.x,amount.y)
    var line: String = state.bonus_notice(old[0],old[1],old[2])
    field.get_node("Visuals").reward()
    field._update()
    if field.shop.visible:
        field.shop.refresh(title + "    " + line)
    else:
        game.hud.hint(title + "    " + line, 2.2)


func _process(delta: float) -> void:
    if _held >= 0:
        _held += delta
        if _held > tap_limit:
            _held = -1


func listen(event: InputEventKey) -> void:
    # A short E press can both inspect and catch. A long press belongs to the clue ring.
    if event.pressed:
        _held = 0.0 if catch_left > 0 and game.mode == game.Mode.FIELD else -1.0
    elif _held >= 0:
        _held = -1
        if catch_left <= 0:
            return
        catch_left = 0
        if state.current_chain() > 0:
            state.runs.chain_time = minf(state.chain_limit(), state.runs.chain_time + Rules.chain_extension)
        _grant("하이파이브 ×2   ·   추가 보상", _bonus)
