extends Node2D
## Keep physics and input responsive. Only the presentation of the actor and camera is stepped.
@export var frame_rates := PackedInt32Array([6,12,12,12,24,24,30,30,60])
@export var silhouette: ShaderMaterial
var game
var state
var hero
var camera: Camera2D
var zone := -1
var active := false
var rate := 60
var _last := Vector2.ZERO
var _age := 0.0


func bind(owner_game: Node, data, index: int) -> void:
    game = owner_game
    state = data
    zone = index
    hero = game.hero
    camera = hero.get_node("Follow")
    for sheet: ColorRect in [$Backdrop, $Grid]:
        sheet.offset_right = camera.limit_right + 130.0
        sheet.material.set_shader_parameter(&"span", sheet.size)
    _last = hero.position
    _age = 0.0
    active = data != null
    refresh()


func refresh(preview := "") -> void:
    var city := zone >= 0
    var scene: Node = game.street if city else game.world
    var grade: int = state.count_branch("GFX") if active else 7
    var rank: int = state.rank() if active else 9
    if preview.begins_with("GFX") and rank >= 3 and not state.has(preview):
        grade = preview.right(2).to_int()
    var props: bool = not active or state.has("ECO_STAMP")
    var guide: bool = not active or state.has("UI_GUIDE")
    rate = frame_rates[mini(rank-1, frame_rates.size()-1)]
    visible = active and grade < 3
    $Backdrop.material.set_shader_parameter("grade",grade)
    $Grid.material.set_shader_parameter("grade",grade)
    scene.get_node("Quay").visible = grade >= 3
    var vista: Sprite2D = scene.get_node("Vista" if city else "City")
    vista.visible = grade >= 3
    scene.get_node("Daylight").visible = grade >= 3
    if city:
        scene.get_node("Decor").visible = props or grade >= 3
        for point in game.points.get_children():
            point.get_node("Shade").visible = grade >= 3
    else:
        scene.get_node("PostOffice").visible = grade >= 3
        scene.get_node("Spots/Bench/InspectorBay").visible = grade >= 3
        scene.get_node("PneumaticTube").visible = props or grade >= 3 or state.has("SYS_PRESS")
        scene.get_node("Glint").modulate.a = float(guide)
        for point in scene.get_node("Spots").get_children():
            if point.has_node("Shadow"):
                point.get_node("Shadow").visible = grade >= 3
    hero.get_node("Shadow").modulate.a = float(grade >= 3)
    # At zero colour the actor and the timber both collapse to the same ink.
    # Borrow the paper tone without replacing individual animation materials.
    var art: Node2D = hero.get_node("Art")
    var paper := grade == 0 and silhouette != null
    art.material = silhouette if paper else null
    for pose in art.get_children():
        if pose is AnimatedSprite2D:
            pose.use_parent_material = paper
    camera.position_smoothing_enabled = rank >= 3
    var material: ShaderMaterial = game.get_node("PixelLayer/Resolution").material
    material.set_shader_parameter("grade",grade)
    game.get_node("PixelLayer/Optics").configure(game,zone,grade,state)
    if not active:
        hero.get_node("Art").position = Vector2.ZERO
        camera.position.x = 0.0
    else:
        hero.configure(state)
    var owl: Sprite2D = game.owl if city else scene.get_node("Owl")
    owl.visible = not active or state.rank() >= 2
    game.hud.apply_growth(state)


func _process(delta: float) -> void:
    if not active:
        return
    _age += delta
    if _age >= 1.0/rate or rate == 60 or _last.distance_to(hero.position)>145:
        _last = hero.position
        _age = fmod(_age,1.0/rate)
    var correction: Vector2 = _last - hero.position
    hero.get_node("Art").position = correction
    camera.position.x = correction.x if rate < 24 else 0.0
