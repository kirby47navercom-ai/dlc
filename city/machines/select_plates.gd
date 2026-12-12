extends Control
## 인쇄된 명판의 선택 상태는 크레인과 분기기에서 공유한다.
@export var paths: Array[NodePath]
@export var idle: StyleBox
@export var current: StyleBox


func select(index: int) -> void:
    for i in paths.size():
        get_node(paths[i]).add_theme_stylebox_override("panel", current if i == index else idle)
