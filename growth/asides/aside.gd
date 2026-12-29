extends Node2D
## 수사 흐름을 멈추지 않는 짧은 대화. 이동 입력을 가로채거나 조사 보상을 주지 않는다.
@export_group("거리의 농담")
@export_multiline var crate: String
@export_multiline var drop: String
@export_multiline var rail: String
@export_multiline var garden: String
@export_multiline var wire: String
@export_group("현장을 지날 때")
@export_multiline var pass_news: String
@export_multiline var pass_station: String
@export_multiline var pass_garden: String
@export_multiline var pass_press: String
@export_multiline var scale_check: String
## 5화에서 뛰어갔다가 걸어 돌아올 때, 7화에서 활자판을 들고 돌아올 때.
@export_multiline var back_press: String
@export_multiline var back_tower: String
@export_range(160,480,10,"suffix:px") var greeting_reach := 330.0
@export_group("말풍선")
@export_range(0.08,0.3,0.01) var pop_time := .16
@export_range(0.05,0.18,0.01) var char_time := .096
@export_range(5,180,1) var interval := 45
@export var draft_margin := 20.0
@export_group("행동")
@export var flower_reach := 192.0
@export var glide_length := 0.42
@export var drop_height := 415.0
@export var miss_margin := 145.0
@export var ledge_above := 350.0
@export var perch := Vector2(0,-212)
## 약속한 뒤 처음 이만큼 떨어지면 오토가 먼저 받친다.
@export var catch_drop := 230.0
@onready var runtime = get_parent()
@onready var slip: Panel = $Whisper/Slip
@onready var words: Label = $Whisper/Slip/Words
@onready var face: TextureRect = $Whisper/Slip/Face
@onready var _paper: StyleBox = slip.get_theme_stylebox("panel")
@onready var _illustrated_left := words.position.x
var _game
var _hero
var _owl
var _state
var _zone := -1
var guest := ""
var _lines := PackedStringArray()
var _pending := ""
var _line := 0
var _deadline := 0.0
var _air := false
var _start := Vector2.ZERO
var _peak := 0.0
var _glide := 0.0
var _hook := false
var _charged := false
var _base: Vector2
var _busy: Tween
var _rest := 0.0
var _expected := ""
var _queue_left := 0.0
var _ran := false


func _ready() -> void:
    _base=slip.position
    slip.hide()
    set_process(false)


func bind(game, state, district: int) -> void:
    _stop()
    if state!=_state:
        _rest=0.0
        _ran=false
    _game=game
    _zone=district
    _state=state
    _hero=game.hero
    _owl=game.world.owl if district<0 else game.owl
    _start=_hero.position
    _air=false
    _expected=""
    _hook=false
    _charged=false
    _glide=0
    $Petals.emitting=false
    set_process(true)


func _quiet() -> bool:
    return runtime.active and _game.mode==_game.Mode.FIELD and runtime._mail<=0 and not _game.hud.insight.visible and not (_zone>=0 and _game.record.has("6:won") and _game.record.level<7)


## 길에서 한 번만 스치는 증인의 말은 잡담 사이의 쉬는 시간을 기다리지 않는다.
func available(id: String, urgent := false) -> bool:
    return _state and _pending.is_empty() and _expected.is_empty() and (urgent or _rest<=0) and not _state.runs.has("aside_"+id) and _quiet()


func _stop() -> void:
    if _busy:
        _busy.kill()
    slip.hide()
    if is_instance_valid(_owl):
        _owl.perch_time=0
    _pending=""
    guest=""
    _lines.clear()


func behind_box(box: Node2D) -> bool:
    if not _hero.crouched or not available("crate"):
        return false
    if _state.people_restored():
        box.get_node("Wood").play_once(1.06)
    runtime._cue(&"latch")
    _owl.set_perch(box.global_position+perch,4.8)
    _start_line("crate")
    return true


func boarded() -> void:
    if available("rail") and _game.record.level in [2,3,4,5] and _passing_line().is_empty():
        _queue("rail",1.5)


