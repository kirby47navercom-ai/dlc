@tool
extends Node2D

const FOOT_TOLERANCE := 50.0
@export_range(1, 400, 1) var reach := 160.0
@export_range(1, 600, 1) var prompt_height := 210.0


func contains(feet: Vector2) -> bool:
    var distance := (feet - global_position).abs()
    return distance.x <= reach and distance.y <= FOOT_TOLERANCE
