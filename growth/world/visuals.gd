extends Node2D
## 두 월드의 같은 복원 효과. 말풍선과 패치 연출은 해상도 필터 뒤에 그린다.

const Paragraph = preload("res://interface/press/paragraph.gd")

@export_group("원경")
@export var vista: ShaderMaterial
@export var cloth: ShaderMaterial
@export var rail_speed := 176.0
@export var rail_interval := 24.0
@export_range(.0,1.,.01) var exposed_clouds := .83
@export_range(.2,4.0,.1) var uncover_seconds := 1.45
var _weather: Tween
var _daylight := .0
@export_group("대화 중의 거리")
@export_range(0.05,0.55,0.01,"suffix:s") var settle_seconds := 0.21
@export_range(0,1,0.05) var reflection_ratio := 0.6
@export_range(0.2,1,0.05) var walking_ratio := 0.5
@export_group("행인")
@export_range(0, 320, 1, "or_greater", "suffix:px/s") var pass_speed := 96.0
@export_range(60, 240) var dialogue_space := 148.0
@export_range(0, 100) var crossing_space := 54.0
## 곁을 지나간 행인의 한마디를 읽을 시간. 조사 안내와 설계자 메모가 우선한다.
@export_range(2.0, 6.0, 0.25, "suffix:s") var remark_seconds := 4.5
## 걷는 방향을 오른쪽으로 맞춘 원화의 중심 기준 좌표(px). X는 뒷발 끝, Y는 앞발 뒤꿈치.
## 지지발이 이동하는 거리에 맞춰 한 걸음의 길이를 정한다.
@export var walker_foot_span: Dictionary[StringName, Vector2] = {
    &"Courier": Vector2(-73, 79),
    &"Guest": Vector2(-76, 90),
    &"Baker": Vector2(-55, 97),
    &"Maker": Vector2(-60, 88)
}
## 한 걸음에서 두 발의 하중이 겹치는 구간의 비율.
@export_range(0.01, 0.24, 0.01) var foot_transfer := 0.12
## 구역마다 행인의 배치는 달라져도 같은 사람의 키는 유지한다.
@export var walker_scale: Dictionary[StringName, float] = {
    &"Courier": 1.00018,
    &"Guest": 0.98552,
    &"Baker": 0.96834,
    &"Maker": 1.00902
}
@export_group("우체국부터 의회 탑까지")
@export var shadows := PackedColorArray([
    Color("527fb1"), Color("5e91c1"), Color("96578a"), Color("579492"),
    Color("866f99"), Color("41729b"), Color("5e64a8")
])
@export var sunlight := PackedColorArray([
    Color("ffe0a6"), Color("ffdb9b"), Color("ffab70"), Color("ffeca7"),
    Color("ffce96"), Color("84f7f5"), Color("ffdbaf")
])

var _game
var _focusing: Tween
var _conversation := 0.0
var _talking := false
var _state
var _world: Node2D
var _sky: Sprite2D
var _hero
var _owl: Sprite2D
var _zone := -1
var _index := 0
var _width := 6400.0
var _grade: ShaderMaterial
var _outfits: Array[ShaderMaterial] = []
var _original_ink: Dictionary[CanvasItem, Material] = {}
var _motion := Vector2.ZERO
var _spring := Vector2.ZERO
var _fabric_phase := 0.0
var _strength := 1.0
var _train_time := 2.6
var _distance := 0.0
var _passerby: Node2D
var _remark_left := 0.0
var _last_line := ""
var _wing_phase := 0.0
var _wakes := 0.0
var _moving_cloth := false
var _dust := {}
const CAST := [&"Courier", &"Guest", &"Baker", &"Maker"]


func _ready() -> void:
    _hide_effects()
    _grade = $Light/Filter.material
    for plume in $Weather.get_children():
        _dust[plume] = plume.amount


func dialogue(active: bool, display: ShaderMaterial) -> void:
    if active == _talking:
        return
    _talking = active
    if _focusing:
        _focusing.kill()
    _focusing = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _focusing.tween_method(_exposure.bind(display),_conversation,float(active),settle_seconds)


func _exposure(amount: float, display: ShaderMaterial) -> void:
    _conversation = amount
    var glint := lerpf(1.0,reflection_ratio,amount)
    display.set_shader_parameter("glint",glint)
    vista.set_shader_parameter("glint",glint)
    _grade.set_shader_parameter("glint",glint)


