@tool
extends Node2D
## 필름 위에 실제 사건과 같은 도형과 활자를 인쇄한다. 이 씬을 열면 밑그림까지 보인다.
@export_enum("pause", "replace", "cups", "flower", "punch", "paper", "wing", "consent") var example := "pause":
    set(value):
        example = value
        _preview()
@export_range(0, 35, 1) var cell := 0:
    set(value):
        cell = value
        _preview()
var _sheet: Texture2D
var _moving := false


func _ready() -> void:
    _preview()


func _preview() -> void:
    if not Engine.is_editor_hint() or not is_node_ready() or owner != null:
        return
    var page: Resource = load("res://reconstruction/files/%s.tres" % example)
    _sheet = load(page.film) if page and ResourceLoader.exists(page.film) else null
    select(example)
    follow(cell)
    queue_redraw()


func _draw() -> void:
    if _sheet:
        var size := _sheet.get_size() / 6.0
        var start := Vector2(cell % 6, floorf(cell / 6.0)) * size
        draw_texture_rect_region(_sheet, Rect2(0, 0, 896, 512), Rect2(start, size))


func select(id: StringName) -> bool:
    var active := false
    for plate in get_children():
        if plate is CanvasItem:
            plate.visible = plate.name == id
            active = active or plate.visible
    _moving = active and $Tracks.has_animation(id)
    if _moving:
        $Tracks.assigned_animation = id
    return active


func follow(frame: int) -> bool:
    # 필름에서 건너뛴 장수만큼 인쇄도 건너뛴다. 인쇄할 내용이 고정된 종이는 한 번만 그린다.
    if _moving:
        $Tracks.seek(frame / 12.0, true)
    return _moving
