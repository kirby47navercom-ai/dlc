extends Node2D

const Book = preload("res://case/investigation.gd")
const Stage = Book.Stage
const Clue = Book.Clue

@export_group("연출")
@export var owl_distance := Vector2(133, -245)
@export var float_amplitude := 9.0
## 처음에 화면 안에 모자를 담은 뒤 이 거리만큼 걸어가며 추적 구도로 옮긴다.
@export_range(500,1250,5,"suffix:px") var opening_lead_distance := 940.0
@export_group("하역장 감압")
@export_range(0.18, 0.55, 0.01, "suffix:s") var release_pan := 0.28
@export_range(0.03, 0.4, 0.01, "suffix:s") var release_hold := 0.07
@export_range(0.16, 0.55, 0.01, "suffix:s") var capsule_fall := 0.26
@export_range(0.0, 0.2, 0.01, "suffix:s") var hat_delay := 0.06
@export var key_catch := Vector2(21, -78)

@onready var hero := $Detective
@onready var owl := $Owl
@onready var camera := $Detective/Follow
@onready var sound := $"../Sound"
@onready var book := $"../Investigation"
@onready var spots := $Spots
@onready var hat := $Spots/Hat/Floating
@onready var tube := $Spots/Capsule/Floating
@onready var pressure := $Spots/Lever/Handle
@onready var grip := $Spots/Lever/Grip
@onready var moving_box: Vector2 = $Spots/Crate.position
@onready var spawn: Vector2 = hero.position
@onready var hat_y: float = hat.position.y
@onready var tube_y: float = tube.position.y
@onready var jam_angle: float = tube.rotation
@onready var hat_rest: Marker2D = $Spots/Hat/Rest
@onready var tube_rest: Marker2D = $Spots/Capsule/Rest
@onready var pixels: ShaderMaterial = $"../PixelLayer/Resolution".material

var _time := 0.0
var _flash := 0.0
var _glow_target: Node2D
var _filter: Tween


func _ready() -> void:
    hero.jumped.connect(_step.bind("Jump"))
    hero.stepped.connect(_step.bind("Step"))
    pressure.valve.frame_changed.connect(grip.follow_valve.bind(pressure.valve))
    pressure.latched.connect(grip.let_go.bind(hero))
    pressure.latched.connect(_step.bind("Lever"))


func _step(id: String) -> void:
    if book.stage == Stage.NORMAL or book.growth.rank() >= 3:
        sound.get_node(id).play()


## 과거 저장은 4800px 골목의 X만 갖고 있다. 상자 왼쪽과 두 지점 사이의 진행률을 보존한다.
func from_original_street(x: float) -> float:
    var old := 1090.0
    if x <= old:
        return x
    var now := moving_box.x
    for pair in [[1836.0, $Spots/Hat], [2200.0, $Spots/Capsule], [2655.0, $Spots/Drain],
            [3050.0, $Spots/Lever], [3625.0, $Spots/Bench], [4470.0, $Spots/Gate], [4745.0, $Street/Right]]:
        var next: float = pair[1].position.x
        if x <= pair[0]:
            return remap(x, old, pair[0], now, next)
        old = pair[0]
        now = next
    return now


func reset_position(x: float) -> void:
    hero.position = spawn
    if x > 0:
        hero.position.x = clampf(x, $Street/Left.position.x + 55, $Street/Right.position.x - 55)
    # A mid-jump checkpoint stores X only. Resume above the solid crate, never inside it.
    var pushed: bool = book.found(Clue.PLATE)
    if not pushed or book.growth.has("MOV_BASE"):
        var hull: CollisionShape2D = $Spots/Crate/Box/Hull
        var half: Vector2 = hull.shape.size * 0.5
        var center: Vector2 = ($PushedTo.position if pushed else moving_box) + hull.position
        if absf(hero.position.x - center.x) < half.x + hero.get_node("Body").shape.radius:
            hero.position.y = center.y - half.y
    hero.velocity = Vector2.ZERO
    hero.facing = book.resume_facing if x > 0 else 1.0
    hero.align_art()
    camera.position.x = _opening_lead() if book.stage == Stage.NORMAL else 0.0
    camera.reset_smoothing()
    camera.force_update_scroll()
    owl.position = hero.position + Vector2(-owl_distance.x, owl_distance.y)
    owl.reset_flight()


