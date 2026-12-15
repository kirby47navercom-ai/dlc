@tool
extends Marker2D
## 마커는 초점을 둘 물체의 위치다. screen_y는 화면 속에서 같은 물체를 놓을 높이다.
@export_range(1.,2.6,.01,"suffix:×") var zoom := 1.25:
    set(value):
        zoom = value
        if guide: queue_redraw()
@export_range(540,740,1,"suffix:px") var screen_y := 670:
    set(value):
        screen_y = value
        if guide: queue_redraw()
@export_range(.12,2.,.01,"suffix:s") var duration := .75
@export_range(.0,.6,.01,"suffix:s") var linger := .0
@export_range(.0,1.,.01) var depth := .24
## 편집기에서만 전체 프레임과 상단 대화창 아래의 안전선을 그린다.
@export var guide := false:
    set(value):
        guide = value
        queue_redraw()


func _draw() -> void:
    if not Engine.is_editor_hint() or not guide: return
    var area := Rect2(-Vector2(800,screen_y)/zoom,Vector2(1600,900)/zoom)
    draw_rect(area,Color(1,.78,.29),false,2.)
    var start := area.position+Vector2(0,350/zoom)
    draw_line(start,start+Vector2(area.size.x,0),Color(1,.82,.52),1.)
