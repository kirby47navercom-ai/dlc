extends Control
## A miniature stage in the guide. It owns no campaign, journal or currency.
## The scene markers define the approach, takeoff and landing positions.
enum Step { WALK, JUMP, INSPECT, RESTORE, MATCH, DONE }
const CATALOG := preload("res://growth/catalog.tres")
const FEATURES := ["MOV_BASE", "GFX_01", "UI_LENS"]
const CONFIRM := [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
@export var features: Array[Texture2D]
@export var exhibits: Array[Texture2D]
@export_range(0.45, 1.4, 0.05) var air_time := 0.78
@export_range(60, 140, 1) var jump_height := 107.0
@export_range(0.15, 1.0, 0.01) var hold_time := 0.32
@export_range(0.0, 0.4, 0.01) var compare_guard_seconds := 0.18
@export_range(170, 450, 5) var speed := 312.0
@export_group("연습장")
@export var headings := PackedStringArray(["상자까지 걷기", "상자 뛰어넘기", "캡슐 조사하기",
    "첫 복원 고르기", "같은 물건 찾기", "연습 끝"])
@export var tasks := PackedStringArray([
    "키보드나 패드로 오른쪽 상자까지 걷는다.",
    "오른쪽으로 이동하면서 점프한다. 상자에 걸리면 다시 뛸 수 있다.",
    "조사 키를 누르거나 떠 있는 캡슐을 클릭한다.",
    "연습용 우표로 기능 하나를 골라 복원한다.",
    "조사 키를 눌러 왼쪽 표본과 같은 물건을 고른 뒤 다시 누른다.",
    "연습에서 쓴 우표와 단서는 본편 기록에 남지 않는다."])
@export var effects := PackedStringArray([
    "점프를 되찾았다. 이제 상자에 올라설 수 있다.",
    "색이 돌아왔다. 노라의 금빛 옷이 보인다.",
    "가방을 되찾았다. 이제 단서를 확대해 볼 수 있다."])
@onready var _top: Vector2 = $Street/Crate.transform * $Street/Crate/TopLeft.position
@onready var _far_edge: float = $Street/Crate.position.x * 2.0 - _top.x
@onready var actor: Node2D = $Street/Actor
@onready var nora: AnimatedSprite2D = $Street/Actor/Nora
@onready var desk := $Street/Desk
@onready var cards := $Street/Desk/Cards.get_children()
@onready var capsule := $Street/Capsule
@onready var _initial: Vector2 = capsule.position
@onready var _base: Vector2 = $Street/Floor.position
@onready var _prefs := get_tree().get_first_node_in_group(&"player_preferences")
var step := Step.WALK
var cursor := 0
var purchased := false
var _entries: Array[Resource] = []
var _budget := 0
var _frames := {}
var _keys := {}
var _hold := KEY_NONE
var _latched := false
var _confirm_delay := 0.0
var _pressed_time := 0.0
var _airborne := false
var _vertical_speed := 0.0
var _jump_window: float
var _buffered := 0.0
var _landing := 0.0
var _age := 0.0
var _fade: Tween


func _ready() -> void:
    set_process(false)
    $Prev.pressed.connect(turn.bind(-1))
    $Next.pressed.connect(turn.bind(1))
    $Actions/Move.activated.connect(_click)
    $Actions/Act.activated.connect(_click)
    capsule.pressed.connect(_inspect)
    for i in cards.size():
        cards[i].pressed.connect(_select.bind(i))
    for id in FEATURES:
        for item in CATALOG.upgrades:
            if item.id == id:
                _entries.append(item)
                _budget = maxi(_budget, item.cost)
                break


func open(actor_scene: PackedScene) -> void:
    if _frames.is_empty():
        # Same original frames and pivot as the street. Don't load the actor
        # on title boot or run a second character's physics while paused.
        var body: Node = actor_scene.instantiate()
        _jump_window = body.jump_buffer_time
        for sprite: AnimatedSprite2D in body.get_node("Art").get_children():
            for key in sprite.sprite_frames.get_animation_names():
                _frames[key] = sprite.sprite_frames
        body.free()
    show()
    set_process(true)
    go(Step.WALK)


func close() -> void:
    release()
    if _fade:
        _fade.kill()
    nora.stop()
    set_process(false)
    hide()


func release() -> void:
    _keys.clear()
    _buffered = 0.0
    _hold = KEY_NONE
    _latched = false
    _confirm_delay = 0.0
    _pressed_time = 0
    $Hold.hide()
    if step == Step.MATCH:
        $Task.text = tasks[step]


func turn(direction: int) -> void:
    var target := step + direction
    if target >= Step.WALK and target <= Step.MATCH:
        go(target)


func go(next: Step, walking := false) -> void:
    var arrival: float = actor.position.x
    step = next
    if not walking:
        release()
    _age = 0
    _airborne = false
    _vertical_speed = 0.0
    _landing = 0.0
    $Street/Actor/Shadow.position.y = 0.0
    cursor = 0
    purchased = false
    actor.position = _base
    actor.visible = step != Step.MATCH
    nora.position.y = 0
    nora.flip_h = false
    nora.modulate = Color(0.17,0.17,0.17) if step == Step.RESTORE else Color.WHITE
    if step == Step.JUMP:
        actor.position = $Street/Takeoff.position
    elif step == Step.INSPECT:
        actor.position = $Street/Inspect.position
        if walking:
            actor.position.x = arrival
    elif step in [Step.RESTORE, Step.DONE]:
        actor.position.x += 46
    _pose(&"land" if step == Step.INSPECT and walking else &"idle")
    $Street/Crate.visible = step <= Step.INSPECT
    capsule.visible = step <= Step.INSPECT
    capsule.disabled = step != Step.INSPECT
    capsule.mouse_default_cursor_shape = CURSOR_POINTING_HAND if not capsule.disabled else CURSOR_ARROW
    $Street/Letter.hide()
    $Street/Success.visible = step == Step.DONE
    $Street/Success/Seal.scale = Vector2.ONE
    desk.visible = step in [Step.RESTORE, Step.MATCH]
    desk.get_node("Sample").visible = step == Step.MATCH
    $Footer/Wallet.visible = step == Step.RESTORE
    $Counter.text = "%02d / %02d" % [mini(step + 1, Step.DONE), Step.DONE]
    $Heading.text = headings[step]
    $Task.text = tasks[step]
    $Prev.disabled = step == Step.WALK
    $Next.disabled = step >= Step.MATCH
    $Footer/Note.text = "마우스로는 물건을 고른 뒤 ‘단서 대조’를 클릭한다." if step == Step.MATCH else "연습 중에는 진행 상황이 저장되지 않는다."
    $Footer/Note.visible = step != Step.DONE
    $Actions/Move.visible = step in [Step.WALK,Step.JUMP,Step.RESTORE,Step.MATCH]
    $Actions/Move.clickable = desk.visible
    $Actions/Act.clickable = step >= Step.INSPECT
    $Actions/Move.caption = "걸어가기" if step <= Step.JUMP else "골라 보기"
    $Actions/Act.visible = step != Step.WALK
    var verbs := ["", "점프", "조사", "복원해 보기", "단서 대조", "다시 연습"]
    $Actions/Act.assign("Space" if step == Step.JUMP else "E", verbs[step])
    if desk.visible:
        _reset_cards()
    if _fade:
        _fade.kill()
    $Task.modulate.a = 1
    if not _reduced():
        _fade = create_tween()
        _fade.tween_property($Task, "modulate:a", 1.0, 0.16).from(0.35)
        if step == Step.DONE:
            var stamp := $Street/Success/Seal
            _fade.parallel().tween_property(stamp, "scale", Vector2.ONE, 0.19).from(Vector2(1.75,1.75)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _reset_cards() -> void:
    for i in cards.size():
        var card: Button = cards[i]
        card.disabled = false
        var item: Resource = _entries[i]
        card.get_node("Icon").texture = features[i] if step == Step.RESTORE else exhibits[i]
        card.get_node("Icon").position.y = 19 if step == Step.RESTORE else 56
        card.get_node("Name").text = item.title if step == Step.RESTORE else ""
        card.get_node("Cost").text = tr("%d장") % item.cost if step == Step.RESTORE else ""
    $Footer/Wallet/Count.text = tr("연습 우표  %d장") % _budget
    _select(0)


func _select(index: int) -> void:
    if purchased or not desk.visible:
        return
    cursor = posmod(index, cards.size())
    for i in cards.size():
        cards[i].get_node("Selected").visible = i == cursor
    _confirm_delay = 0.0
    if step == Step.MATCH and _hold == KEY_NONE and not _latched:
        $Task.text = tasks[step]


func _restore() -> void:
    if purchased:
        go(Step.MATCH)
        return
    purchased = true
    _age = 0
    $Task.text = effects[cursor]
    $Actions/Move.hide()
    $Actions/Act.caption = "다음 동작"
    for card in cards:
        card.disabled = true
    $Footer/Wallet/Count.text = tr("연습 우표  %d장") % (_budget - _entries[cursor].cost)
    if cursor == 0:
        _jump()
    elif cursor == 1:
        nora.modulate = Color.WHITE
    else:
        $Street/Letter.show()


func _compare() -> void:
    release()
    if exhibits[cursor] == desk.get_node("Sample/Icon").texture:
        go(Step.DONE)
    else:
        $Task.text = "표본과 모양이 다르다. 다른 물건을 골라 다시 대조한다."


func _inspect() -> void:
    if step == Step.INSPECT:
        go(Step.RESTORE)


func _click(code: int) -> void:
    if step <= Step.JUMP:
        return
    if code in [KEY_A, KEY_D]:
        _select(cursor + (1 if code == KEY_D else -1))
    elif step == Step.MATCH:
        _compare()
    else:
        handle(code, true)


func handle(code: int, down: bool) -> void:
    if not down:
        _keys.erase(code)
        if step == Step.MATCH and _hold == code and code != KEY_NONE:
            if _pressed_time >= hold_time:
                _compare()
            else:
                release()
                _latched = true
                _confirm_delay = compare_guard_seconds
                $Task.text = "왼쪽 표본과 같은 물건을 골라 조사 키로 대조한다."
        return
    if code in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D, KEY_W, KEY_UP, KEY_S, KEY_DOWN]:
        if step <= Step.JUMP:
            _keys[code] = true
        elif desk.visible:
            _select(cursor + (1 if code in [KEY_RIGHT, KEY_D, KEY_S, KEY_DOWN] else -1))
        return
    if not code in CONFIRM:
        return
    match step:
        Step.WALK, Step.JUMP:
            if code in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
                _buffered = _jump_window
        Step.INSPECT:
            _inspect()
        Step.RESTORE:
            _restore()
        Step.MATCH:
            if _latched:
                if _confirm_delay <= 0.0:
                    _compare()
            elif _hold == KEY_NONE:
                _hold = code
                _pressed_time = 0
                $Hold.value = 0
                $Hold.show()
        Step.DONE:
            go(Step.WALK)


func _jump() -> void:
    # Keep the same apex in the miniature stage when jumping off the box.
    var rise := maxf(0.0, jump_height - (_base.y - actor.position.y))
    _vertical_speed = -4.0 * sqrt(jump_height * rise) / air_time
    _airborne = true
    _buffered = 0.0
    _landing = 0.0


func _move(direction: int, delta: float) -> void:
    var standing: float = $Street/Takeoff.position.x
    var limit: float = $Street/Inspect.position.x
    var left := _base.x - 58
    if actor.position.y > _top.y:
        if actor.position.x >= _far_edge:
            left = _far_edge
        else:
            limit = _top.x if _airborne else maxf(standing, actor.position.x)
    actor.position.x = clampf(actor.position.x + direction * speed * delta, left, limit)
    nora.flip_h = direction < 0
    if step == Step.WALK and actor.position.x >= standing:
        go(Step.JUMP, true)


func _flight(delta: float) -> void:
    var above := (step == Step.JUMP and actor.position.x >= _top.x and actor.position.x <= _far_edge
            and actor.position.y <= _top.y)
    var ground := _top.y if above else _base.y
    if not _airborne and actor.position.y >= ground:
        return
    _airborne = true
    var acceleration := 8.0 * jump_height / (air_time * air_time)
    actor.position.y += (_vertical_speed + 0.5 * acceleration * delta) * delta
    _vertical_speed += acceleration * delta
    if _vertical_speed >= 0.0 and actor.position.y >= ground:
        actor.position.y = ground
        _vertical_speed = 0.0
        _airborne = false
        _landing = 0.18
        _pose(&"land")
    else:
        var apex := 0.8 * jump_height / air_time
        _pose(&"apex" if absf(_vertical_speed) < apex else (&"up" if _vertical_speed < 0 else &"down"))
    $Street/Actor/Shadow.position.y = ground - actor.position.y


func _pose(key: StringName) -> void:
    if nora.sprite_frames != _frames[key]:
        nora.sprite_frames = _frames[key]
    if nora.animation != key or not nora.is_playing():
        nora.play(key)


func _reduced() -> bool:
    return _prefs != null and _prefs.values.motion != 0


func _process(delta: float) -> void:
    _age += delta
    if _confirm_delay > 0.0:
        _confirm_delay -= delta
    if capsule.visible:
        capsule.position.y = _initial.y + (0.0 if _reduced() else 6.0 * sin(_age * 2.5))
    if _hold != KEY_NONE:
        _pressed_time += delta
        $Hold.value = _pressed_time / hold_time
        if _pressed_time >= hold_time:
            $Task.text = "물건을 골랐으면 누르고 있던 키를 뗀다."
    var direction := int(_keys.has(KEY_RIGHT) or _keys.has(KEY_D)) - int(_keys.has(KEY_LEFT) or _keys.has(KEY_A))
    var x: float = actor.position.x
    if step <= Step.JUMP and direction:
        _move(direction, delta)
    if step == Step.JUMP and _buffered > 0.0 and not _airborne:
        _jump()
    _buffered = maxf(0.0, _buffered - delta)
    _landing = maxf(0.0, _landing - delta)
    if step == Step.JUMP or _airborne:
        _flight(delta)
        if _airborne:
            return
        if step == Step.JUMP and actor.position.x >= $Street/Landing.position.x:
            go(Step.INSPECT, true)
            return
    if _landing > 0.0 or (step == Step.INSPECT and _age < 0.18 and nora.animation == &"land"):
        return
    if step <= Step.JUMP:
        _pose(&"walk" if not is_equal_approx(x, actor.position.x) else &"idle")
    elif purchased and cursor == 2:
        _pose(&"look")
    else:
        _pose(&"idle")
