extends Sprite2D
## 그림의 가로세로 비율을 지키고, 긴 거리에서는 같은 원화를 더 천천히 훑는다.
@export_range(0, 1) var depth := 0.235
@onready var start := position


func _ready() -> void:
    # 새 프레임의 카메라 이동량을 읽어 낮은 FPS에서도 하늘과 화면 사이에 틈이 남지 않게 한다.
    process_priority = 100


func _process(_delta: float) -> void:
    align_view()


func align_view() -> void:
    var view := get_viewport()
    var frame := view.get_visible_rect()
    # 화면 픽셀 대신 월드 좌표로 환산한다. 확대 중에도 배경 중심과 시차 비율을 유지한다.
    var corner := view.canvas_transform.affine_inverse() * frame.get_center() - frame.get_center()
    var camera := view.get_camera_2d()
    var ratio := depth
    if camera:
        var screen := frame.size.x
        var travel := maxf(1.0, camera.limit_right - camera.limit_left - screen)
        var margin := maxf(0.0, start.x + texture.get_width() * scale.x - screen - 12.0)
        ratio = minf(ratio, margin / travel)
    position = start + corner * Vector2(1.0 - ratio, 1.0)
