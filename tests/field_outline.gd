extends SceneTree
## godot --rendering-method gl_compatibility --position -3000,-3000 --script res://tests/field_outline.gd
## 실제 GPU에서 투명한 화면에 같은 셀을 세 번 그린다. 그림자와 발광은 제외한다.

const OPENING := preload("res://scenes/main.tscn")
const HERO := preload("res://actors/detective.tscn")
const OWL := preload("res://actors/companion.tscn")
const STATION := preload("res://city/streets/station.tscn")
const VISUALS := preload("res://growth/world/Visuals.tscn")
var view := SubViewport.new()
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func capture() -> PackedByteArray:
    await RenderingServer.frame_post_draw
    var image := view.get_texture().get_image()
    image.convert(Image.FORMAT_RGBA8)
    return image.get_data()


func touches(pixels: PackedByteArray, index: int, radius: int) -> bool:
    var x := (index / 4) % view.size.x
    var y := (index / 4) / view.size.x
    for row in range(maxi(0, y-radius), mini(view.size.y, y+radius+1)):
        for col in range(maxi(0, x-radius), mini(view.size.x, x+radius+1)):
            if pixels[4 * (row * view.size.x + col) + 3] >= 8:
                return true
    return false


func measure(label: String, bare: PackedByteArray, ink: PackedByteArray) -> void:
    var white := 0
    var added := 0
    var moved := 0
    var solid := 0
    var detached := 0
    var second := 0
    for i in range(0, bare.size(), 4):
        var a := bare[i + 3]
        var b := ink[i + 3]
        if a >= 253:
            solid += 1
            if b < 245 or absi(ink[i] - bare[i]) > 8 or absi(ink[i+1] - bare[i+1]) > 8 or absi(ink[i+2] - bare[i+2]) > 8:
                moved += 1
        if a < 8 and b >= 128:
            added += 1
            # 축소된 원화의 보간으로 생기는 2번째 행은 전체 테두리의 2%까지만 허용한다.
            if not touches(bare, i, 1):
                second += 1
                if not touches(bare, i, 2):
                    detached += 1
            # 투명 뷰포트에 합성한 흰색의 RGB는 알파와 같다.
            if mini(ink[i], mini(ink[i+1], ink[i+2])) >= b - 8:
                white += 1
    print("%s: white %d/%d, changed core %d/%d, 2px %d, >2px %d" % [label, white, added, moved, solid, second, detached])
    if solid < 2500 or white < 80 or white < added * 0.95 or moved > solid * 0.001 or second > added * 0.02 or detached > 0:
        push_error(label + " missing white edge or shifted artwork")
        failures += 1


func check(sprite: Node2D, cloth: ShaderMaterial = null) -> void:
    var sample := sprite.duplicate() as Node2D
    sample.process_mode = Node.PROCESS_MODE_DISABLED
    sample.position = Vector2(160, 130 if sprite.name == &"Owl" else 226)
    sample.show()
    var label := str(sprite.name) + (" restored" if cloth else " base")
    var source: ShaderMaterial = cloth if cloth else sprite.material
    if not source:
        push_error(label + " missing material")
        sample.free()
        failures += 1
        return
    var mat := source.duplicate() as ShaderMaterial
    sample.material = mat
    if cloth:
        mat.set_shader_parameter(&"print", true)
        mat.set_shader_parameter(&"owl", sprite.name == &"Owl")
        mat.set_shader_parameter(&"rim", false)
    view.add_child(sample)
    var original := await capture()
    mat.set_shader_parameter(&"outline_px", 0.0)
    var bare := await capture()
    mat.set_shader_parameter(&"outline_px", 0.95)
    if original != await capture():
        push_error(label + " default is not 0.95 px")
        failures += 1
    measure(label, bare, original)
    sample.free()


func run() -> void:
    if DisplayServer.get_name() == "headless":
        push_error("A GPU renderer is required")
        quit(1)
        return
    view.transparent_bg = true
    view.size = Vector2i(320, 256)
    view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    root.add_child(view)
    var opening := OPENING.instantiate()
    var hero := HERO.instantiate()
    var owl := OWL.instantiate()
    var station := STATION.instantiate()
    var visuals := VISUALS.instantiate()
    visuals._dress_walkers(0)
    var walker := visuals.get_node("Crowd/Walker4/Walker") as AnimatedSprite2D
    walker.scale *= walker.get_parent().scale
    hero.get_node("Art/Run").frame = 8
    for sprite in [hero.get_node("Art/Idle"), hero.get_node("Art/Walk"),
            hero.get_node("Art/Run"), hero.get_node("Art/Turn"), owl]:
        await check(sprite)
        await check(sprite, visuals.cloth)
    var grip := opening.get_node("World/Spots/Lever/Grip") as Sprite2D
    for pose in [0, 7, 15, 23, 29]:
        grip.frame = pose
        await check(grip)
        await check(grip, visuals.cloth)
    for sprite in [station.get_node("Points/NPC/Icon"), station.get_node("Points/NPC/Gesture"),
            station.get_node("Square/Guest2"), walker]:
        await check(sprite)
    for node in [opening, hero, owl, station, visuals]:
        node.free()
    print("Field outline failures: ", failures)
    quit(1 if failures else 0)