func apply_stage(animate := false) -> void:
    var stage: int = book.stage
    var normal: bool = stage == Stage.NORMAL
    pixels.set_shader_parameter("daylight", true)
    var lifted: bool = stage < Stage.RELEASED and (normal or book.growth.has("GFX_03"))
    $PneumaticTube/InductionArm/Current.visible = lifted
    $Spots/Hat/Updraft.visible = lifted
    $Spots/Hat/Updraft.emitting = lifted
    var steam: bool = normal or book.growth.has("GFX_02")
    $PneumaticTube/Exhaust.visible = steam
    $PneumaticTube/Exhaust.emitting = steam
    var shadows: bool = normal or book.growth.has("GFX_03")
    $Spots/Awning/Pier.visible = shadows
    $PneumaticTube/Contact.visible = shadows
    $PneumaticTube/ContactEast.visible = shadows
    $PneumaticTube/PipeShade.visible = shadows
    $Spots/Gate/Gateway/WestFoot.visible = shadows
    $Spots/Gate/Gateway/EastFoot.visible = shadows
    if normal:
        hero.configure(Book.Growth.new())
        hero._still = false
        hero.mobility = true
        hero._model = null
        owl.show()
        pixels.set_shader_parameter("grade",7)
    else:
        hero.configure(book.growth)
    var restored: bool = normal or book.growth.rank() >= 9
    var tune: AudioStreamPlayer = sound.get_node("Station" if restored else "Fault")
    for player in sound.get_children():
        if player is AudioStreamPlayer and (player != tune or (not normal and book.growth.rank() < 5)):
            if player.name in [&"Station",&"Fault"] or (not normal and book.growth.rank() == 1):
                player.stop()
    if not tune.playing and (normal or book.growth.rank() >= 5):
        tune.play()
    if _filter: _filter.kill()
    pixels.set_shader_parameter("block_size", 1.0 if normal else float(book.growth.pixels()))
    var pushed: bool = book.found(Clue.PLATE)
    var target: Vector2 = $PushedTo.position if pushed else moving_box
    $Spots/Crate/Box/Hull.disabled = pushed and not hero.mobility
    if animate and $Spots/Crate.position != target:
        var speed := 2.0 if book.growth.has("ACH_PUSH") else 1.0
        $Spots/Crate/Wood.play_once(speed)
        create_tween().tween_property($Spots/Crate, "position", target, 0.4/speed).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    else:
        $Spots/Crate.position = target
    $Spots/Hat/Strap.visible = stage == Stage.CENSORED and not book.found(Clue.STRAP)
    $Spots/Awning/Invoice.visible = not book.found(Clue.INVOICE)
    $Spots/Drain/Tracks.visible = stage >= Stage.MOBILITY
    $Spots/Hat/Floating/Plate.visible = stage >= Stage.DETAIL
    $Spots/Capsule/Floating/Seal.visible = stage >= Stage.DETAIL
    if not animate:
        grip.clear(hero)
        pressure.set_released(stage >= Stage.RELEASED)
    if stage >= Stage.RELEASED:
        # 감압 중 저장본을 읽으면 낙하와 열쇠 연출을 반복하지 않는다.
        if not animate:
            hat.position = hat_rest.position
            tube.position = tube_rest.position
            tube.rotation = tube_rest.rotation
    else:
        tube.rotation = jam_angle
        if stage == Stage.NORMAL or stage == Stage.CENSORED:
            tube.reset()
            hat.reset()
    if not animate:
        $Spots/Gate/Gateway/Doors.reset(stage == Stage.SOLVED)
        $Spots/Crate/Wood.reset()
        $Pickups/GateKey.hide()
        $Pickups/KeyContact.hide()


func nearby() -> Node2D:
    for spot in spots.get_children():
        if spot.contains(hero.global_position):
            return spot
    return null


func point_to(spot: Node2D) -> void:
    _glow_target = spot
    _flash = 2.0


func _opening_lead() -> float:
    var distance: float = hero.position.x - spawn.x
    var lead := maxf(0.0, $OpeningAim.position.x - spawn.x)
    return lead * (1.0 - smoothstep(0.0, opening_lead_distance, distance))


func _process(delta: float) -> void:
    # Let the existing Camera2D smooth the target. Never wind the introduction back.
    if camera.position.x > 0.0:
        camera.position.x = minf(camera.position.x, _opening_lead()) if book.stage == Stage.NORMAL else 0.0
    _time += delta
    _flash -= delta
    if book.stage < Stage.RELEASED and (book.stage == Stage.NORMAL or book.growth.has("MOV_BASE")):
        hat.position.y = hat_y + float_amplitude * sin(_time * 2.4)
        # 관구에 오른쪽 끝이 물려 있다. 압력에 눌리는 진동만 남긴다.
        tube.position.y = tube_y + sin(_time * 25.0) * 0.82
    var limits := Vector2($Street/Left.position.x + 40, $Street/Right.position.x - 40)
    var expressive: bool = book.stage == Stage.NORMAL or book.growth.owl_moving()
    owl.follow(delta, hero, owl_distance, limits, expressive, $"../HUD".talk)
    var focus: Node2D = _glow_target if _flash > 0 else nearby()
    $Glint.visible = focus != null and (_flash > 0 or (book.stage >= Stage.MOBILITY and hero.can_move))
    if $Glint.visible:
        $Glint.position = focus.position - Vector2(0, focus.prompt_height) + focus.glint_offset
        $Glint.scale = Vector2.ONE * (0.49 + 0.15 * sin(_time * 6))


