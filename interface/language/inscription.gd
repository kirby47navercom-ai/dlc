extends Label
## 장식에 인쇄되는 문구. 씬에서 지정한 글자 크기와 인쇄 영역을 상한으로 쓴다.
const Typeset := preload("res://interface/language/typeset.gd")

@export_range(0, 32, 1, "suffix:px") var margin := 4.0


func _ready() -> void:
    Typeset.line(self,margin)


func write(copy: String) -> void:
    text = copy
    Typeset.line(self,margin)
