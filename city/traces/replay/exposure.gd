extends Sprite2D
## Anchors, timing and extra proof are edited on the prop in the street's
## projection scene. The echo playhead owns every frame, including rewind.
@export var requires: PackedStringArray
@export var unless: PackedStringArray
@export_group("노출")
@export_range(0,1,.01) var start := 0.0
@export_range(0,1,.01) var end := 1.0
@export_range(0,1,.01) var land := .18
@export_range(0,1,.01) var leave := 1.0
@export var from := Vector2.ZERO
@export var to := Vector2.ZERO
@export_range(-160,160,1,"degrees") var angle := 0.0
@export var backspin := false
@export var projection_ink := Color("fff7d2")
@onready var _center := position
@onready var _tilt := rotation
@onready var _tint := modulate
var _on := false


func prepare(record: RefCounted) -> void:
    _on=true
    for tag in requires:
        if not record.proved(tag):
            _on=false
            break
    for tag in unless:
        if record.proved(tag):
            _on=false
            break
    hide()


func expose(t: float, quiet: bool) -> void:
    visible=_on and t>=start and t<=end
    if not visible:
        return
    var move := smoothstep(start,maxf(start+.001,land),t)
    var exit := smoothstep(leave,maxf(leave+.001,end),t) if leave<end else 0.0
    var alpha := minf(smoothstep(start-.001,start+.055,t),1.0-smoothstep(end-.04,end+.001,t))
    if quiet:
        move=1.0
        exit=0.0
        alpha=1.0
    position=_center + from*(1.0-move) + to*exit
    rotation=_tilt+deg_to_rad(angle)*(1.0-move)
    modulate=_tint*Color(projection_ink,alpha)
    if hframes*vframes>1:
        var phase := clampf((t-start)/(end-start),0.0,1.0)
        if backspin:
            phase=1.0-phase
        frame=roundi((hframes*vframes-1)*phase)
