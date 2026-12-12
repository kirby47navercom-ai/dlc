@tool
extends Node2D
## 2D 뷰포트 전용이다. 노라의 발이 들어오는 고정 조사 지점을 이동하면서 확인한다.
## 청록색은 E 범위, 붉은 빗금은 두 위치가 동시에 반응하는 구간이다.
@export var show_reach := false:
    set(value):
        show_reach = value
        set_process(Engine.is_editor_hint() and value)
        queue_redraw()


func _ready() -> void:
    set_process(Engine.is_editor_hint() and show_reach)


func _process(_delta: float) -> void:
    queue_redraw()


func reach_boxes() -> Array[Rect2]:
    var boxes: Array[Rect2] = []
    for spot in get_children():
        if spot.name == &"Hook" or spot.get("reach") == null:
            continue
        var half := Vector2(spot.reach, spot.FOOT_TOLERANCE)
        boxes.append(Rect2(spot.position - half, half * 2.0))
    return boxes


func _draw() -> void:
    if not Engine.is_editor_hint() or not show_reach:
        return
    var boxes := reach_boxes()
    for i in boxes.size():
        draw_rect(boxes[i], Color(0.0, 0.85, 0.9, 0.21))
        draw_rect(boxes[i], Color(0.0, 0.95, 1.0), false, 3.0)
        for j in i:
            var overlap := boxes[i].intersection(boxes[j])
            if overlap.has_area():
                draw_rect(overlap, Color(0.93, 0.09, 0.07, 0.8))
                draw_line(overlap.position, overlap.end, Color.WHITE, 4.0)
                draw_line(Vector2(overlap.end.x, overlap.position.y),
                    Vector2(overlap.position.x, overlap.end.y), Color.WHITE, 4.0)
