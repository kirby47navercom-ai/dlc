extends SceneTree

var failures := 0

# Use a real rendering driver. A headless dummy viewport has no pixels to inspect.
func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    if DisplayServer.get_name() == "headless":
        printerr("This test needs a rendering driver.")
        quit(2)
        return
    var ramp := GradientTexture2D.new()
    ramp.gradient = Gradient.new()
    ramp.width = 128
    ramp.height = 32
    var swatch := TextureRect.new()
    swatch.texture = ramp
    swatch.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    root.add_child(swatch)
    var overlay := preload("res://scenes/effects/pixel_layer.tscn").instantiate()
    root.add_child(overlay)
    var effect: ShaderMaterial = overlay.get_node("Resolution").material
    var original: PackedByteArray
    for size in [1, 16, 8, 4, 2, 1]:
        effect.set_shader_parameter("block_size", size)
        await process_frame
        await RenderingServer.frame_post_draw
        var frame := root.get_texture().get_image()
        var samples := PackedByteArray()
        var bands := 0
        for x in 128:
            var value := frame.get_pixel(x, 12).r8
            if x == 0 or samples[x - 1] != value:
                bands += 1
            samples.append(value)
        print("block=", size, " bands=", bands)
        if bands * size != 128 or (size == 1 and not original.is_empty() and samples != original):
            printerr("Resolution did not match, or the original scanline changed.")
            quit(1)
            return
        if original.is_empty():
            original = samples
    await print_proof(effect)
    if failures == 0:
        print("PASS pixel layer")
    quit(1 if failures else 0)


func check(passed: bool, what: String) -> void:
    if not passed:
        printerr("FAIL ",what)
        failures += 1


func _test_sheet(parent: Node, area: Rect2, tint: Color) -> void:
    var sample := ColorRect.new()
    sample.color = tint
    sample.position = area.position
    sample.size = area.size
    parent.add_child(sample)


func expose() -> Image:
    await process_frame
    await RenderingServer.frame_post_draw
    return root.get_texture().get_image()


func print_proof(glass: ShaderMaterial) -> void:
    # The recovery front uses the same paper tones as a real downgrade.
    # The small swatch above the filter stands in for an opaque line of UI.
    var patch := preload("res://growth/world/Feedback.tscn").instantiate()
    var mask := CanvasLayer.new()
    mask.layer = 6
    root.add_child(mask)
    _test_sheet(root,Rect2(0,0,1600,900),Color8(204,106,53))
    _test_sheet(root,Rect2(826,530,78,31),Color.WHITE)
    _test_sheet(mask,Rect2(8,8,92,32),Color8(48,135,107))
    root.add_child(patch)
    var scan: ShaderMaterial = patch.get_node("Scan").material
    var front := Vector2(0.5,0.5)
    scan.set_shader_parameter("focus",front)
    scan.set_shader_parameter("detective",Vector2(.375,.5))
    var paper := await expose()
    var label := Rect2i(8,8,92,32)
    var label_ink := paper.get_region(label).get_data()
    var basic: PackedColorArray
    for grade in 3:
        glass.set_shader_parameter("grade",grade)
        var original := await expose()
        basic.append(original.get_pixel(1200,510))
    glass.set_shader_parameter("grade",7)
    patch.show()
    patch.get_node("Scan").show()
    patch.get_node("Copy").show()
    scan.set_shader_parameter("tier",2)
    for grade in 3:
        scan.set_shader_parameter("previous_grade",grade)
        scan.set_shader_parameter("previous_block",[11.0,9.0,7.0][grade])
        var prior := await expose()
        check(prior.get_pixel(1200,510) == basic[grade],"previous print, grade "+str(grade))
        check(prior.get_region(label).get_data() == label_ink,"print below UI")
    scan.set_shader_parameter("phase",1.0)
    var clean := await expose()
    check(clean.get_data() == paper.get_data(),"no residual tint or block at end")
    scan.set_shader_parameter("tier",1)
    scan.set_shader_parameter("phase",.21)
    var ring := await expose()
    var unprinted := Rect2i(558,409,84,82)
    check(ring.get_region(unprinted).get_data() == paper.get_region(unprinted).get_data(),"keep face clear")
    var opposite := Rect2i(951,394,120,112)
    check(ring.get_region(opposite).get_data() != paper.get_region(opposite).get_data(),"pigment on moving edge")
    patch.hide()
    glass.set_shader_parameter("daylight",true)
    var sun := await expose()
    glass.set_shader_parameter("glint",.6)
    var shade := await expose()
    check(sun.get_pixel(825,543).g8 > shade.get_pixel(825,543).g8,"dialogue damps highlight spill")
    check(shade.get_pixel(840,543) == Color.WHITE,"white stays neutral")
    check(sun.get_region(label).get_data() == label_ink,"post-process behind lettering")
    # Distinct bright panes should not collapse into a single white stripe.
    glass.set_shader_parameter("daylight",false)
    _test_sheet(root,Rect2(300,420,50,120),Color8(237,237,237))
    _test_sheet(root,Rect2(350,420,50,120),Color.WHITE)
    var visuals := preload("res://growth/world/Visuals.tscn").instantiate()
    var grade_layer: CanvasLayer = visuals.get_node("Light")
    var film: ShaderMaterial = grade_layer.get_node("Filter").material
    film.set_shader_parameter("shadow",visuals.shadows[1])
    film.set_shader_parameter("sunlight",visuals.sunlight[1])
    film.set_shader_parameter("strength",.29)
    visuals.remove_child(grade_layer)
    visuals.free()
    root.add_child(grade_layer)
    grade_layer.show()
    for dusk in [false,true]:
        film.set_shader_parameter("dusk",dusk)
        var result := await expose()
        var light := result.get_pixel(375,454).r8
        check(light < 255 and result.get_pixel(325,454).r8 < light,"preserve glass detail at dusk="+str(dusk))
        check(result.get_region(label).get_data() == label_ink,"grading stays under the paper")
    print("Printed palette, glyphs, face mask, wash, highlight spill, glass: ",failures," failures")
