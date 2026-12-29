extends Node2D
## A thermal print records where Nora stopped. Replay records when she paused.
## Both are optional shortcuts to one manipulation of the same evidence.
@export_enum("rails","cool","draft") var record_id := "rails"
@export_range(100,480,5,"suffix:px") var reach := 355.0
@export_range(32,160,2,"suffix:px") var threshold := 70.0
@export_range(.05,.6,.01,"suffix:s") var exposure := .18
var _at := -1
var _elapsed := 0.
var _developing := [0.,0.]
var _recorded := 0
var _linger := 0.
var _film := false
@onready var _photos: Array[Node2D] = [$Left,$Right]


func _ready() -> void:
    clear()


func clear() -> void:
    _at=-1
    _elapsed=0.
    _developing.fill(0.)
    _linger=0.
    hide()


func _available(game: Node) -> bool:
    var at: Vector2=to_local(game.hero.global_position)
    if absf(at.x)>reach or absf(at.y)>105 or not game.hero.is_on_floor() or game.growth.delivery_active():
        return false
    if game.mode!=game.Mode.FIELD or game.survey.active or game.growth._mail>0:
        return false
    match record_id:
        "rails": return game.state.research.proved("iron")
        "cool": return game.has("b") or game.state.research.proved("mold")
        "draft": return game.state.research.proved("type")
    return false


func hint(game: Node) -> String:
    if not _available(game) or game.state.research.imprints(record_id)==3:
        return ""
    if game.echo_left>0:
        return ""
    if game.thermal:
        return tr("양쪽에서 멈춰 대조") if record_id!="draft" else ""
    if record_id!="draft" and game.state.has("SYS_THERM"):
        return "Q   두 자국 살피기"
    if _can_pause(game):
        return "R   두 순간 포착"
    return ""


func _can_pause(game: Node) -> bool:
    return game.state.has("SYS_ECHO") and game.state.research.proved("time") \
        and (game.zone==4 or game.has("echo"))


func examine(game: Node, delta: float) -> void:
    var film: bool=game.echo_left>0
    if not (game.thermal or film) or not _available(game) \
            or (film and (not _can_pause(game) or game.projection.visible)) \
            or (not film and record_id=="draft"):
        if visible: clear()
        return
    var book=game.state.research
    _recorded=book.imprints(record_id)
    if _recorded==3 and _linger<=0:
        if visible: clear()
        return
    if _film!=film:
        clear()
        _film=film
    show()
    var side: int
    if film:
        side=int(game.echo_left<=game.replay_seconds*.5)
    else:
        var distance: float=to_local(game.hero.global_position).x
        side=int(distance>0) if absf(distance)>=threshold else -1
    if _at!=side:
        _elapsed=0.
        _at=side
    if not film and game.growth.studying():
        _elapsed+=delta
    else:
        _elapsed=0.
    var focus: bool=game.film_paused if film else _elapsed>=exposure
    if focus and side>=0 and book.take_imprint(record_id,side):
        _recorded=book.imprints(record_id)
        _developing[side]=.45
        _linger=1.35 if _recorded==3 else 0.
        game.music.cue(&"fit" if _recorded==3 else &"latch")
        game.record.queue_checkpoint(game.street_position())
    var quiet: bool=game.hud.preferences and game.hud.preferences.values.motion
    if not game.film_paused:
        _linger=maxf(_linger-delta,0.)
    modulate.a=smoothstep(0.,.27,_linger) if _recorded==3 else 1.
    for i in 2:
        var pinned:=bool(_recorded&(1<<i))
        _developing[i]=maxf(0.,_developing[i]-delta)
        _photos[i].present(record_id,i,pinned or i==side,pinned,0. if quiet else _developing[i]/.45)
    queue_redraw()


func _draw() -> void:
    for i in 2:
        var at:=_photos[i].position+Vector2(0,65)
        var end:=Vector2(at.x,-6)
        var hot: bool=i==_at or bool(_recorded&(1<<i))
        var color:=Color("ffda87") if hot else Color("b2d6d7")
        # The owl follows at head height. No line through either face.
        var mark:=at+Vector2(0,14)
        for edge in [-1,1]:
            draw_line(mark+Vector2(10*edge,-9),mark,Color("183f46"),7,true)
            draw_line(mark+Vector2(10*edge,-9),mark,color,3,true)
        if not _film:
            for radius in [14.,26.]:
                draw_set_transform(end,0,Vector2(1,.48))
                draw_arc(Vector2.ZERO,radius,0,TAU,31,Color("183f46"),6,true)
                draw_arc(Vector2.ZERO,radius,0,TAU,31,color,3,true)
            draw_set_transform(Vector2.ZERO)
    if _recorded in [1,2] and not _film:
        var way:=1 if _recorded==1 else -1
        for x in [12,28]:
            var tip: Vector2=$Focus.position+Vector2(x*way,0)
            for y in [-10,10]:
                var tail:=tip+Vector2(-11*way,y)
                draw_line(tail,tip,Color("142f33"),8,true)
                draw_line(tail,tip,Color("fff0ab"),4,true)
