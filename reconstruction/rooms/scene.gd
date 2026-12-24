extends Node2D
## 배경은 카메라보다 천천히 흐른다. 바닥과 손잡이, 주민의 발 기준점은 고정한다.
@export_range(40,300,1) var reach:=160.0
@export_range(20,220,1) var pass_range:=91.0
@export_range(.0,2,.01) var memory_time:=1.05
@export_range(1,20,.1) var look_speed:=8.0
## 도구를 지나칠 때만 윤곽을 연하게 한다. 발판, 단서, 황동 조사 원은 그대로 둔다.
@export_range(0.25,1.0,.01) var crossing_opacity:=.46
## 낮은 물건도 조사 표시와 그 사이를 오토가 가리지 않도록 자리를 비운다.
@export var companion_clearance:=Vector2(134,230)
@export var visitor:String
@export var episode:=0
@onready var stages:Node2D=$Route
@onready var station:Node2D=$Instruments
@onready var resident:Sprite2D=get_node_or_null("Visitor/Icon")
@onready var exchange=get_node_or_null("WitnessPlace/Exchange")
@onready var memory:Sprite2D=get_node_or_null("Memory")
@onready var feed:Node2D=get_node_or_null("Route/Point1/Feed")
@onready var awning:Sprite2D=get_node_or_null("PaintedSky")
@onready var stage_width:float=$Floor/Right.position.x
var time:=0.0
var projectors: Array[Node2D] = []
var _props: Array[Node2D] = []
var showing:=false
var _last:=""
var _turn:=1.0
var _memory_weight:=0.0


func _ready() -> void:
    for item in find_children("*","Sprite2D"):
        if item.texture and item.hframes>1:item.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
    $Horizon.material=$Horizon.material.duplicate()
    if memory:
        memory.material=memory.material.duplicate()
        memory.modulate.a=0.0
    for item in station.get_children():
        _props.append(item)
    for stop in stages.get_children():
        if stop.has_node("Projector"): projectors.append(stop.get_node("Projector"))
        if stop.has_node("Mover") and episode!=0:_props.append(stop.get_node("Mover"))
    if has_node("Tracks"): $Tracks.hide()
    $Marks.visible=false


func eye(left:float) -> void:
    var pan:=clampf(left/(stage_width-1600.0),0.0,1.0)
    var distance:float=$Horizon.texture.get_width()*$Horizon.scale.x-1600.0
    var x:=left-pan*distance
    $Horizon.position.x=x
    if memory:memory.position.x=x
    if awning:awning.position.x=x
    $Dust.position.x=left+800


func reveal(opened:bool,fast:=false) -> void:
    showing=opened
    if fast:_memory_weight=float(opened)


func arrange(on_route:bool, step:int, fast:bool) -> void:
    if has_node("Tracks"):
        $Tracks.visible=on_route
        $Instruments/Meeting.visible=step>=2
    if feed: feed.operate(on_route,step,fast)
    if awning: awning.pull(step>0,fast)
    for mount in projectors:
        mount.focus(on_route and (episode!=8 or step>0),step>mount.get_parent().get_index(),fast)


func companion_offset(actor) -> Vector2:
    var offset:Vector2=actor.owl_distance
    var facing:float=actor.hero.facing if actor.hero.mobility else 1.0
    var perch:Vector2=actor.hero.global_position+Vector2(-offset.x*facing,offset.y)
    for prop in _props:
        if not prop.visible:continue
        var gap:Vector2=perch-prop.get_node("Icon").global_position
        if absf(gap.x)<companion_clearance.x and absf(gap.y)<companion_clearance.y:
            offset.x=-offset.x
            break
    return offset


func _pose(actor,delta:float) -> void:
    if not resident or not resident.visible:return
    if not actor.state.people_restored() and not actor.state.has("ANI_04") and not actor.state.has("GFX_03"):
        return
    var talk:Control=actor.hud.talk
    var speaking:bool=talk.visible and talk.get_node("Speaker").text==visitor
    var words:String=talk.get_node("Body").text if speaking else ""
    var distance:float=actor.hero.position.x-resident.global_position.x
    if absf(distance)>44:
        _turn=move_toward(_turn,1.0 if distance>0 else -1.0,delta*look_speed*2)
    resident.flip_h=_turn>0
    resident.play_resident(delta,speaking,words!=_last,not actor.state.people_restored())
    _last=words


func tick(actor,delta:float,left:float) -> void:
    time+=delta
    var prefs = actor.hud.preferences
    var seconds := 0.0 if prefs and prefs.values.motion else time
    $Horizon.material.set_shader_parameter("room_time",seconds)
    eye(left)
    _pose(actor,delta)
    for prop in _props:
        var offset:Vector2=actor.hero.global_position-prop.get_node("Icon").global_position
        var gap:=maxf(absf(offset.x),absf(offset.y-90.0)-62.0)
        prop.modulate.a=lerpf(crossing_opacity,1.0,smoothstep(40.0,148.0,gap))
    if memory:
        memory.material.set_shader_parameter("room_time",seconds)
        _memory_weight=move_toward(_memory_weight,float(showing),delta/maxf(.01,memory_time))
        memory.modulate.a=smoothstep(0.0,1.0,_memory_weight)
        # The recovered street already contains the old doorstep and the delivered letter.
        $Instruments/First.modulate.a *= 1.0 - memory.modulate.a
        if actor.state.rank()>=5 or actor.state.has("ECO_TOWN"):
            memory.get_node("Rain").listen(memory.modulate.a)
