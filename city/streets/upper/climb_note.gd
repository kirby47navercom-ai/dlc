extends PanelContainer
## 수첩이 가리키는 발판을 향해 뛴다. 각 동작과 전환의 타이밍은 플레이어가 정한다.
signal requested(code: int, target_x: float, upward: bool)
const Deck=preload("res://city/streets/upper/deck.gd")
@export_range(2,12,.25,"suffix:s") var read_time:=5.5
@export_range(1,6,.25,"suffix:s") var retry_time:=3.0
@export_range(.05,.4,.01,"suffix:s") var unfold_time:=.18
@export_range(.72,1.0,.01) var completed_opacity:=.76
@export_range(.05,.35,.01,"suffix:s") var release_delay:=.12
@export_range(80,450,10,"suffix:px/s") var apex_cue:=280.0
@export var ready_ink:=Color("ffdf96")
@export var directions: PackedScene
var charge: HBoxContainer
var hold: Control
var jump: Control
var pressure: ColorRect
var release_key: Control
var swap: Control
var step_key: Control
var jet: HBoxContainer
var up: Control
var dash: Control
var title: Label
var arrow: Polygon2D
var _home:Vector2
var _opening:Tween
var _at:=-1
var _remaining:=0.0
var _retry:=0.0
var _held_in_air:=0.0
var _next:Node2D


func _ready() -> void:
    _home=position
    hide()


func _prepare() -> void:
    if charge:
        return
    add_child(directions.instantiate())
    charge = $Margin/Notes/Charge
    hold = $Margin/Notes/Charge/Hold
    jump = $Margin/Notes/Charge/Jump
    pressure = $Margin/Notes/Rule/Pressure
    release_key = $Margin/Notes/Release
    swap = $Margin/Notes/ShiftLayer
    step_key = $Margin/Notes/Step
    jet = $Margin/Notes/Jet
    up = $Margin/Notes/Jet/Up
    dash = $Margin/Notes/Jet/Dash
    title = $Margin/Notes/Heading/Title
    arrow = $Margin/Notes/Heading/Bearing/Arrow
    for button in [hold,jump,swap,step_key,up,dash]:
        button.activated.connect(_press)


func _press(code:int) -> void:
    if not visible or not is_instance_valid(_next):return
    _remaining=read_time
    if code in [KEY_W,KEY_SHIFT]:
        requested.emit(KEY_SHIFT,NAN,true)
    else:
        requested.emit(code,_next.global_position.x if code==KEY_SPACE else NAN,false)


func clear() -> void:
    hide()
    _at=-1
    _next=null
    _retry=0.0
    _held_in_air=0.0
    if release_key:
        release_key.hide()
        pressure.hide()
    _remaining=0.0


func _open(game) -> void:
    reset_size()
    if visible:return
    if _opening:_opening.kill()
    position=_home
    modulate.a=1.0
    show()
    if game.hud.motion.enabled:
        _opening=create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
        _opening.tween_property(self,"position:x",_home.x,unfold_time).from(_home.x-24.0)
        _opening.tween_property(self,"modulate:a",1.0,unfold_time).from(.0)


func before_switch(game) -> void:
    var site=game.roofs.climb
    if not site or not site.available or not game.hero.is_on_floor():return
    var step:int=game.roofs.foothold(site,game.hero)
    if step<0 or step>=site.waypoints.size()-1:return
    var support=game.roofs.get_node(site.waypoints[step])
    if support is Deck and support.layer!=Deck.Layer.BOTH and support.available:
        clear()
        _prepare()
        _retry=retry_time
        title.text=site.location
        arrow.rotation=-PI*.5
        charge.hide()
        swap.show()
        swap.clickable=false
        swap.modulate.a=1.0
        swap.caption="발판을 떠난 뒤 공중에서 전환"
        step_key.hide()
        jet.hide()
        _open(game)


func _landmark(game,site:Node2D,index:int) -> void:
    _at=index
    _next=game.roofs.get_node(site.waypoints[index+1])
    _remaining=read_time
    var moves:int=_next.climb_moves if _next is Deck else 0
    if (moves>0 and not game.hero.traversal.unlocked("rails")) or (moves>1 and not game.hero.boost):
        clear()
        return
    _prepare()
    title.text=site.location
    charge.show()
    release_key.hide()
    step_key.visible=moves>=1
    jet.visible=moves>=2
    swap.visible=_next is Deck and not _next.available
    if _next is Deck and _next.layer!=Deck.Layer.BOTH:
        swap.caption="점프 후 도트 발판 켜기" if _next.layer==Deck.Layer.GRID else "점프 후 선화 발판 켜기"
    _open(game)


func guide(game,delta:float) -> void:
    var site=game.roofs.climb
    var hero=game.hero
    if not site or not site.available or not hero.mobility or not hero.traversal.unlocked("weight"):
        if visible or _at>=0:clear()
        return
    if _retry>0:
        _retry-=delta
        if _retry>0 and not hero.crouched:return
        clear()
    var grounded:bool=hero.is_on_floor()
    if grounded:
        var index:int=game.roofs.foothold(site,hero)
        if index<0 or index>=site.waypoints.size()-1:
            clear()
            return
        if index!=_at:
            _landmark(game,site,index)
            if _at<0:return
        if hero.crouched or get_global_rect().has_point(get_global_mouse_position()):
            _remaining=read_time
            if not visible:_open(game)
        _remaining-=delta
        if _remaining<=0:
            hide()
            return
    if not visible or not is_instance_valid(_next):return
    var vector:Vector2=_next.global_position-hero.global_position
    arrow.rotation=vector.angle() if vector.length()>24.0 else -PI*.5
    var flight=hero.traversal
    # S가 남아 있으면 W와 상쇄돼 위쪽 대시를 할 수 없다. 바로 뗐다면 안내를 바꾸지 않는다.
    _held_in_air=_held_in_air+delta if not grounded and Input.is_action_pressed(&"crouch") else 0.0
    release_key.visible=_held_in_air>=release_delay
    charge.visible=not release_key.visible
    charge.modulate.a=1.0 if grounded else completed_opacity
    hold.clickable=grounded
    jump.clickable=grounded
    pressure.visible=grounded and (flight.charge>0 or flight.reserve>0)
    if pressure.visible:
        pressure.anchor_right=1.0 if flight.reserve>0 else flight.charge/flight.charge_time
    hold.modulate=ready_ink if hero.crouched else Color.WHITE
    jump.modulate=ready_ink if grounded and flight.reserve>0.0 else Color.WHITE
    swap.clickable=swap.visible and not grounded and not _next.available
    step_key.clickable=step_key.visible and not grounded and not flight.stepped
    var thrust:bool=jet.visible and not grounded and not flight.aimed
    up.clickable=thrust
    dash.clickable=thrust
    if _next is Deck and _next.layer!=Deck.Layer.BOTH:
        if grounded and swap.visible==_next.available:
            swap.visible=not _next.available
            reset_size()
        swap.modulate.a=completed_opacity if _next.available else 1.0
    var near_apex:bool=not grounded and absf(hero.velocity.y)<=apex_cue
    var done:=Color(Color.WHITE,completed_opacity)
    step_key.modulate=done if flight.stepped else (ready_ink if near_apex else Color.WHITE)
    jet.modulate=done if flight.aimed else (ready_ink if near_apex and flight.stepped else Color.WHITE)