## Leave the side trip optional. A passenger who never visits the station
## or who brings the evidence back first loses no clues or rewards.
func _passing_line() -> String:
    if _zone not in [1,3,4]:
        return ""
    var book = _game.record
    if _zone==1 and book.level==4 and book.has("4:visited") and not book.has("4:won") \
            and not _state.research.records.has("punch") and not _state.research.proved("punch"):
        return "pass_news"
    if book.level==6 and book.has("6:npc") and not book.has("6:won") \
            and not _state.research.records.has("consent") and not _state.research.proved("consent"):
        return {1:"pass_station",3:"pass_garden",4:"pass_press"}[_zone]
    return ""


func _greet() -> void:
    if absf(_hero.velocity.x)<12.0:
        return
    var id := _passing_line()
    if id.is_empty() or not available(id,true):
        return
    var witness: Node2D = _game.points.get_node("NPC")
    var portrait: Sprite2D = witness.get_node("Icon")
    var delta_x: float = portrait.global_position.x - _hero.global_position.x
    if portrait.is_visible_in_tree() and absf(delta_x) <= greeting_reach and delta_x * _hero.velocity.x >= 0.0 \
            and absf(witness.global_position.y - _hero.global_position.y) <= 72.0:
        _start_line(id)


## 물증을 들고 돌아오는 빈 길에서 한 번만 말한다.
func _carry_back() -> void:
    var file = _state.research
    var speed := absf(_hero.velocity.x)
    var running: bool = speed > _hero.run_speed * .95
    if speed < 12.0:
        return
    if _game.record.level==4 and _zone in [0,1] and not file.proved("punch"):
        if not file.records.has("punch"):
            _ran = _ran or running
        elif _ran and not running and available("back_press"):
            _start_line("back_press")
    elif _game.record.level==6 and _zone in [1,4] and file.records.has("consent") and not file.proved("consent") \
            and available("back_tower"):
        _start_line("back_tower")


## 날개 방의 약속. 옥상에서 처음 떨어질 때 F를 누르기 전에 오토가 먼저 온다.
func _keep_promise() -> void:
    if _state.runs.has("aside_catch") or not _quiet() or _hero.traversal.floating or _hero.traversal.plunging or _hero.velocity.y < 600.0 \
            or _hero.position.y - _start.y < catch_drop:
        return
    if _hero.ask_otto():
        _state.runs["aside_catch"]=1
        runtime._cue(&"travel")


func test_balance() -> bool:
    if _zone != 2 or not available("scale_check",true):
        return false
    _start_line("scale_check")
    return true


func hooked(from: Vector2) -> void:
    if _zone==4 and available("wire") and from.y-_hero.position.y>ledge_above:
        _hook=true
        _air=true
        _peak=_hero.position.y
        _start=from


func _on_bed() -> bool:
    if _zone!=3:
        return false
    for flower in _game.street.get_node("Decor").get_children():
        if flower.is_in_group(&"flower_bed") and absf(flower.position.x-_hero.position.x)<flower_reach and absf(flower.position.y-_hero.position.y)<120:
            return true
    return false


func _observe(delta: float) -> void:
    var at: Vector2 = _hero.position
    if not _hero.is_on_floor():
        if not _air:
            _peak=at.y
            _glide=0
            _charged=_hero.velocity.y < -_hero.jump_speed-120 and _state.research.proved("weight")
        _air=true
        _peak=minf(_peak,at.y)
        if _hero.traversal.floating:
            _glide+=delta
        _keep_promise()
        return
    if _air:
        var height := at.y-_peak
        if _hook and available("wire"):
            _queue("wire",.15)
            runtime._cue(&"latch")
            _owl.set_perch(at+Vector2(-_hero.facing*102,-234),.78)
        elif _zone==1 and _charged and height>drop_height and absf(at.x-_start.x)<miss_margin and absf(at.y-_start.y)<30 and available("drop"):
            var route: Node2D = _game.roofs.route("time")
            if not _state.research.proved("time") and absf(route.global_position.x-at.x)<680:
                _hero.get_node("Dust").restart()
                _owl.set_perch(at+Vector2(-_hero.facing*134,-94),1.25)
                _queue("drop",.48)
        elif _zone==3 and height>drop_height and _glide>=glide_length and available("garden") and _on_bed():
            $Petals.global_position=at-Vector2(0,23)
            $Petals.restart()
            runtime._cue(&"fit")
            _queue("garden",.24)
    if _expected.is_empty():
        if _zone in [1,3,4]:
            _greet()
        if _pending.is_empty():
            _carry_back()
    _start=at
    _air=false
    _hook=false