func bind(game: Node, state, zone: int) -> void:
    $Discovery.cancel()
    if is_instance_valid(_hero) and _hero.is_connected("dashed", $Patch.steam):
        _hero.disconnect("dashed", $Patch.steam)
    if not state:
        _hide_effects()
        return
    _game = game
    _state = state
    _zone = zone
    if _weather:
        _weather.kill()
    _daylight=0.0
    vista.set_shader_parameter("weather",0.0)
    _index = maxi(_zone, 0)
    _world = game.world if _zone < 0 else game.street
    _hero = game.hero
    _owl = game.world.get_node("Owl") if _zone < 0 else game.owl
    $Patch.bind(game, state, _owl)
    _hero.connect("dashed", $Patch.steam)
    _width = _hero.get_node("Follow").limit_right
    # In town the walker passes in front of the entire fixture, including its contents.
    # The opening keeps the suspended cap and capsule in front of the lane.
    $Crowd.z_index = 1 if _zone >= 0 else -1
    _sky = _world.get_node("City" if _zone < 0 else "Vista") as Sprite2D
    _sky.z_index = -5
    _world.get_node("Daylight").z_index = -4
    _world.get_node("Quay").z_index = -2
    if _zone < 0:
        _world.get_node("PostOffice").z_index = -2
        _world.get_node("PneumaticTube").z_index = -2
    else:
        _world.get_node("Decor").z_index = -2
        var layer := game.get_node_or_null("PixelLayer/Resolution") as ColorRect
        if layer:
            layer.material.set_shader_parameter("daylight", true)
            layer.material.set_shader_parameter("sky_tint", sunlight[_index])
            layer.material.set_shader_parameter("shade_tint", shadows[_index])
    var anchors := $Anchors.get_child(_index)
    $Lectern.position = anchors.get_node("Memo").position
    $Vent.position = anchors.get_node("Outlet").position
    $Vent.visible = _state.has("SYS_PRESS")
    $Viaduct.position.y = anchors.get_node("HighLine").position.y
    $Viaduct/ViaductRibs.modulate = shadows[_index].lerp(sunlight[_index], 0.41)
    _passerby = null
    $Voices.hide()
    _grade.set_shader_parameter("shadow", shadows[_index])
    _grade.set_shader_parameter("sunlight", sunlight[_index])
    _dress_walkers(_index)
    for ghost in $Wake.get_children():
        ghost.modulate.a = 0.0
        ghost.hide()
    _train_time = 2.6
    _distance = 0
    show()
    set_process(true)
    refresh()


func _dress_walkers(index: int) -> void:
    for person in $Crowd.get_children():
        var slot: int = (person.get_index() + index) % CAST.size()
        var gait := person.get_node("Walker") as AnimatedSprite2D
        person.scale = Vector2.ONE * float(walker_scale.get(CAST[slot], 1.0))
        person.modulate.a = 1.0
        gait.pause()
        gait.animation = CAST[slot]
        gait.set_frame_and_progress(0, 0.0)
        # 원화는 앞의 두 행인이 오른쪽을, 나머지 두 행인은 왼쪽을 본다.
        var rightward: bool = person.get_index() % 2 == 0
        gait.flip_h = (slot < 2) != rightward
        person.get_node("Contacts").scale.x = 1.0 if rightward else -1.0


const Film = preload("res://growth/film/frames.tres")
var _limited_crowd := false


func _walk_pose(person: Node2D, travelled: float, show_contacts: bool) -> void:
    var gait := person.get_node("Walker") as AnimatedSprite2D
    var span: Vector2 = walker_foot_span[gait.animation] * absf(gait.scale.x)
    var step := maxf(1.0, (span.y - span.x) * absf(person.scale.x))
    # 양발 접지 자세에서 시작해 반 주기 뒤 반대 발을 디딘다.
    var phase := fposmod(travelled / step, 2.0)
    var count := gait.sprite_frames.get_frame_count(gait.animation)
    var cursor := fposmod(phase * count * 0.5 + 0.5, count)
    var frame := floori(cursor)
    if _limited_crowd:
        frame = Film.loop_index(frame, count, Film.crowd_steps)
    gait.set_frame_and_progress(frame, fmod(cursor, 1.0))
    var contacts := person.get_node("Contacts") as Node2D
    contacts.visible = show_contacts
    if not show_contacts:
        return
    for side in 2:
        # 몸이 전진하는 만큼 접지점을 뒤로 보내, 하중을 실은 발의 그림자가 길 위에 남게 한다.
        var foot := contacts.get_child(side) as Sprite2D
        var time_in_step := fposmod(phase + side + 0.5, 2.0) - 0.5
        foot.position.x = lerpf(span.y, span.x, time_in_step)
        foot.modulate.a = 1.0 - smoothstep(0.0, foot_transfer, maxf(-time_in_step, time_in_step - 1.0))


