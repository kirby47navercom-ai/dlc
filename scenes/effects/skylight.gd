@tool
extends Marker2D
## 마커가 햇빛이 닿는 화면 좌표다. 기울기는 창틀의 그림자가 뻗는 방향을 정한다.
@export_file("*.png", "*.webp") var example: String
@export var tint := Color("ffdfa0")
@export_range(0, 1, .01) var sun := .6
@export_range(-1.5, 1.5, .01) var lean := .46
@export_range(0, 1, .01) var greenhouse := 0.
@export_range(0, 1, .01) var furnace := 0.
@export_range(0, 1, .01) var canal := 0.
