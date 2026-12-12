extends Node2D

const Book = preload("res://case/investigation.gd")
const Stage = Book.Stage
const Clue = Book.Clue

@export_group("연출")
@export var owl_distance := Vector2(133, -245)
@export var float_amplitude := 9.0

@onready var hero := $Detective
@onready var owl := $Owl
@onready var camera := $Detective/Follow
@onready var sound := $"../Sound"
@onready var book := $"../Investigation"
@onready var spots := $Spots
@onready var hat := $Spots/Hat/Floating
@onready var tube := $Spots/Capsule/Floating
@onready var moving_box: Vector2 = $Spots/Crate.position
@onready var spawn: Vector2 = hero.position
@onready var hat_y: float = hat.position.y
@onready var tube_y: float = tube.position.y
@onready var pixels: ShaderMaterial = $"../PixelLayer/Resolution".material

var _time := 0.0
var _flash := 0.0
var _glow_target: Node2D
var _filter: Tween


func _ready() -> void:
    hero.jumped.connect(_step.bind("Jump"))
    hero.stepped.connect(_step.bind("Step"))


func _step(id: String) -> void:
    if book.stage == Stage.NORMAL or book.growth.rank() >= 3:
        sound.get_node(id).play()


func reset_position(x: float) -> void:
    hero.position = spawn
    if x > 0:
        hero.position.x = clampf(x, $Street/Left.position.x + 55, $Street/Right.position.x - 55)
    # A mid-jump checkpoint stores X only. Resume above the solid crate, never inside it.
    if book.found(Clue.PLATE) and book.growth.has("MOV_BASE"):
        var hull: CollisionShape2D = $Spots/Crate/Box/Hull
        var half: Vector2 = hull.shape.size * 0.5
        var center: Vector2 = $PushedTo.position + hull.position
        if absf(hero.position.x - center.x) < half.x + hero.get_node("Body").shape.radius:
            hero.position.y = center.y - half.y
    hero.velocity = Vector2.ZERO
    camera.reset_smoothing()
    owl.position = hero.position + Vector2(-owl_distance.x, owl_distance.y)
    owl.reset_flight()


func apply_stage(animate := false) -> void:
    var stage: int = book.stage
    var normal: bool = stage == Stage.NORMAL
    pixels.set_shader_parameter("daylight", true)
    var lifted: bool = stage < Stage.RELEASED and (normal or book.growth.has("GFX_03"))
    for wake: CPUParticles2D in [$Spots/Hat/Updraft, $Spots/Capsule/Updraft]:
        wake.visible = lifted
        wake.emitting = lifted
    var steam: bool = normal or book.growth.has("GFX_02")
    $PneumaticTube/Exhaust.visible = steam
    $PneumaticTube/Exhaust.emitting = steam
    var shadows: bool = normal or book.growth.has("GFX_03")
    $Spots/Awning/Pier.visible = shadows
    $PneumaticTube/WestFoot.visible = shadows
    $PneumaticTube/EastFoot.visible = shadows
    $Spots/Gate/Left/Contact.visible = shadows
    $Spots/Gate/Right/Contact.visible = shadows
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
        create_tween().tween_property($Spots/Crate, "position", target, 0.2 if book.growth.has("ACH_PUSH") else 0.4).set_trans(Tween.TRANS_SINE)
    else:
        $Spots/Crate.position = target
    $Spots/Hat/Strap.visible = stage == Stage.CENSORED and not book.found(Clue.STRAP)
    $Spots/Awning/Invoice.visible = not book.found(Clue.INVOICE)
    $Spots/Drain/Tracks.visible = stage >= Stage.MOBILITY
    $Spots/Hat/Floating/Plate.visible = stage >= Stage.DETAIL
    $Spots/Capsule/Floating/Seal.visible = stage >= Stage.DETAIL
    if stage >= Stage.RELEASED:
        if animate:
            var drop := create_tween().set_parallel()
            drop.tween_property(hat, "position:y", -53.0, 0.53).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
            drop.tween_property(tube, "position:y", -72.0, 0.60).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
            $Spots/Lever/Handle.flip_h = true
        else:
            hat.position.y = -53
            tube.position.y = -72
            $Spots/Lever/Handle.flip_h = true
    else:
        $Spots/Lever/Handle.flip_h = false
        tube.rotation = 0
    if stage < Stage.SOLVED:
        $Spots/Gate/Left.position.x = -162
        $Spots/Gate/Right.position.x = 162


func nearby() -> Node2D:
    for spot in spots.get_children():
        if spot.contains(hero.global_position):
            return spot
    return null


func point_to(spot: Node2D) -> void:
    _glow_target = spot
    _flash = 2.0


func _process(delta: float) -> void:
    _time += delta
    _flash -= delta
    if book.stage < Stage.RELEASED and (book.stage == Stage.NORMAL or book.growth.has("MOV_BASE")):
        hat.position.y = hat_y + float_amplitude * sin(_time * 2.4)
        tube.position.y = tube_y + float_amplitude * sin(_time * 3.3) + sin(_time * 25.0) * 1.45
    var limits := Vector2($Street/Left.position.x + 40, $Street/Right.position.x - 40)
    var expressive: bool = book.stage == Stage.NORMAL or book.growth.has("GFX_03")
    owl.follow(delta, hero, owl_distance, limits, expressive, $"../HUD".talk)
    var focus: Node2D = _glow_target if _flash > 0 else nearby()
    $Glint.visible = focus != null and (_flash > 0 or (book.stage >= Stage.MOBILITY and hero.can_move))
    if $Glint.visible:
        $Glint.position = focus.position - Vector2(0, focus.prompt_height - 36)
        $Glint.scale = Vector2.ONE * (0.49 + 0.15 * sin(_time * 6))


func collect_stamp() -> void:
    var stamp := $Pickups/Reward
    stamp.position = hero.position + Vector2(63, -100)
    stamp.show()
    stamp.modulate.a = 1
    var tween := create_tween()
    tween.tween_property(stamp, "position", hero.position + Vector2(68, -345), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    tween.tween_property(stamp, "position", hero.position + Vector2(0, -164), 0.2)
    tween.parallel().tween_property(stamp, "modulate:a", 0.0, 0.22)
    tween.tween_callback(stamp.hide)
    if book.growth.rank() >= 2:
        sound.get_node("Reward").play()


func roll_key() -> void:
    var key := $Pickups/GateKey
    key.position = $Spots/Capsule.position - Vector2(0, 54)
    key.rotation = 0.0
    key.show()
    var tween := create_tween().set_parallel()
    tween.tween_property(key, "position:x", hero.position.x, 1.15)
    tween.tween_property(key, "rotation", TAU * 2, 1.15)
    tween.tween_property(key, "position:y", hero.position.y - 113, 0.2).set_delay(0.95)
    tween.chain().tween_callback(key.hide)


func spin() -> void:
    if book.stage == Stage.NORMAL or book.growth.rank() >= 2:
        sound.get_node("Metal").play()
    create_tween().tween_property(tube, "rotation", TAU, 0.7).from(0.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func open_gate() -> void:
    var tween := create_tween().set_parallel()
    tween.tween_property($Spots/Gate/Left, "position:x", -428.0, 0.81)
    tween.tween_property($Spots/Gate/Right, "position:x", 428.0, 0.81)