func refresh() -> void:
    if not is_instance_valid(_world):
        return
    var level: int = _state.rank()
    if _zone >= 0:
        _street_lighting()
    $Patch.refresh(level)
    if level == 1 and not _state.badges.any(func(item): return _state.has(item.id)):
        _hide_effects()
        return
    show()
    set_process(true)
    var detail: bool = _state.has("GFX_01")
    var eyes: bool = _state.has("GFX_02")
    var film: bool = _state.has("GFX_06")
    var dusk: bool = level >= 12 and _state.settings.get("dusk", false)
    _strength = 1.0 + .1 * _state.tune("OC_WORLD")
    var archive: bool = _state.has("ECO_ARCHIVE")
    if detail or level >= 8 or archive:
        _sky.material = vista
    if detail and _outfits.is_empty():
        for clip in _hero.art.get_children():
            if not clip is AnimatedSprite2D:
                continue
            var material := cloth.duplicate() as ShaderMaterial
            _original_ink[clip] = clip.material
            clip.material = material
            _outfits.append(material)
        var metal := cloth.duplicate() as ShaderMaterial
        metal.set_shader_parameter("owl", true)
        _original_ink[_owl] = _owl.material
        _owl.material = metal
        _outfits.append(metal)
    vista.set_shader_parameter("print", detail)
    vista.set_shader_parameter("glass", _state.has("GFX_03"))
    $Cloudbank.visible = archive or (level >= 8 and not _state.has("GFX_03"))
    $Cloudbank.material.set_shader_parameter("open_sky", not _state.has("GFX_03"))
    vista.set_shader_parameter("clouds", level >= 8 or archive)
    vista.set_shader_parameter("archive", archive)
    var clear_sky:=0.0
    if _state.research.proved("sun") and _zone in [0,2,3,4,6]:
        clear_sky=exposed_clouds if _zone==6 else exposed_clouds*.54
    if not is_equal_approx(_daylight,clear_sky):
        _daylight=clear_sky
        if _weather:
            _weather.kill()
        _weather=create_tween().set_trans(Tween.TRANS_SINE)
        _weather.tween_property(vista,"shader_parameter/weather",clear_sky,uncover_seconds)
    $Viaduct.visible = _state.has("GFX_04") or archive
    $Viaduct/Returning.visible = archive and _state.has("GFX_04")
    var pressure: bool = _state.has("SYS_PRESS")
    $Vent.visible = pressure
    $Vent.emitting = pressure
    $Vent.amount = roundi(20 * _strength)
    $Wings.visible = _state.has("ECO_CALL")
    _moving_cloth = _state.has("GFX_05")
    for material in _outfits:
        material.set_shader_parameter("print", detail)
        material.set_shader_parameter("eyes", eyes)
        material.set_shader_parameter("rim", _state.has("GFX_07"))
        material.set_shader_parameter("enamel", level >= 11)
        material.set_shader_parameter("swing", 0.0)
        material.set_shader_parameter("lift", 0.0)
    $Light.visible = film or dusk
    _grade.set_shader_parameter("strength", .29 if film else 0.0)
    _grade.set_shader_parameter("dusk", dusk)
    _limited_crowd = not _state.people_restored()
    $Crowd.visible = level > 1 and _state.has("ECO_TOWN")
    $Wake.visible = level >= 13
    $Lectern.visible = level >= 14
    _plume($Weather/Breath, eyes)
    _plume($Weather/Blossoms, film and petals())
    _plume($Weather/Paper, film and not petals())
    _process(0.0)


