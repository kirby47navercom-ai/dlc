extends Control
## 세 흔적 옆의 원문을 따로 회수한다. 주인 칸에는 어떤 이름도 쓰지 않는다.
@export_range(0.2,0.8,.01) var translucency := 0.47
@export_range(0, 28, 1, "suffix:px") var annotation_lift := 19.0
var _ink: Tween
@onready var _centers := [$Names/Name0.position,$Names/Name1.position,$Names/Name2.position]


func apply(data: RefCounted) -> void:
    if _ink:
        _ink.kill()
    _ink = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
    var annotate: bool = data.has_aid(data.Aid.GLOSS)
    $Gloss.visible = annotate
    $Shadow.modulate.a = translucency if data.has_aid(data.Aid.WINDOW) and data.side==1 else 1.0
    for i in 3:
        var original := $Names.get_child(i) as Label
        var note := $Gloss.get_child(i) as Label
        original.position = _centers[i] + Vector2.UP * (annotation_lift if annotate else 0.0)
        note.visible = annotate and data.witnessed(i)
        if data.witnessed(i):
            _ink.tween_property(original, "modulate:a", 1.0, .32)
        else:
            original.modulate.a = .0
    _ink.tween_property($Shadow,"scale:x",1.-float(data.raised)/data.COATS,.26)
