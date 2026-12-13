extends TextureRect
## 대화지에만 거는 필름. 증거물 아이콘과 필드의 부엉이 리소스를 바꾸지 않는다.
@export_range(1, 30) var fps := 12
@export_range(1, 60) var poses := 28
@export_range(0.0, 1.0, 0.01) var delay := 0.08
var frame := 0
var _elapsed := 0.0
var _stride := 1
var _cel: AtlasTexture


func _ready() -> void:
    # 말풍선과 여러 HUD에서 같은 첫 포즈를 동시에 쓸 수 있다.
    _cel = texture.duplicate() as AtlasTexture
    texture = _cel
    visibility_changed.connect(_visibility)
    set_process(false)


func _visibility() -> void:
    if not is_visible_in_tree():
        set_process(false)
        _show_cell(0)


func answer(state: RefCounted) -> void:
    set_process(false)
    _show_cell(0)
    if not visible or (state and not state.owl_moving()):
        return
    _elapsed = -delay
    _stride = [7, 4, 2, 1][clampi(state.motion_stage() - 1, 0, 3)] if state else 1
    set_process(true)


func _show_cell(index: int) -> void:
    if index == frame:
        return
    var size := _cel.atlas.get_size()
    var cell := _cel.region.size
    var columns := maxi(1, int(size.x / cell.x))
    frame = index
    var at := Vector2(index % columns, index / columns) * cell
    _cel.region = Rect2(at, cell)
    # 오림선도 같은 칸을 참조해야 양 옆 원화가 번지지 않는다.
    var offset := at / size
    var span := cell / size
    material.set_shader_parameter("crop", Vector4(offset.x, offset.y, span.x, span.y))


func _process(delta: float) -> void:
    _elapsed += delta
    var current := int(maxf(0.0, _elapsed) * fps)
    if current >= poses:
        _show_cell(0)
        set_process(false)
        return
    _show_cell(current - current % _stride)