func _street_lighting() -> void:
    var painted: bool = _state.has("GFX_03")
    var light: bool = _state.has("GFX_04")
    for fixture in _world.get_node("Decor").get_children():
        if fixture.has_node("Exhaust"):
            var plume: CPUParticles2D = fixture.get_node("Exhaust")
            plume.visible = _state.has("GFX_02")
            plume.emitting = plume.visible
        if fixture.material is ShaderMaterial and fixture.material.shader == preload("res://city/streets/foliage.gdshader"):
            fixture.material.set_shader_parameter("breeze", painted)
        if fixture.has_node("Light"):
            fixture.get_node("Light").visible = light
            fixture.get_node("Light").modulate = sunlight[_index]
        if fixture.has_node("Contact"):
            fixture.get_node("Contact").visible = painted
        if fixture.has_node("ContactEast"):
            fixture.get_node("ContactEast").visible = painted
        if fixture.has_node("PipeShade"):
            fixture.get_node("PipeShade").visible = painted
    for path in _world.get_node("Paths").get_children():
        if path.has_node("Structure"):
            path.get_node("Structure").visible = painted
    for point in _world.get_node("Points").get_children():
        if point.has_node("Icon/Route"):
            point.get_node("Icon/Route").visible = _state.has("GFX_07") and _state.has("UI_MAP")


func petals() -> bool:
    return _index in [0, 3, 6]


func _plume(node: CPUParticles2D, enabled: bool) -> void:
    var count := roundi(_dust[node] * _strength)
    if count != node.amount:
        node.amount = count
    node.visible = enabled
    node.emitting = enabled


func discovery(at: Node2D) -> void:
    if _state and _state.rank() >= 2 and is_instance_valid(at):
        $Discovery.find_at(at.global_position, _hero, _state.has("GFX_01"))
        _game.get_node("PixelLayer/Optics").inspect(at.global_position)


func reward() -> void:
    $Patch.reward()


func chain_tick(catch_left := 0.0) -> void:
    $Patch.chain_tick(catch_left)


func patch(id := "") -> void:
    if id == "SYS_PRESS":
        $Release.global_position = _hero.global_position - Vector2(0, 10)
        $Release.restart()
        if _zone < 0:
            var tube := _world.get_node("PneumaticTube")
            var rest: float = tube.position.x
            var recoil := tube.create_tween()
            for shake in [4, -3, 2, -1, 0]:
                recoil.tween_property(tube, "position:x", rest + shake, .044)
    $Patch.restore(id)


func _hide_effects() -> void:
    $Discovery.cancel()
    if is_instance_valid(_sky) and _sky.material == vista:
        _sky.material = null
    for sprite in _original_ink:
        if is_instance_valid(sprite):
            sprite.material = _original_ink[sprite]
    _original_ink.clear()
    _outfits.clear()
    _motion = Vector2.ZERO
    _spring = Vector2.ZERO
    _fabric_phase = 0.0
    hide()
    $Light.hide()
    $Patch.clear()
    _passerby = null
    $Voices.hide()
    set_process(false)


func _process(delta: float) -> void:
    if not is_instance_valid(_world) or not _world.is_inside_tree() or not is_visible_in_tree():
        _hide_effects()
        return
    align_view()
    if $Viaduct.visible:
        _train_time = fmod(_train_time + delta, rail_interval / _strength)
        var x := _train_time * rail_speed - 231.0
        $Viaduct/Engine.position.x = x
        $Viaduct/Cloud.position.x = x + 97
        $Viaduct/Returning.position.x = 1820 - fmod(_train_time + rail_interval * .61 / _strength, rail_interval / _strength) * rail_speed
    if $Wings.visible:
        _wing_phase = fmod(_wing_phase + delta * 11.0, TAU)
        $Wings.global_position = _owl.global_position
        $Wings/Left.rotation = sin(_wing_phase) * .35
        $Wings/Right.rotation = -$Wings/Left.rotation
        $Wings.modulate.a = .49 + .4 * cos(_wing_phase)
    if _moving_cloth:
        _fabric(delta)
    if $Wake.visible:
        _wake(delta)
    $Patch.follow()
    _town(delta)


