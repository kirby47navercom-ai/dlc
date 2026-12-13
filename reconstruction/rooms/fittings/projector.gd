@tool
extends Node2D
## 영사창은 경유지에 매단다. 필름과 천의 철편은 서로 다른 속도로 흔들린다.
@export var fragment: Texture2D:
    set(value):
        fragment = value
        if is_node_ready(): _fit()
@export var comparison := true:
    set(value):
        comparison = value
        if is_node_ready(): $Cut.visible = value
@export_range(0.12,1.2,0.01,"suffix:s") var exposure := 0.46
@export_range(50,132,1,"suffix:px") var image_size := 104.0
@export_range(0.0,1.0,0.01) var preview := 1.0:
    set(value):
        preview = value
        if Engine.is_editor_hint() and is_node_ready(): _place(value)
var active := false
var lifted := false
var _open := 0.0
var _time := 0.0
var _hook := 0.0


func _ready() -> void:
    _fit()
    if Engine.is_editor_hint():
        _place(preview)
    else:
        _hook = position.y
        hide()
    set_process(false)


func _fit() -> void:
    $Fragment.texture = fragment
    $Cut.visible = comparison
    if fragment:
        var size_px := fragment.get_size()
        $Fragment.scale = Vector2.ONE * image_size / maxf(size_px.x,size_px.y)


func focus(entered: bool, read: bool, fast: bool) -> void:
    if not entered:
        active = false
        hide()
        set_process(false)
        return
    if not active:
        active = true
        show()
        _time = 1.0 if fast else 0.0
    lifted = read
    if fast: _open = float(lifted)
    _update()
    set_process(_time<1.0 or _open!=float(lifted))


func _process(delta: float) -> void:
    _time = move_toward(_time,1.0,delta/exposure)
    _open = move_toward(_open,float(lifted),delta/exposure)
    _update()
    if _time==1.0 and _open==float(lifted): set_process(false)


func _draw() -> void:
    for side in [-1,1]:
        var anchor := Vector2(82*side,-84)
        var hook := anchor-Vector2(12*side,442)
        draw_line(hook,anchor,Color("3b271ded"),6.0,true)
        draw_line(hook,anchor,Color("dfb56b"),3.0,true)
        draw_line(hook-Vector2(1,0),anchor-Vector2(1,0),Color("f5dc98"),0.9,true)


func _update() -> void:
    var ease_in := 1.0-_time
    position.y = _hook - 110.0*ease_in*ease_in + 14.0*sin(_time*TAU)*ease_in
    modulate.a = smoothstep(0.0,0.52,_time)
    rotation = -0.056*sin(_time*TAU*2.0)*ease_in + 0.019*sin(_open*TAU)
    _place(smoothstep(0.0,1.0,_open))


func _place(lift: float) -> void:
    var remaining := 126.0*(1.0-lift)
    $Blind.visible = remaining>0.5
    $Blind.region_rect = Rect2(0,126.0-remaining,200,remaining)
    $Weight.position.y = -63.0+remaining
    $Pilot.modulate.a = 0.85 * lift
    $Cut.modulate.a = smoothstep(0.55,0.89,lift)
    $Glass.modulate = Color.WHITE * (1.0+0.43*sin(lift*PI))
    $Fragment.position.y = -3.0-11.0*(1.0-lift)
