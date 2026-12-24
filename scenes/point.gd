@tool
extends Node2D

const FOOT_TOLERANCE := 50.0
@export_range(1, 400, 1) var reach := 160.0
@export_range(1, 600, 1) var prompt_height := 210.0
## 조사 대상 위에 설비가 있으면 쪽지를 옆으로 옮긴다.
@export_range(-400.0, 400.0, 1.0) var prompt_x := 0.0
## 안내 쪽지에 겹치지 않게 물건 가장자리에 놓는다.
@export var glint_offset := Vector2(0, 36)


func contains(feet: Vector2) -> bool:
    var distance := (feet - global_position).abs()
    return distance.x <= reach and distance.y <= FOOT_TOLERANCE