func _queue(id: String, delay: float) -> void:
    _expected=id
    _queue_left=delay


func _start_line(id: String) -> void:
    _pending=id
    _state.runs["aside_"+id]=1
    _rest=interval
    _game.save_now()
    _lines=get(id).split("\n",false)
    _line=0
    _next()


func _next() -> void:
    var hud = _game.hud
    if _line>=_lines.size():
        if not hud.motion.enabled:
            _stop()
            return
        _busy=create_tween().set_parallel()
        _busy.tween_property(slip,"modulate:a",0.0,pop_time)
        _busy.tween_property(slip,"position:y",slip.position.y-7,pop_time)
        _busy.chain().tween_callback(_stop)
        _deadline=INF
        return
    var parts := _lines[_line].split("|",false,1)
    var nora := parts[0].begins_with("탐정")
    var decorated: bool = hud._decorated
    slip.add_theme_stylebox_override("panel",_paper if decorated else hud.draft)
    slip.material=null if hud._painted else hud.graphite
    face.visible=decorated
    words.position.x=_illustrated_left if decorated else draft_margin
    var actor := parts[0].get_slice("@",0)
    var speaker: String=hud.speaker_names.get(actor,actor)
    guest = actor if actor != "부엉이" and not nora else ""
    words.text=parts[1] if decorated else speaker+"　"+parts[1]
    var ink := Color("193549") if nora else Color("7d3928")
    words.add_theme_color_override("font_color",ink if hud._painted else hud.PENCIL)
    if decorated and nora:
        var pose := clampi(int(parts[0].get_slice("@",1)),1,hud.expressions.size())
        if not hud.expressive and _state.rank()<6 and pose not in [1,2,3,4,9]:
            pose=1
        face.texture=hud.expressions[pose-1]
        face.material=hud._cutout(face.texture)
    elif decorated and guest in hud.FACES:
        var portraits: Array = hud.FACES[guest]
        var number := clampi(int(parts[0].get_slice("@",1)),1,portraits.size())
        face.texture=portraits[number-1]
        face.material=hud._cutout(face.texture)
    elif decorated:
        face.texture=preload("res://art/dialogue/otto.tres")
        face.material=hud._cutout(face.texture)
    if actor=="부엉이" and _state.owl_moving():
        _owl.acknowledge()
    var printed := tr(words.text)
    var span := words.get_theme_font("font").get_string_size(printed,HORIZONTAL_ALIGNMENT_LEFT,-1,words.get_theme_font_size("font_size")).x
    words.size.x=ceilf(span)+4
    slip.size.x=words.position.x+words.size.x+21
    var point: Vector2 = _hero.get_global_transform_with_canvas().origin
    var target := Vector2(_base.x if point.x>=685 else 1600.0-_base.x-slip.size.x,_base.y)
    target.x+=0 if nora else 33
    var with_motion: bool = hud.motion.enabled
    slip.position=target
    slip.show()
    slip.modulate.a=1
    if with_motion:
        if _busy:
            _busy.kill()
        _busy=create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        _busy.tween_property(slip,"position",target,pop_time).from(target+Vector2(-9,13))
        _busy.tween_property(slip,"modulate:a",1.0,pop_time*.7).from(.0)
    var pace := char_time / 1.8 if TranslationServer.get_locale().begins_with("en") else char_time
    _deadline=maxf(2.26,printed.length()*pace+.79)
    _line+=1


func _process(delta: float) -> void:
    if not _quiet():
        _expected=""
        if not _pending.is_empty():
            _stop()
        _air=false
        return
    _rest=maxf(0,_rest-delta)
    if not _pending.is_empty():
        _deadline-=delta
        if _deadline<=0:
            _next()
    elif not _expected.is_empty():
        _queue_left-=delta
        if _queue_left<=0:
            var next := _expected
            _expected=""
            if available(next):
                _start_line(next)
    elif _zone >= 0:
        _observe(delta)
