extends Control
## 세 흔적 옆의 원문을 따로 회수한다. 주인 칸에는 어떤 이름도 쓰지 않는다.
var _ink: Tween


func apply(data: RefCounted) -> void:
    if _ink:
        _ink.kill()
    _ink = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
    for i in 3:
        var original := $Names.get_child(i) as Label
        if data.witnessed(i):
            _ink.tween_property(original, "modulate:a", 1.0, .32)
        else:
            original.modulate.a = .0
    _ink.tween_property($Shadow,"scale:x",1.-float(data.raised)/data.COATS,.26)
