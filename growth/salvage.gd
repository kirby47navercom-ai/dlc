extends Node2D
## 일반 균열과 별개인 잔류 파편. 수동 이동과 자율 회수 모두 필드 시계만 쓴다.
const Rules = preload("res://growth/catalog.tres")
@export_range(0.05, 0.3) var tap_limit := 0.25
@export var pickup_radius := 86.0
@export_group("기송관 배달")
@export_range(500,6000,50) var route_length := 1550.0
@export_range(1,8,1) var fresh_runs := 6
@export_range(1,5,1) var resistance_step := 2
@export_range(1,6,1) var max_pressure := 5
@export var dispatch_reward := Vector2i(1,6)
@export_range(10,140,1) var magnet_reach := 58.0
@export_range(0.2,1.2,0.01) var flight_time := .49
var _transit: Tween
var _origin := Vector2.ZERO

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
    if _transit:
        _transit.kill()
    $Transit.hide()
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
        $Shard.place_on(field.routes.get_child(int(runs.shard_site)), game.world, game.world.get_node("Street/Floor").position.y)
        $Shard.tint(false, true, false, state.pixels())
        $Shard.show()


func near_shard() -> bool:
    return $Shard.visible and $Shard.position.distance_to(game.hero.position - Vector2(0,84)) < pickup_radius+extra_reach()


func collect() -> void:
    if not near_shard():
        return
    lift($Shard.source())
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
    if field._rescue_needed():
        var direction := "왼쪽" if $Shard.position.x < game.hero.position.x else "오른쪽"
        game.hud.hint("%s 골목에 미세 파편 발생    ·    E   수거" % direction)
    game.save_now()


func extra_reach() -> float:
    var amount := magnet_reach if state.research.proved("hat") else 0.0
    if state.research.proved("consent"):
        amount+=float(24+state.rare*3+state.research.count(6)*6)
    return amount


func lift(at: Vector2) -> void:
    if not state.research.proved("hat"):
        return
    if _transit:
        _transit.kill()
    _origin=at
    $Transit.show()
    _transit=create_tween()
    _transit.tween_method(_draw_mail,0.0,1.0,flight_time)
    _transit.tween_callback($Transit.hide)


func _draw_mail(t: float) -> void:
    var owl: Node2D = game.world.owl if field.zone<0 else game.owl
    var end := owl.global_position
    var middle := (_origin+end)*.5-Vector2(0,96)
    var arc := _origin.bezier_interpolate(middle,middle,end,t)
    $Transit.global_position=arc
    $Transit/Stamp.rotation=sin(t*TAU)*.5
    var trail := PackedVector2Array()
    for i in 6:
        var here := maxf(0.0,t-(5-i)*.035)
        trail.append(_origin.bezier_interpolate(middle,middle,end,here)-arc)
    $Transit/Trail.points=trail
    $Transit.modulate.a=minf(1,6.0*(1.0-t))


func tube_interval() -> float:
    var count := int(state.runs.get("deliveries_"+str(field.zone),0))
    var extra := 0 if count<fresh_runs else 1+floori(float(count-fresh_runs)/resistance_step)
    return minf(9400.0,route_length*mini(1+extra,max_pressure))


func _feed_tube(moved: float) -> void:
    if moved<=0 or not state.research.proved("tube"):
        return
    # 남은 압력은 구역을 옮겨도 비율로 보존한다. 전차 왕복 자체로는 채워지지 않는다.
    state.research.distance+=moved*route_length/tube_interval()
    if state.research.distance<route_length:
        return
    state.research.distance=fmod(state.research.distance,route_length)
    var district := "deliveries_"+str(field.zone)
    state.runs[district]=int(state.runs.get(district,0))+1
    var prior: int=state.rank()
    state.earn(dispatch_reward.x,dispatch_reward.y)
    state.runs.posted=int(state.runs.get("posted",0))+1
    # 재화가 들어올 때마다 화면을 가리지 않는다. 첫 배달과 레벨 변화만 알린다.
    if state.runs.posted==1 or prior!=state.rank():
        var message := "기송관 첫 배달    ·    우표 %d장    +%d XP" % [dispatch_reward.x,dispatch_reward.y]
        if prior!=state.rank():
            message = "게임 Lv. %d    ·    기송관 배달 완료" % state.rank()
        if not game.hud.notice.visible and field._mail<=0:
            game.hud.hint(message,1.9)
    lift(game.hero.global_position-Vector2(57*game.hero.facing,43))
    if prior!=state.rank() or (field.emergency and not field._rescue_needed()):
        field._update()
    else:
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
    if moved < maxf(78,delta*2200) and field._mail<=0:
        _feed_tube(moved)
    var tier: int = state.tune("OC_AUTO")
    # He cannot run errands while he lies still in Nora's arms.
    if tier == 0 or (field.zone >= 0 and game.story.carrying_otto(game.record)):
        catch_left = 0.0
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
    if field.workshop_open():
        field.shop.refresh(title + "    " + line)
    else:
        field.announce(title + "    " + line)


func _process(delta: float) -> void:
    if _held >= 0:
        _held += delta
        if _held > tap_limit:
            _held = -1


func cancel_tap() -> void:
    _held = -1.0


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
        field.get_node("Scout").scout()