func collect_stamp(clue: int) -> void:
    var origins := {
        Clue.PLATE:$Spots/Crate/Wood, Clue.STRAP:$Spots/Hat/Strap,
        Clue.INVOICE:$Spots/Awning/Invoice, Clue.TRACK:$Spots/Drain/Tracks,
        Clue.READ:hero,
    }
    if clue == Clue.STRAP and book.growth.has("GFX_01"):
        hat.play_once()
    if book.growth.rank() >= 2:
        $"../Growth/Visuals".discovery(origins[clue])
        sound.get_node("Reward").play()


func pull_pressure(reduced_motion := false) -> void:
    await hero.stand_at(grip)
    var restored: bool = book.growth.has("GFX_02") or book.growth.has("ANI_01")
    grip.begin(hero, pressure, book.growth.has("ACH_PUSH"), restored)
    await pressure.vented
    if restored:
        _step("Vent")
    # 진행은 레버를 잡을 때 저장한다. 두 물건이 화면에 들어온 뒤 전원을 끊는다.
    var rest: float = camera.offset.x
    var shot: float = rest + (hat.global_position.x + tube.global_position.x) * 0.5 - hero.global_position.x
    var pan := create_tween()
    if reduced_motion:
        camera.offset.x = shot
        pan.tween_interval(release_pan * 0.65)
    else:
        pan.tween_property(camera, "offset:x", shot, release_pan).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    pan.tween_interval(release_hold)
    await pan.finished
    apply_stage(true)
    await _drop_cargo()
    if reduced_motion:
        # 낙하와 열쇠의 이동을 각각 한 고정 구도에 담는다.
        camera.offset.x = rest + (tube.global_position.x - hero.global_position.x) * 0.5
    await _roll_key(rest, reduced_motion)
    camera.offset.x = rest


func _drop_cargo() -> void:
    # 무거운 캡슐이 한 번 튀는 사이 가벼운 모자가 뒤늦게 내려온다.
    var impact := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    impact.tween_property(tube, "position", tube_rest.position, capsule_fall)
    impact.parallel().tween_property(tube, "rotation", tube_rest.rotation, capsule_fall).set_ease(Tween.EASE_IN_OUT)
    impact.tween_property(tube, "position:y", tube_rest.position.y - 6.0, 0.05).set_ease(Tween.EASE_OUT)
    impact.tween_property(tube, "position:y", tube_rest.position.y, 0.065)
    var drop := create_tween().set_parallel()
    drop.tween_subtween(impact)
    drop.tween_property(hat, "position", hat_rest.position, capsule_fall * 1.24).set_delay(hat_delay) \
            .set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    await drop.finished


func _roll_key(rest: float, reduced_motion: bool) -> void:
    var key := $Pickups/GateKey
    var contact := $Pickups/KeyContact
    var catch_at: Vector2 = hero.position + key_catch
    key.global_position = $Spots/Capsule/Rest/KeyExit.global_position
    key.play_once()
    key.show()
    contact.position.x = key.position.x
    contact.visible = $Spots/Awning/Pier.visible
    # 열쇠 원화의 재생 시간을 따라 두 번 튕긴 뒤 노라의 손으로 올라온다.
    var floor_y: float = contact.position.y - 20.0
    var bounce := create_tween().set_trans(Tween.TRANS_QUAD)
    bounce.tween_property(key,"position:y",floor_y-86.0,0.13).set_ease(Tween.EASE_OUT)
    bounce.tween_property(key,"position:y",floor_y,0.19).set_ease(Tween.EASE_IN)
    bounce.tween_callback(_step.bind("Key"))
    bounce.tween_property(key,"position:y",floor_y-33.0,0.11).set_ease(Tween.EASE_OUT)
    bounce.tween_property(key,"position:y",floor_y,0.13).set_ease(Tween.EASE_IN)
    bounce.tween_interval(0.12)
    bounce.tween_property(key,"position:y",catch_at.y,0.22).set_ease(Tween.EASE_OUT)
    var arc := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
    bounce.set_speed_scale(0.9 / key.duration)
    arc.tween_subtween(bounce)
    arc.tween_property(key, "position:x", catch_at.x, key.duration)
    arc.tween_property(contact, "position:x", catch_at.x, key.duration)
    if not reduced_motion:
        arc.tween_property(camera, "offset:x", rest, key.duration)
    await arc.finished
    key.hide()
    contact.hide()


func spin() -> void:
    if book.stage == Stage.NORMAL or book.growth.rank() >= 2:
        sound.get_node("Metal").play()
    tube.play_once()


func open_gate() -> void:
    $Spots/Gate/Gateway/Doors.play_once(1.0,true)
