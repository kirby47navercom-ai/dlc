@tool
extends TextureRect
## 씬마다 따로 소유한 AtlasTexture에서 한 칸씩 읽는다. 편집기에서도 진행률로 자세를 고른다.
@export_range(0.0, 1.0, 0.001) var progress := 0.0:
    set(value):
        progress = clampf(value, 0.0, 1.0)
        if is_node_ready():
            _sample()


func _ready() -> void:
    _sample()


func _sample() -> void:
    var sheet := texture as AtlasTexture
    if not sheet or not sheet.atlas or not sheet.region.has_area():
        return
    var cell := sheet.region.size
    var columns := roundi(sheet.atlas.get_width() / cell.x)
    var rows := roundi(sheet.atlas.get_height() / cell.y)
    var frame := roundi(progress * (columns * rows - 1))
    var origin := Vector2(frame % columns, floori(float(frame) / columns)) * cell
    if sheet.region.position != origin:
        sheet.region = Rect2(origin, cell)
