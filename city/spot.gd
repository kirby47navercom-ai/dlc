extends Node2D
## 발 위치를 기준으로 배치한다. 위층과 아래층의 조사 범위는 겹치지 않는다.
@export var caption := ""
@export var destination := -1
@export var height := 140.0
@export var reach := 153.0

func near(feet: Vector2) -> bool:
    return visible and absf(feet.y - global_position.y) <= 67 and absf(feet.x - global_position.x) < reach
