extends CanvasLayer
const Bindings := preload("res://interface/keys/bindings.gd")
## 세 장의 원판은 우체국 작업대에서 마지막 기능을 고친 뒤에만 들어온다.
const Plate := preload("res://city/story/negative/plate.gd")
const Model = preload("res://city/story/negative/exposure.gd")
const Log = preload("res://reconstruction/log.gd")
const Result = Model.Result
@export var introduction: String
@export var reels: Array[Resource]
@export_range(.15, 1.2, .01) var travel := .62
@export_range(.08, .5, .01) var flip := .25
@onready var _read := $Console/Print
@onready var _dial := $Console/Lens
@onready var _row := $Console/Keys
@onready var _meter := $Console/Scope
@onready var _type := $Console/Target
@onready var _pipe := $Resonance
var _owner: Node
var book := Model.new()
var _end: Callable
var plate: Plate
var _glide: Tween
var _flight: Tween
var _status: Tween
var _twist: Tween
var _note: Resource
var _filtering := false


func _ready() -> void:
    for key in _row.get_children():
        key.activated.connect(keyboard)
    hide()


## 원판을 펼치기 전 대사를 읽는 동안 다음 한 장의 그림만 준비한다.
## 소리와 입력, 장면 전환은 플레이어가 확인한 뒤에만 시작한다.
func introduce() -> String:
    $Prepare.prepare(reels[0].picture)
    _pipe.prepare_sample("spool")
    return introduction


func open(game: Node, when_done: Callable) -> void:
    _owner = game
    _end = when_done
    book.begin(game.record)
    if book.sheet == Model.COUNT:
        _release()
        return
    _owner._mode(_owner.Mode.NEGATIVE)
    show()
    _print()
    $Console.position.y = 0.0
    _glide = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
    _glide.tween_property($Console, "position:y", 0.0, travel).from(230.0)
    if _owner.hud.preferences and _owner.hud.preferences.values.motion:
        _glide.custom_step(travel)


func _print() -> void:
    _reset_plate()
    _note = reels[book.sheet]
    var scene: PackedScene = $Prepare.take(_note.picture)
    plate = scene.instantiate()
    $Screen.add_child(plate)
    $Location.write(_note.place)
    $Question.write(_note.question)
    _dial.modulate.a = 1.0
    _refresh(Result.FOUND if book.found else Result.MOVED)
    _pipe.play_sample("spool")


func _filter_noise(on: bool) -> void:
    if _filtering == on: return
    _filtering = on
    _owner.music.listen(on)


func _reset_plate() -> void:
    _filter_noise(false)
    if _status: _status.kill()
    if _flight: _flight.kill()
    $Trail.hide()
    _pipe.stop()
    _read.modulate = Color.WHITE
    if plate:
        # The next record may have more study points. Detach this canvas before
        # the deferred draw tick can read the following record's shared state.
        $Screen.remove_child(plate)
        plate.queue_free()
        plate = null


func _release() -> void:
    $Prepare.prepare()
    _reset_plate()
    if _glide: _glide.kill()
    if _twist: _twist.kill()
    hide()
    _owner = null
    var then := _end
    _end = Callable()
    if then.is_valid(): then.call()


