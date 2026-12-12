extends SceneTree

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
    print("PASS pixel layer")
    quit()