func align_view() -> void:
    var view := get_viewport()
    var middle := view.get_visible_rect().get_center()
    var scroll := (view.canvas_transform.affine_inverse() * middle).x - middle.x
    vista.set_shader_parameter("scroll", scroll)
    $Weather.position.x = scroll
    if $Cloudbank.visible:
        $Cloudbank.position.x = scroll
        $Cloudbank.material.set_shader_parameter("scroll", scroll)
    if $Viaduct.visible:
        $Viaduct.position.x = scroll
        var ribs: Node2D = $Viaduct/ViaductRibs
        var span: float = ribs.get_child(1).position.x - ribs.get_child(0).position.x
        ribs.position.x = 125.0 - fposmod(scroll * .33, span)


func _fabric(delta: float) -> void:
    # A damped spring follows the acceleration and release of a dash, jump or landing.
    var clip: AnimatedSprite2D = _hero.clip
    var target := Vector2(absf(_hero.velocity.x) * .003, _hero.velocity.y * .003)
    _fabric_phase = fmod(_fabric_phase + delta * 2.4, TAU)
    target += Vector2(sin(_fabric_phase), cos(_fabric_phase)) * 1.15
    # 관성은 짧은 고정 간격으로 계산해 30Hz에서도 급회전 직후의 흔들림을 억제한다.
    var left := minf(delta, 0.1)
    while left > 0.0:
        var step := minf(left, 1.0 / 120.0)
        _spring += ((target - _motion) * 99.0 - _spring * 13.0) * step
        _motion = (_motion + _spring * step).limit_length(3.0)
        left -= step
    # 방향 전환 원화에는 포니테일의 반동이 이미 그려져 있다.
    if clip == _hero.get_node("Art/Turn"):
        return
    clip.material.set_shader_parameter("swing", _motion.x)
    clip.material.set_shader_parameter("lift", _motion.y)


func _wake(delta: float) -> void:
    for ghost in $Wake.get_children():
        if not ghost.visible:
            continue
        ghost.modulate.a = maxf(ghost.modulate.a - 1.45 * delta, 0)
        ghost.visible = ghost.modulate.a > 0
    _wakes -= delta
    if _wakes > 0 or _hero.velocity.length() < 240.0:
        return
    _wakes = .054
    var echo := $Wake.get_child(0) as Sprite2D
    $Wake.move_child(echo, -1)
    var clip: AnimatedSprite2D = _hero.clip
    echo.texture = clip.sprite_frames.get_frame_texture(clip.animation, clip.frame)
    echo.offset = clip.offset
    echo.flip_h = clip.flip_h
    echo.global_transform = clip.global_transform
    echo.modulate.a = .25
    echo.show()


# 해결한 지역의 의문은 거둔다. 우편을 돌려준 뒤에는 주민이 겪은 변화를 들려준다.
func _passerby_line() -> String:
    if _zone >= 0 and _game.record.level == 7:
        return _state.CATALOG.after_chatter[_index]
    if _zone >= 0 and _game.has("won"):
        return ""
    return _state.chatter[_index]


