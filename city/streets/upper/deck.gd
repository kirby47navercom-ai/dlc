@tool
extends StaticBody2D
## 원점은 발이 닿는 중앙이다. 판정을 따로 맞출 필요가 없다.
enum Layer { BOTH, GRID, INK }
@export_range(210.0, 730.0, 1.0, "suffix:px") var width := 456.0:
    set(v):
        width = v
        if is_node_ready():
            _layout()
@export var layer := Layer.BOTH:
    set(v):
        layer = v
        if is_node_ready():
            _layout()
## 실제 지붕 턱에는 도르래가 없다. 너비와 발판 판정은 이동식 난간과 같다.
@export var fixed_balcony := false:
    set(v):
        fixed_balcony = v
        if is_node_ready():
            _layout()
## 유리실과 돔은 지붕 양 끝에서 매단다. 한가운데 도르래가 유리 너머로 비치지 않는다.
@export var roof_hangers := false:
    set(v):
        roof_hangers = v
        if is_node_ready():
            _layout()
var available := true
## 가는 길을 알려 줄 때만 쓴다. 점프와 충돌은 원래의 물리 판정으로 결정한다.
@export_enum("모아 뛰기","공중 딛기까지","위 대시까지") var climb_moves:=0
var _shift: Tween


func _ready() -> void:
    _layout()


func _layout() -> void:
    var central := not (fixed_balcony or roof_hangers)
    $Hoist.visible = central
    $Pulley.visible = central
    $Suspension.visible = central
    $Surface.shape.size.x = width
    $Canopy.scale.x = width / 414.0
    $Suspension.scale.x = (width - 60.0) / 470.0
    $GridSeal.visible = layer == Layer.GRID
    $InkSeal.visible = layer == Layer.INK
    for badge in [$GridSeal, $InkSeal]:
        badge.position.x = -width * 0.37
    $Canopy.modulate = [Color.WHITE,Color(0.52,1.02,1.24),Color(1.23,0.78,0.62)][layer]


func align_layer(pixel: bool, lit: bool) -> void:
    var next := layer == Layer.BOTH or (lit and pixel == (layer == Layer.GRID))
    if next == available:
        return
    available = next
    $Surface.set_deferred("disabled", not next)
    if _shift:
        _shift.kill()
    _shift = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    _shift.tween_property(self,"modulate:a",1.0 if next else 0.19,0.18)