func handle(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        keyboard(Bindings.code(event))
        return
    if event is not InputEventMouseButton or not event.pressed:
        return
    var p: Vector2 = event.position
    match event.button_index:
        MOUSE_BUTTON_WHEEL_UP: keyboard(KEY_W)
        MOUSE_BUTTON_WHEEL_DOWN: keyboard(KEY_S)
        MOUSE_BUTTON_RIGHT: keyboard(KEY_L)
        MOUSE_BUTTON_LEFT:
            for key in _row.get_children():
                if key.is_visible_in_tree() and key.get_global_rect().has_point(p):
                    return # Command handles its whole row, once.
            if book.found:
                keyboard(KEY_E)
            elif p.distance_to(_dial.global_position+_dial.pivot_offset) <= 100.0:
                keyboard(KEY_L)
            elif p.y>=708 and p.y<=814:
                keyboard(KEY_E)
            else:
                var target: int = plate.nearest(p)
                if target != -1:
                    if target == book.point:
                        keyboard(KEY_E)
                    else:
                        _after(book.select(target))


func keyboard(code: int) -> void:
    if not visible:
        return
    _after(book.key(code))


func _after(event: int) -> void:
    match event:
        Result.QUIET: return
        Result.NEXT, Result.FINISHED:
            _owner.record.mark("lens:read%d" % (book.sheet-1))
            _owner.record.save_game()
            if event == Result.FINISHED:
                _release()
            else:
                _print()
            return
        Result.FOUND:
            _owner.record.mark("lens:seen%d" % book.sheet)
            _owner.record.save_game()
            _pipe.play_sample("phase")
            _owner.music.cue(&"success")
            _carry()
        Result.TRY_AGAIN:
            _pipe.play_sample("mute")
            _bounce()
        Result.HEARD:
            _pipe.play_sample((["escapement","stop","claws"] if book.sheet == 0 else ["wire","glass","bell"])[book.point])
        Result.TURNED: _pipe.play_sample("blink")
        Result.ADJUSTED:
            if book.sense() == Log.TIME:
                _pipe.play_sample(["escapement","stop","claws"][book.time])
            elif book.sense() == Log.LENS and book.angle == 0:
                _pipe.play_sample("glass")
            else:
                _owner.music.cue(&"select")
        _: _owner.music.cue(&"select")
    _refresh(event)


func _bounce() -> void:
    if _status: _status.kill()
    _status = create_tween().set_ease(Tween.EASE_OUT)
    _status.tween_property(_read,"modulate",Color.WHITE,.37).from(Color("efa086"))


func _carry() -> void:
    var start:Vector2 = plate.at(book.point)
    var socket := $Console/Slots.get_child(book.sheet) as Control
    var end:Vector2 = socket.global_position+socket.size*.5
    var bend := (start+end)*.5+Vector2(0,-170)
    $Trail.show()
    $Trail.points = PackedVector2Array([start])
    _flight = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _flight.tween_method(func(t:float):
        $Trail.add_point(start.bezier_interpolate(bend,bend,end,t))
        if $Trail.get_point_count()>13: $Trail.remove_point(0)
    ,0.0,1.0,travel)
    _flight.tween_callback($Trail.hide)
    _flight.tween_property(socket,"modulate",Color.WHITE,.35).from(Color(1.8,1.6,1.2))


func _refresh(event: int) -> void:
    var glow := event in [Result.FOUND,Result.HEARD]
    plate.refresh(book,glow)
    _meter.read(book)
    _filter_noise(not book.found and book.sense() == Log.SOUND and book.has_aid(Model.Aid.FILTER))
    var sense: String = Log.CHANNELS[book.sense()]
    if sense != _dial.get_node("Sense").text:
        if _twist: _twist.kill()
        _twist = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
        _twist.tween_property(_dial.get_node("Bezel"),"rotation",.0,flip).from(-.37 if book.side else .37)
    _dial.get_node("Sense").write(sense)
    for i in Model.COUNT:
        var slot := $Console/Slots.get_child(i) as ColorRect
        slot.color = Color("9bfde1") if i<book.sheet or (i==book.sheet and book.found) else (
                Color("eeba6a") if i==book.sheet else Color("22212a"))
        slot.modulate=Color.WHITE
    _row.get_node("Tune").caption = _note.verbs[book.side]
    for command in _row.get_children():
        command.visible = not book.found or command.name == &"Confirm"
    _row.get_node("Confirm").caption = "계속" if book.found else "확정"
    var message: String = ""
    if book.found:
        if book.sheet + 1 < reels.size():
            $Prepare.prepare(reels[book.sheet + 1].picture)
        message = _note.solved
    elif event == Result.EXPLAIN and book.hint > 0:
        message = _note.hints[book.hint-1]
    elif event == Result.TRY_AGAIN:
        message = _note.wrong[book.point]
    elif book.sense() == Log.SOUND and not book.witnessed(book.point):
        message = _note.obscured
    elif event == Result.EXPLAIN:
        message = _note.separated if book.first_pass() else _note.latent
    elif book.witnessed(book.point):
        message = _note.observations[book.point]
    elif book.sheet == 2 and book.point == book.last():
        message = _note.obscured
    elif book.sheet == 1 and book.first_pass():
        message = _note.obscured
    else:
        message = _note.latent
    var centered: bool = book.found or event == Result.TRY_AGAIN or book.hint > 0
    _meter.visible = not centered
    _type.visible = not centered
    _type.write(_note.names[book.point])
    var place: Control = $Console/Long if centered else $Console/Short
    _read.size = place.size
    _read.position = place.position
    _read.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
    _read.write(message)
