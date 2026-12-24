extends Node
## Decorative paper outside the 16:9 aperture. Never change world coordinates,
## reveal more of a hidden clue, or forward pointer events from a margin.
@export_file("*.tscn") var paper_scene: String
var pieces: Array[SubViewport] = []
var slots: Array[Rect2i] = []


func _ready() -> void:
    get_parent().window_resized.connect(fit)


func _exit_tree() -> void:
    _clear()


func _clear() -> void:
    for piece in pieces:
        RenderingServer.viewport_attach_to_screen(piece.get_viewport_rid(), Rect2i(), DisplayServer.INVALID_WINDOW_ID)
        piece.queue_free()
    pieces.clear()
    slots.clear()


func fit() -> void:
    var window := get_window()
    var transform := window.get_screen_transform()
    var start := Vector2i(transform.origin.round())
    var finish := Vector2i((transform*Vector2(1600,900)).round())
    var space := window.size
    if maxi(start.x,start.y) < 2 or space.x < 4 or space.y < 4 or window.is_embedded():
        _clear()
        return
    var above := start.y > start.x
    var target: Array[Rect2i] = [
        Rect2i(0,0,space.x,start.y) if above else Rect2i(0,0,start.x,space.y),
        Rect2i(0,finish.y,space.x,space.y-finish.y) if above else Rect2i(finish.x,0,space.x-finish.x,space.y)
    ]
    if not target[0].has_area() or not target[1].has_area():
        _clear()
        return
    if slots == target:
        return
    if pieces.is_empty():
        # No map decode or offscreen targets on a standard display.
        var scene := load(paper_scene) as PackedScene
        for i in 2:
            var piece: SubViewport = scene.instantiate()
            piece.get_node("Map").material.set_shader_parameter("trailing",i==1)
            add_child(piece)
            pieces.append(piece)
    slots = target
    for i in 2:
        var piece := pieces[i]
        var rect := slots[i]
        # Bound the cost on ultrawide and portrait displays.
        var factor := minf(1.0,minf(1600.0/rect.size.x,900.0/rect.size.y))
        piece.size = Vector2i((Vector2(rect.size)*factor).round()).max(Vector2i(2,2))
        piece.get_node("Map").material.set_shader_parameter("above",above)
        piece.render_target_update_mode = SubViewport.UPDATE_ALWAYS
        RenderingServer.viewport_attach_to_screen(piece.get_viewport_rid(),rect,window.get_window_id())