func _town(delta: float) -> void:
    var speaker: Node2D
    var best := 202.0
    _remark_left = maxf(0.0, _remark_left - delta)
    var point: Vector2 = _hero.global_position
    if $Crowd.visible:
        # At 1× half the walkers are off stage. Shorten the interval, not the stride.
        var dialogue: bool = _game.mode == _game.Mode.TALK
        var subject: Node2D = _game.points.get_node("NPC") if _zone >= 0 else null
        var square: Node2D = _world.get_node("Square") if _zone == 1 else null
        var replay: Node2D = _game.get_node("Echo") if _zone >= 0 and _game.echo_left > 0.0 else null
        var exhibit: Node2D = _game.projection if replay and is_instance_valid(_game.projection) and _game.projection.visible else null
        var center: float = exhibit.get_node("Focus").global_position.x if exhibit else 0.0
        var route := _width + 240.0
        var period := route * 2.0 / _strength
        var show_contacts: bool = _state.has("GFX_03")
        var pace := pass_speed * lerpf(1.0,walking_ratio,_conversation)
        # Poses and foot shadows are functions of distance. Keep the walk
        # and fades running off camera, then place the feet before the walker
        # enters the frame, even when the camera zooms out or jumps.
        var crowd: Node2D = $Crowd
        var on_stage := is_inside_tree()
        var view := Rect2()
        if on_stage:
            view = (crowd.get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()).grow(320)
        var spacing := period / maxi(1, crowd.get_child_count())
        var east := .41 * spacing
        var west := .01 * spacing
        var witness_x := 0.0
        if subject:
            # Opposite lanes pass the witness one interval apart. Their paths cross
            # farther up the street, even when a world upgrade changes the density.
            witness_x = crowd.to_local(subject.get_node("Icon").global_position).x
            west = east + _width - 2.0 * witness_x
        # The returning witnesses form one group. Don't let passersby flash
        # back into view in the gaps between the speakers.
        var square_left := INF
        var square_right := -INF
        if square and square.visible:
            for guest in square.get_children():
                var guest_x: float = guest.global_position.x
                square_left = minf(square_left, guest_x)
                square_right = maxf(square_right, guest_x)
        _distance = fmod(_distance + delta * pace, period)
        for person in crowd.get_children():
            var i: int = person.get_index()
            var start := east if i % 2 == 0 else west
            var travelled := fposmod(_distance + i * spacing + start, period)
            person.visible = travelled < route
            if not person.visible:
                continue
            var x := travelled - 120.0
            person.position.x = x if i % 2 == 0 else _width - x
            if not on_stage or view.has_point(person.position):
                _walk_pose(person, travelled, show_contacts)
            var distance := point.distance_to(person.global_position)
            # Passing behind the actors should never add a second face to their silhouette.
            var gap := distance
            if subject and subject.visible:
                gap = minf(gap, absf(person.position.x - witness_x))
            if square_left <= square_right:
                var px: float = person.global_position.x
                gap = minf(gap, maxf(square_left - px, px - square_right))
            if exhibit:
                gap = minf(gap,absf(person.global_position.x-center)-210.0)
            elif replay:
                gap = minf(gap, replay.global_position.distance_to(person.global_position))
            var radius := dialogue_space if dialogue else crossing_space
            var opacity := smoothstep(radius, radius + 90.0, gap)
            person.modulate.a = move_toward(person.modulate.a, opacity, delta * (5.0 if dialogue else 14.0))
            if person.modulate.a < 0.85:
                continue
            # Wait until the walker has cleared Nora. The fade behind her used
            # to break a sentence into two flashes of less than a second each.
            if person == _passerby and _remark_left > 0 and distance < 620.0:
                best = 0.0
                speaker = person
            elif distance < best and (person.global_position.x > point.x) == (i % 2 == 0) \
                    and absf(_hero.velocity.x) < 1.0 and absf(_hero.velocity.y) < 1.0:
                best = distance
                speaker = person
    if $Lectern.visible and point.distance_to($Lectern.global_position) < 181 \
            and _hero.is_on_floor() and absf(_hero.velocity.x) < 1.0:
        speaker = $Lectern
    if (not speaker or _game.mode != _game.Mode.FIELD or $Patch/Catch.visible
            or (_zone>=0 and (_game.survey.active or _game.echo_left>0.0
                or (is_instance_valid(_game.impressions) and _game.impressions.visible)))
            or _game.hud.prompt.is_visible_in_tree() or _game.growth.get_node("Overlay/Clock").visible
            or _game.growth.get_node("Overlay/Receipt").visible):
        _passerby = null
        $Voices.hide()
        return
    var memo: bool = speaker == $Lectern
    var line: String = _state.comments[_index] if memo else _passerby_line()
    if line.is_empty():
        _passerby = null
        $Voices.hide()
        return
    if memo:
        _passerby = null
    elif _passerby != speaker:
        _passerby = speaker
        _remark_left = remark_seconds
    var bubble: PanelContainer = $Voices/Bubble
    var label: Label = $Voices/Bubble/Line
    if _last_line != line:
        _last_line = line
        label.text = Paragraph.balance(label, line.replace("] ", "]\n"),label.custom_minimum_size.x)
        bubble.reset_size()
    var anchor := speaker.get_global_transform_with_canvas().origin
    if not memo and (anchor.x < 26 or anchor.x > 1574):
        _passerby = null
        $Voices.hide()
        return
    var x := clampf(anchor.x - bubble.size.x*.5, 26, 1574 - bubble.size.x)
    bubble.position = Vector2(x, anchor.y - bubble.size.y - 259).round()
    $Voices/Tail.position = Vector2(anchor.x,bubble.position.y + bubble.size.y)
    $Voices/Emotion.position = bubble.position + Vector2(bubble.size.x*.5,0)
    $Voices/Emotion.visible = not memo and _state.rank() >= 6
    $Voices.show()
