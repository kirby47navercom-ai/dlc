extends CanvasLayer
## The map and workshop can cover the field completely. Keep gameplay, particle
## clocks, visibility signals and the separate preview viewports running.
@export var backdrops: Array[NodePath]
@export var field_layers: Array[NodePath]
var _sheets: Array[TextureRect] = []
var _saved: Dictionary[CanvasItem, int] = {}


func _ready() -> void:
    refresh_backdrops()


## A book or a desk can be mounted after the field. Resolve scene paths
## once at that point, keeping the per-frame drawing test allocation-free.
func refresh_backdrops() -> void:
    _sheets.clear()
    for path in backdrops:
        var sheet := get_node_or_null(path) as TextureRect
        if sheet:
            _sheets.append(sheet)
    if not _sheets.is_empty() and not RenderingServer.frame_pre_draw.is_connected(_before_draw):
        # Check after tweens, including the fade back to the street on a purchase.
        RenderingServer.frame_pre_draw.connect(_before_draw)


func _exit_tree() -> void:
    if RenderingServer.frame_pre_draw.is_connected(_before_draw):
        RenderingServer.frame_pre_draw.disconnect(_before_draw)
    _restore()


func _opaque(sheet: TextureRect) -> bool:
    if not sheet.texture or sheet.texture.has_alpha() or sheet.material or sheet.self_modulate.a < 1.0:
        return false
    if sheet.stretch_mode not in [TextureRect.STRETCH_SCALE, TextureRect.STRETCH_KEEP_ASPECT_COVERED]:
        return false
    var item: CanvasItem = sheet
    while item:
        if item.modulate.a < 1.0 or item.clip_children != CanvasItem.CLIP_CHILDREN_DISABLED:
            return false
        if item is Control and item.clip_contents:
            return false
        item = item.get_parent() as CanvasItem
    var pose := sheet.get_global_transform_with_canvas()
    if pose.x.y != 0.0 or pose.y.x != 0.0:
        return false
    var bounds := pose * Rect2(Vector2.ZERO, sheet.size)
    return bounds.encloses(sheet.get_viewport_rect())


func _before_draw() -> void:
    for sheet in _sheets:
        if is_instance_valid(sheet) and sheet.is_visible_in_tree() and _opaque(sheet):
            if _saved.is_empty():
                for path in field_layers:
                    var item := get_node_or_null(path) as CanvasItem
                    if item:
                        _saved[item] = item.visibility_layer
                        item.visibility_layer = 0
            return
    _restore()


func _restore() -> void:
    if _saved.is_empty():
        return
    for item in _saved:
        if is_instance_valid(item):
            item.visibility_layer = _saved[item]
    _saved.clear()
