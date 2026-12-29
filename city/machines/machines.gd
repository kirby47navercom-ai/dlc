extends CanvasLayer
const Bindings := preload("res://interface/keys/bindings.gd")
const Pointer := preload("res://interface/keys/pointer.gd")
## 화살표와 현장 장치는 키보드와 같은 선택·확정 단계를 거친다.
signal finished(id: String, success: bool)
signal sound(id: StringName)

const Growth := preload("res://growth/state.gd")
const PanelMotion := preload("res://city/machines/panel_motion.gd")
const Terrace := preload("res://city/machines/terrace.gd")
const GOLD_FRACTION := 0.2
const Brass := Color(1, 0.843, 0.526)
const Mint := Color(0.48, 0.943, 0.828)
const Muted := Color(0.64, 0.768, 0.755)
const Red := Color(1, 0.586, 0.455)
const Dim := Color(0.52, 0.63, 0.62)
const INK := Color("473226")
const WARNING_INK := Color("a33829")
const BACKUP_INK := Color("835429")
const Icons := {
    "쇠판 붙인 모자": preload("res://art/slices/cap.tres"),
    "원본 호외": preload("res://art/city/paper.tres"),
    "기억 회로": preload("res://art/city/circuit.tres")
}

@export_group("계측기 등장과 손떨림")
@export_range(0.0, 0.4, 0.01, "suffix:s") var entry_time := 0.18
@export_range(0, 48, 1, "suffix:px") var entry_lift := 24.0
@export_range(0.0, 3.0, 0.1, "suffix:°") var owl_tilt := 1.6
@export_range(1.0, 6.0, 0.1, "suffix:s") var owl_period := 3.2
@export_range(0.0, 1.0, 0.1, "suffix:°") var watch_tremor := 0.8
@export_range(0.05, 0.7, 0.01, "suffix:s") var watch_settle := 0.38
@export_range(0.0, 6.0, 0.5, "suffix:px") var pointer_lift := 3.0
@export_range(0.8, 4.0, 0.1, "suffix:s") var pointer_period := 1.4

@export_group("검열 역전")
@export_range(1.5, 6.0, 0.1) var sweep_duration := 3.0
@export_range(0.5,1.0,0.025) var reflection_speed := 0.625
@export_group("장치 해법")
@export_range(0.1, 1.5, 0.01) var success_duration := 0.46
## 녹슨 분기 레버를 끝까지 내리는 데 필요한 횟수.
@export_range(1, 6, 1) var lever_pulls := 3

# A preview can bind the live mirror while the campaign is still off-tree.
var terrace: Terrace:
    get: return $Terrace

@onready var console := $Console
@onready var chase := $Console/Press/Chase
@onready var feedback := $Console/Feedback
@onready var assembly:=$Console/Assembly
@onready var plates := $Console/Reverse
@onready var strip := $Console/Board/Strip
@onready var programs := $Programs
@onready var _partner_rest: Vector2 = $Console/Partner.position
@onready var _train_rest: float = $Console/Rail/Train.position.x
@onready var _weights := [$Console/Scale/Weight0, $Console/Scale/Weight1, $Console/Scale/Weight2]
@onready var _loops := [$Console/Scale/Loop0, $Console/Scale/Loop1, $Console/Scale/Loop2]
@onready var _owl_angle: float = $Console/Partner.rotation
@onready var _minute_angle: float = $Console/Board/Watch/Long.rotation
@onready var _arrow_y: float = $Console/Lens/Pointer.position.y
@export_range(1.5,8.0,0.5) var replay_speed := 4.0
var _ring := false
var _trial := false
var _covered := false
var _seen_id := ""
var _tips := 0
var _fast := false
var _intro := PanelMotion.new()
var _motion_enabled := false
var _preferences: Node
var _age := 0.0
var _watch_age := 0.0

var assisted := false
var backups := 0
var _device := ""
var _cursor := 0
var _row: Node
## Minute of each station card, or the slug standing in each slot of the press bed.
var _places := PackedInt32Array()
var _held := -1
var _pulls := 0
var _busy := false
var _sweep := 0.0
var _golden := false
var _missed := false
var _last_gold := false
var _wing := false
var _approaching := false
var _queued := false
var _animation: Tween
var _ending: Tween


func _ready() -> void:
    _preferences = get_tree().get_first_node_in_group(&"player_preferences")
    if _preferences:
        _preferences.changed.connect(_sync_motion)
    terrace.accepted.connect(_close)
    for guide in $Console/Instructions.get_children():
        guide.activated.connect(_command)
    strip.picked.connect(_place_card)
    chase.picked.connect(_pick_slug)
    chase.pulled.connect(_command.bind(KEY_E))
    $Console/Rail/Handle.stepped.connect(_pull_lever)
    $Console/Rail/Handle.center_pressed.connect(_command.bind(KEY_E))
    $Console/Assembly/Seat/Handle.stepped.connect(_turn_core)
    $Console/Assembly/Seat/Handle.center_pressed.connect(_press_core)
    for target in [$Console/Reverse/Counter, $Console/Reverse/Gauge]:
        Pointer.bind_action(target, _command.bind(KEY_X))
    console.picked.connect(_choose)
    console.submitted.connect(_command.bind(KEY_E))
    hide()
    set_process(false)


func open_terrace(id: String, angles: PackedInt32Array) -> void:
    plates.stop(false)
    _rest_motion()
    _device = id
    _busy = false
    set_process(false)
    console.hide()
    $Scrim.hide()
    show()
    var calm: bool = _preferences and _preferences.values.motion
    terrace.open(int(id.right(1)), angles, calm)
    _intro.begin(self, 0.0 if calm else entry_time)
    _intro.reveal(terrace, Vector2.DOWN * entry_lift)


func open_device(id: String, initial: int = 0) -> void:
    terrace.hide()
    console.show()
    $Scrim.show()
    var display := ""
    match id:
        "board": display = "Board"
        "rail": display = "Rail"
        "scale": display = "Scale"
        "type2": display = "Press"
        "lens0", "lens1", "lens2": display = "Lens"
        "reverse": display = "Reverse"
        _:
            push_warning("Unknown mechanism: " + id)
            finished.emit(id, false)
            return
    if _ending:
        _ending.kill()
    plates.stop(false)
    _rest_motion()
    _device = id
    _seen_id = "seen_"+display
    var progress=get_parent().get("state")
    _ring=progress is Growth and progress.can_hear_metal()
    $Console/Scale/Tare.visible = id == "scale" and progress is Growth and \
        (progress.PENCIL.learned(progress.runs, "backlog") or (progress.research.proved("lead") and progress.research.proved("replace")))
    _trial = id == "scale" and initial < 0
    _covered = false
    $Console/Instructions/Fast.visible=progress is Growth and progress.research.proved("watch") and progress.runs.has(_seen_id)
    _fast=$Console/Instructions/Fast.visible and Input.is_action_pressed(&"sprint")
    $Console/Instructions/Fast.caption="보통 속도" if _fast else "빠르게"
    _busy = false
    _sweep = 0.0
    _golden = false
    _wing = false
    _queued = false
    for section in ["Board", "Rail", "Scale", "Press", "Lens", "Reverse"]:
        console.get_node(section).visible = display == section
    show()
    if progress is Growth:
        assembly.engage(id,progress,get_parent().get("record"),get_parent().get("_practice")==true,$Console/Reverse/Seal)
        if id=="reverse" and assembly.protected:
            backups+=1
    _load_row(id, initial)
    if assembly.fitting:
        _show_fitting()
    $Console/Partner.visible=not assembly.owl.visible
    _intro.begin(self, entry_time / (replay_speed if _fast else 1.0) if _motion_enabled else 0.0)
    _intro.reveal($Scrim)
    _intro.reveal(console, Vector2.DOWN * entry_lift)
    set_process(id == "reverse" or _motion_enabled)


func _show_fitting() -> void:
    $Console/Reverse.hide()
    $Console/Heading.text="태엽심 정렬"
    $Console/Question.text="거꾸로 끼운 8 kg 태엽심을 원래 방향으로 돌린다."
    $Console/Instructions/Adjust.show()
    $Console/Instructions/Adjust.caption="축 돌리기"
    $Console/Instructions/Accept.keys="E"
    $Console/Instructions/Accept.caption="끼우기"
    _message("청록색 표시를 위쪽 홈에 맞춘다.")


func _fit_input(key: int) -> void:
    match key:
        KEY_A,KEY_LEFT,KEY_D,KEY_RIGHT:
            assembly.rotate_core(-1 if key in [KEY_A,KEY_LEFT] else 1)
            _message("홈이 맞았다. 태엽심을 끝까지 밀어 넣는다." if assembly.turn==0 else "청록색 표시를 위쪽 홈에 맞춘다.")
            sound.emit(&"select")
        KEY_E,KEY_ENTER,KEY_KP_ENTER:
            if assembly.turn!=0:
                _message("표시가 위쪽 홈에서 벗어나 있다.",WARNING_INK)
                sound.emit(&"error")
                return
            _busy=true
            $Console/Instructions.hide()
            sound.emit(&"fit")
            _ending=create_tween()
            assembly.seat(_ending)
            _ending.tween_callback(_enable_counter)


func _enable_counter() -> void:
    var campaign=get_parent()
    if assembly.protected:
        campaign.state.runs.fitted_axis=1
        campaign.save_now()
    assembly.fitted()
    $Console/Partner.visible=not assembly.owl.visible
    $Console/Reverse.show()
    _busy=false
    _sweep=0.0
    _load_row("reverse",0)


func _load_row(id: String, initial: int) -> void:
    _row = programs.get_node(id)
    _missed = false
    _cursor = clampi(initial, 0, maxi(0, _row.options.size() - 1))
    if id == "rail":
        # The notebook has already named the track. Only the rusted lever is left.
        _cursor = _row.answer
        _pulls = 0
    $Console/Section.text = _row.section
    $Console/Heading.text = _row.heading
    $Console/Question.text = _row.question
    _finish_panel()
    $Console/Instructions.show()
    var reverse := _device == "reverse"
    $Console/Instructions/Adjust.visible = not reverse and not _trial and id != "rail"
    $Console/Instructions/Pick.visible = _arranging()
    $Console/Instructions/Pick.caption = "토막 옮기기" if _device == "type2" else "기록 고르기"
    if _arranging():
        _places = PackedInt32Array([0,1,2]) if _device == "type2" else PackedInt32Array([5,5,5,5])
        _held = -1
    $Console/Instructions/Adjust.caption = _row.adjust
    $Console/Instructions/Accept.keys = "X" if reverse else "E"
    $Console/Instructions/Accept.caption = _row.accept
    if reverse and assembly.reflecting():
        if not plates.active:
            backups = maxi(0, backups - plates.start(get_parent().get("_practice") == true))
        _wing = false
        _queued = false
        _sweep = sweep_duration * plates.begin(assembly, assisted, _dimmed())
        $Console/Instructions/Accept.caption = "도장 반사"
        _message(plates.hint())
    else:
        $Console/Instructions/Wait.caption = "도움"
        $Console/Instructions/Wait.visible = id != "rail"
        _tips = 0 if id.begins_with("lens") else 1
        _message("세 물증 가운데 하나를 렌즈에 끼운다." if id.begins_with("lens") else _row.clue)
    if _device == "type2":
        chase.seat(_row.options, _places, _motion_enabled)
    _redraw(false)
    if id=="load" and _ring:
        sound.emit(&"ingot")


func _dimmed() -> bool:
    return not _motion_enabled or (_preferences != null and _preferences.values.soft_light)


func _sync_motion() -> void:
    if not visible or _device.is_empty():
        return
    if terrace.visible:
        if _preferences and _preferences.values.motion:
            _intro.reset()
            terrace.settle()
        return
    var moving := _motion_enabled
    _finish_panel()
    if plates.active:
        plates.adjust_effects(_dimmed())
        if _dimmed():
            $Console/Reverse/Axis/Flash.hide()
            assembly.get_node("Flare").hide()
            assembly.get_node("Spare").hide()
    if moving and not _motion_enabled:
        _intro.reset()
        if _animation and _animation.is_valid():
            _animation.custom_step(1.0)
        _rest_decorations()
    # The reversing needle is a control. Its sweep cannot pause or restart.
    if not _busy:
        set_process(_device == "reverse" or _motion_enabled)


func _finish_panel() -> void:
    # 개별 장치 검수 씬에는 캠페인 진행도가 없다.
    var state = get_parent().get("state")
    _motion_enabled = (state == null or state.has("UI_GUIDE")) and (not _preferences or not _preferences.values.motion)
    var light := 1.0
    if state:
        light = 0.15
        if state.has("GFX_03"):
            light += 0.25
        if state.has("GFX_04"):
            light += 0.35
        if state.has("GFX_06"):
            light += 0.25
    var frame: TextureRect = $Console/Engine
    frame.flip_h = _row.mirror
    $Console/Shadow.flip_h = _row.mirror
    frame.material.set_shader_parameter("metal", _row.metal)
    frame.material.set_shader_parameter("plate", _row.plate)
    frame.material.set_shader_parameter("patina", 0.27 * (1.0 - light))
    frame.material.set_shader_parameter("polish", light if _motion_enabled else 0.0)
    $Console/RightTape.visible = not state or state.has("UI_GUIDE")


func pointer(event: InputEventMouseButton) -> void:
    var step := Pointer.wheel(event)
    if step and visible and not _busy and not console.holding():
        _command(KEY_A if step < 0 else KEY_D)


func _arranging() -> bool:
    return _device in ["board", "type2"]


func _place_card(card: int, minute: int) -> void:
    if not visible or _busy:
        return
    _cursor = card
    var step: int = minute - _places[card]
    _places[card] = minute
    _redraw(false)
    _slide(step)
    sound.emit(&"select")


## The first click lifts a slug, the second drops it into another slot.
func _pick_slug(slot: int) -> void:
    if not visible or _busy:
        return
    if _held >= 0 and _held != slot:
        _swap(_held, slot)
        _held = -1
    else:
        _held = -1 if _held == slot else slot
    _cursor = slot
    _preview_choice()


func _swap(a: int, b: int) -> void:
    var slug: int = _places[a]
    _places[a] = _places[b]
    _places[b] = slug


func _slide(step: int) -> void:
    if step and _motion_enabled:
        _next_animation()
        _animation.tween_property(strip, "slide", 0.0, 0.14).from(float(-step)).set_trans(Tween.TRANS_SINE)


func _arrange(key: int) -> void:
    var across := int(key in [KEY_D, KEY_RIGHT]) - int(key in [KEY_A, KEY_LEFT])
    var along := int(key in [KEY_S, KEY_DOWN]) - int(key in [KEY_W, KEY_UP])
    _held = -1
    if _device == "type2":
        var next := posmod(_cursor + across + along, 3)
        if along:
            _swap(_cursor, next)
        _cursor = next
        _preview_choice()
    elif along:
        _cursor = posmod(_cursor + along, _places.size())
        _preview_choice()
    else:
        _place_card(_cursor, posmod(_places[_cursor] + across, strip.LAST + 1))


## The stamped times are checked first, then the board, and the wet feet last.
func _misplaced() -> String:
    for card in [0, 2, 3, 1]:
        if _places[card] != _row.places[card]:
            return _row.replies[4 if card == 1 and _places[card] > _row.places[card] else card]
    return ""


func _pull_lever(direction: int) -> void:
    if direction > 0:
        _command(KEY_E)


## Rust gives way a third at a time. The last pull drops into the notch.
func _pull() -> void:
    _pulls += 1
    if _pulls >= lever_pulls:
        _submit(true)
        return
    _redraw(_motion_enabled)
    sound.emit(&"ingot")


func _turn_core(direction: int) -> void:
    if assembly.fitting:
        _command(KEY_A if direction < 0 else KEY_D)


func _press_core() -> void:
    if assembly.fitting:
        _command(KEY_E if assembly.turn == 0 else KEY_D)


func _choose(index: int) -> void:
    if _trial or _covered or not visible or _busy or index == _cursor or index >= _row.options.size():
        return
    _cursor = index
    _preview_choice()


func _preview_choice() -> void:
    _redraw(not _preferences or not _preferences.values.motion)
    sound.emit(&"select")


func handle_key(event: InputEventKey) -> void:
    if not visible or event.is_echo() or not event.pressed:
        return
    _command(Bindings.code(event))


func _command(key: int) -> void:
    if terrace.visible:
        terrace.handle(key)
        return
    if console.holding():
        console.cancel()
        if key == KEY_ESCAPE:
            return
    if visible and key==KEY_SHIFT and $Console/Instructions/Fast.visible:
        _fast=not _fast
        $Console/Instructions/Fast.caption="보통 속도" if _fast else "빠르게"
        _intro.reset()
        if _busy and _ending and _ending.is_running():
            _ending.set_speed_scale(replay_speed if _fast else 1.0)
        return
    if not visible or _busy:
        return
    if _arranging() and key in [KEY_W, KEY_UP, KEY_S, KEY_DOWN, KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT]:
        _arrange(key)
        return
    if key in [KEY_W, KEY_UP]:
        key = KEY_A
    elif key in [KEY_S, KEY_DOWN]:
        key = KEY_D
    elif key == KEY_SPACE:
        key = KEY_E
    if key == KEY_ESCAPE:
        _close(false)
        return
    if _trial or _covered:
        if key in [KEY_ENTER, KEY_E, KEY_KP_ENTER]:_submit(true)
        return
    if chase.visible and key in [KEY_E,KEY_ENTER,KEY_KP_ENTER]:
        _print()
        return
    if assembly.fitting:
        _fit_input(key)
        return
    if _device == "reverse":
        if key == KEY_T and plates.active:
            if plates.brake.press():
                plates.brake.follow($Console/Reverse/Axis/Needle.rotation,_sweep>=sweep_duration)
                sound.emit(&"select")
            return
        if key == KEY_H and plates.active:
            plates.toggle_hold(_golden)
            _message("금빛에서 바늘이 기다린다." if plates.untimed else plates.hint())
        elif key == KEY_H:
            _message("도장이 금빛으로 바뀌는 순간 X를 누른다. 일찍 누르면 백업이 하나 준다.")
        if key == KEY_X:
            plates.warmup = 0
            if _wing and not _golden:
                if _approaching:
                    _queued = true
                    $Console/Reverse/Window.text = "준비"
                else:
                    _submit(true)
                return
            if not _golden and plates.active:
                _miss_plate()
            elif not _golden and backups > 0:
                backups -= 1
                assembly.guard()
                _message("백업 사용   ·   검열 도장 무효화", BACKUP_INK)
                sound.emit(&"reveal")
                _last_gold = true
                _process(0.0)
            else:
                _submit(_golden)
        return
    if _device == "rail":
        if key in [KEY_E, KEY_ENTER, KEY_KP_ENTER]:
            _pull()
        return
    match key:
        KEY_H:
            _help()
        KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT:
            var step := -1 if key == KEY_A or key == KEY_LEFT else 1
            _cursor = wrapi(_cursor + step, 0, _row.options.size())
            _preview_choice()
        KEY_E, KEY_ENTER, KEY_KP_ENTER:
            _submit(_misplaced().is_empty() if _device == "board" else _cursor == _row.answer)


## 단서, 다시 살필 곳, 끼울 답을 차례로 알려 준다.
func _help() -> void:
    match _tips:
        0: _message(_row.clue)
        1: _message(_row.correction)
        2: _message(_row.reveal if _row.reveal else tr("‘%s’에 맞춘다.") % tr(_row.options[_row.answer]))
    _tips = (_tips + 1) % 3


func _miss_plate() -> void:
    # One blocked impression per pass, even if a button repeats over the fake.
    if plates.penalized:
        return
    var guarded := backups > 0
    plates.miss(guarded)
    if guarded:
        backups -= 1
        if not _dimmed():
            assembly.guard()
        _message("백업 사용   ·   검열 도장 무효화", BACKUP_INK)
        sound.emit(&"reveal")
    else:
        _message(plates.hint(), WARNING_INK)
        sound.emit(&"error")
    _show_beat()


func _show_beat() -> void:
    if _golden:
        plates.get_node("Beat").text = "금빛 구간"
    elif plates.active and plates.decoy:
        plates.get_node("Beat").text = "덧찍힌 자국" if plates.phase == 1 else "접힌 날개"
    elif backups:
        plates.get_node("Beat").text = "백업  %d회" % backups
    else:
        plates.get_node("Beat").text = "날개를 펼 때" if plates.active else "바늘이 중앙에 올 때"


func _message(text: String, color := INK) -> void:
    feedback.text = text
    feedback.add_theme_color_override("font_color", color)


func _submit(correct: bool) -> void:
    if not correct:
        var answer: String = _misplaced() if _device == "board" else _row.replies[_cursor] if _device == "scale" else _row.doubt
        _message(answer if answer and (_row.replies or not _missed) else _row.correction, WARNING_INK)
        _missed = true
        sound.emit(&"error")
        if _device.begins_with("lens"):
            assembly.lock_lens(int(_device.right(1)),false,success_duration)
        if _preferences and _preferences.values.motion:
            return
        if _device == "scale" and _motion_enabled:
            # Only the needle answers. The empty casing and the tongs never reach the line.
            var rest: float = 0.5 if _row.name == &"load" else 0.1
            var reach: float = [0.43, 0.5, 0.5][_cursor] if _row.name == &"load" else [0.18, 0.5, 0.24][_cursor]
            _next_animation()
            _animation.tween_property($Console/Scale/Balance, "progress", reach, 0.22).set_trans(Tween.TRANS_SINE)
            _animation.tween_property($Console/Scale/Balance, "progress", rest, 0.34).set_trans(Tween.TRANS_SINE)
        return
    if _device == "scale" and not _covered:
        if _trial:
            _covered = true
            _redraw(_motion_enabled)
            sound.emit(&"latch")
        elif _row.name == &"scale":
            _load_row("load", 0)
            if _motion_enabled:
                _next_animation()
                _animation.tween_property($Console/Scale/Balance, "progress", 0.5, 0.32).from(0.1).set_trans(Tween.TRANS_SINE)
            sound.emit(&"reveal")
        else:
            _covered = true
            _redraw(_motion_enabled)
            sound.emit(&"shell")
        return
    if _trial:
        _close(true)
        return
    _busy = true
    set_process(false)
    # Resolve a selection even if the player confirms midway through a lever change.
    if _device not in ["reverse", "scale"]:
        _redraw(false)
    _message(_row.result)
    $Console/Instructions.hide()
    if _device == "scale":
        $Console/Scale/Pan1/Value.write("납  8 kg")
        if not _motion_enabled:
            $Console/Scale/Balance.progress = 0.5
        $Console/Scale/Log.text = "화물 칸의 안쪽 폭"
    elif _device == "reverse":
        $Console/Reverse/Window.text = "반사 성공"
        $Console/Reverse/Beat.text = "검열 해제"
    sound.emit(&"fit")
    _ending = create_tween().set_speed_scale(replay_speed if _fast else 1.0)
    if plates.active:
        _reflect_plate()
    else:
        _finish_device()


## Every pull leaves a proof, even one that reads backward.
func _print() -> void:
    var words := PackedStringArray()
    for slot in [2, 1, 0]:
        words.append(_row.options[_places[slot]])
    var right: bool = _places == _row.places
    $Console/Press/Sheet/Facsimile.text = "배달부 생존,  수로로 탈출" if right else "    ".join(words)
    _held = -1
    _busy = true
    _message("따끈할 때 한 장 챙겨." if right else "한 장 찍어 본다.")
    if right:
        $Console/Instructions.hide()
    sound.emit(&"fit" if right else &"latch")
    _ending = create_tween().set_speed_scale(replay_speed if _fast else 1.0)
    if _motion_enabled:
        _ending.tween_method(chase.imprint,0.,1.,chase.print_time)
    else:
        chase.imprint(1.)
        _ending.tween_interval(chase.print_time*.65)
    _ending.tween_callback(_close.bind(true) if right else _proof)


func _proof() -> void:
    _busy = false
    chase.release()
    var backward: bool = _places == PackedInt32Array([0,1,2])
    _message(_row.replies[0 if backward else 1], WARNING_INK)
    sound.emit(&"error")


func _reflect_plate() -> void:
    var delay: float = plates.response_time
    _message(["첫 번째 인장을 풀었다.", "두 번째 인장을 풀었다.", "세 인장을 모두 풀었다."][plates.phase])
    plates.release_plate(_ending, assembly, delay)
    assembly.get_node("Flare").hide()
    if _motion_enabled:
        if plates.stuttering():
            # 세 번째 봉인이 풀릴 때 멈췄던 톱니만 남은 필름을 끝까지 돌린다.
            var wheel := $Console/Reverse/Axis/Mechanism
            var end := 1.0 if wheel.progress <= 0.5 else 0.0
            _ending.parallel().tween_property(wheel, "progress", end, delay * 0.66).set_trans(Tween.TRANS_SINE)
        var stamp := $Console/Reverse/Seal
        _ending.parallel().tween_property(stamp, "rotation", TAU, delay * 0.47)
        _ending.parallel().tween_property(stamp, "scale", Vector2.ZERO, delay * 0.47).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
        assembly.counter(_ending, delay * 0.47)
    # Both the colour front and the handoff finish within this one reply.
    _ending.parallel().tween_interval(delay)
    if plates.phase == 2:
        _ending.tween_callback(_close.bind(true))
    else:
        _ending.tween_callback(_next_plate)


func _next_plate() -> void:
    plates.advance()
    _busy = false
    _load_row("reverse", 0)
    set_process(true)


func _finish_device() -> void:
    # 타이밍은 종이에 핀이 닿는 효과음에 맞춘다. 성공 표시 대신 장치의 답이 남는다.
    var travel := success_duration * 0.35
    var settle := success_duration - travel
    if _device.begins_with("lens"):
        assembly.lock_lens(int(_device.right(1)),true,success_duration/(replay_speed if _fast else 1.0))
    if not _motion_enabled and _device != "rail":
        _ending.tween_interval(success_duration)
    elif _device == "board":
        _ending.tween_property(strip,"matched",1.0,success_duration-travel).set_trans(Tween.TRANS_SINE)
        _ending.tween_interval(travel)
    elif _device == "rail":
        $Console/Rail/Switch.lock_track()
        var delay := minf($Console/Rail/Switch.lock_time, success_duration*0.25)
        _ending.tween_interval(delay)
        travel = success_duration * 0.28
        settle = success_duration - travel - delay
        var train: TextureRect = $Console/Rail/Train
        var stop: Control = get_node("Console/Rail/Stop%d" % _cursor)
        var to_x := stop.position.x - train.size.x - 2.0
        _ending.tween_property(train,"position:x",to_x,travel).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
        _ending.tween_property(train,"position:x",to_x - 4.0,settle*0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        _ending.parallel().tween_property(stop,"modulate",Mint,settle*0.42)
        _ending.tween_interval(settle*0.58)
    elif _device == "scale":
        var beam := $Console/Scale/Balance
        _ending.tween_property(beam,"progress",0.65,travel).set_trans(Tween.TRANS_SINE)
        _ending.tween_property(beam,"progress",0.5,settle).set_trans(Tween.TRANS_SINE)
    elif _device == "reverse":
        $Console/Reverse/Axis/Focus.hide()
        _ending.tween_property($Console/Reverse/Seal, "rotation", TAU, success_duration)
        _ending.parallel().tween_property($Console/Reverse/Seal, "scale", Vector2.ZERO, success_duration)
        assembly.counter(_ending,success_duration)
    elif _device.begins_with("lens"):
        var evidence: TextureRect = get_node("Console/Lens/Socket%d/Item" % _cursor)
        var image_copy := $Console/Lens/Evidence
        image_copy.texture = evidence.texture
        var from: Vector2 = console.drop_position
        if not from.is_finite():
            from = evidence.get_global_transform_with_canvas() * (evidence.size * 0.5)
        image_copy.position = $Console/Lens.get_global_transform_with_canvas().affine_inverse() * from - image_copy.pivot_offset
        evidence.hide()
        image_copy.show()
        image_copy.scale = Vector2.ONE
        var center: Vector2 = $Console/Lens/Light.get_rect().get_center() - image_copy.pivot_offset
        _ending.tween_property(image_copy, "position", center, success_duration).set_trans(Tween.TRANS_QUAD)
        _ending.parallel().tween_property(image_copy, "scale", Vector2.ZERO, success_duration)
        _ending.parallel().tween_property($Console/Lens/Projection, "progress", 1.0, success_duration)
    _ending.tween_callback(_close.bind(true))


func _close(success: bool) -> void:
    if _ending and _ending.is_running() and not success:
        _ending.kill()
    plates.stop(success)
    var progress=get_parent().get("state")
    if terrace.visible:
        terrace.settle()
        terrace.hide()
    elif success and progress is Growth:
        progress.runs[_seen_id]=1
    var id := "scale_check" if _trial else _device
    _device = ""
    _trial = false
    _queued = false
    _busy = false
    if _animation:
        _animation.kill()
    hide()
    _rest_motion()
    set_process(false)
    finished.emit(id, success)


func _next_animation() -> void:
    if _animation:
        _animation.kill()
    _animation = create_tween()


## 현장에서 한 번 기울여 보거나, 장부를 확인한 뒤 같은 눈금에 다른 부피를 포갠다.
func _weigh(animate: bool) -> void:
    var loaded := _row.name == &"load"
    if _trial:
        _cursor = 1
    console.use_right_tray(not _trial)
    $Console/Scale.select(_cursor)
    for i in 3:
        _weights[i].visible = not _covered and (not _trial or i == 1)
        _loops[i].visible = _weights[i].visible
        _weights[i].get_node("Mass").write("8 kg" if _trial else _row.options[i])
    $Console/Scale/Hook.visible = not _covered
    $Console/Scale/Hook.position.x = _weights[_cursor].get_rect().get_center().x
    $Console/Scale/Pan0/Value.write("왼쪽" if _trial and not _covered else "추  8 kg")
    $Console/Scale/Pan1/Value.write("납덩이" if _trial or loaded else "오른쪽")
    var beam := $Console/Scale/Balance
    beam.progress = (0.65 if _covered else 1.0) if _trial else (0.5 if loaded else 0.1)
    $Console/Scale/Log.text = "납과 봉인 고리" if _trial else ("화물 칸의 안쪽 폭" if _covered else ("고리 제거 후" if loaded else "오른쪽에 올릴 물건"))
    if loaded and not _missed:
        _message(programs.get_node("scale").result)
    $Console/Scale/Evidence.visible = _covered and not _trial
    $Console/Instructions/Wait.visible = not _trial and not _covered
    $Console/Instructions/Adjust.visible = not _trial and not _covered
    if _trial:
        $Console/Heading.text = "화물 검량대"
        $Console/Question.text = "납덩이가 놓인 저울에 표준추를 올린다."
        $Console/Instructions/Accept.caption = "표준추 놓기"
        $Console/Scale/Log.text = "추  8 kg"
        _message("8 kg")
    if _covered:
        $Console/Instructions/Accept.caption = "확인"
        if not _trial: $Console/Question.text = programs.get_node("load").compare
        _message("저울이 기울었다." if _trial else _row.result)
        if animate:
            _next_animation()
            if _trial:
                _animation.tween_property(beam,"progress",0.65,0.36).from(1.0).set_trans(Tween.TRANS_SINE)
            else:
                _animation.tween_property($Console/Scale/Evidence/Outline,"position:y",0.0,0.32).from(-48.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    else:
        $Console/Scale/Evidence/Outline.position.y = 0.0


func _redraw(tween: bool) -> void:
    if _animation:
        _animation.kill()
    $Console/Partner.position = _partner_rest
    match _device:
        "board":
            strip.show_cards(_row.options, _places, _cursor)
            _watch_age = 0.0
        "rail":
            $Console/Rail.select(_cursor)
            for i in 3:
                var selected := i == _cursor
                get_node("Console/Rail/Track%d" % i).default_color = Mint if selected else Color(0.275, 0.38, 0.373)
                var mark: Label = get_node("Console/Rail/Mark%d" % i)
                mark.text = _row.options[i] + " 선로"
                mark.add_theme_color_override("font_color", Color("fff8e8") if selected else Muted)
            var stop: Panel = get_node("Console/Rail/Stop%d" % _cursor)
            var y: float = stop.get_rect().get_center().y - $Console/Rail/Train.size.y / 2.0
            # 확정 입력이 손잡이보다 빨라도 같은 홈에 걸릴 때까지 남은 동작을 이어 간다.
            if not _busy:
                $Console/Rail/Switch.strain(_pulls / float(lever_pulls), tween)
            if tween:
                _next_animation()
                _animation.tween_property($Console/Rail/Train, "position:y", y, 0.18).set_trans(Tween.TRANS_SINE)
            else:
                $Console/Rail/Train.position.y = y
        "scale":
            _weigh(tween)
        "type2":
            chase.arrange(_places, _cursor)
        "lens0", "lens1", "lens2":
            $Console/Lens/Evidence.hide()
            $Console/Lens/Light.modulate.a = 0.41
            for i in 3:
                var socket := get_node("Console/Lens/Socket%d" % i)
                var evidence: String = _row.options[i]
                socket.get_node("Name").text = evidence
                socket.get_node("Item").texture = Icons.get(evidence)
                socket.get_node("Item").show()
                if _cursor == i:
                    $Console/Lens/Pointer.position.x = socket.get_rect().get_center().x - $Console/Lens/Pointer.size.x * 0.5
                socket.modulate = Color.WHITE if _cursor == i else Dim
                socket.scale = Vector2.ONE * (1.1 if _cursor == i else 0.9)
            if tween:
                _next_animation()
                _animation.tween_property($Console/Lens/Light, "modulate:a", 0.41, 0.27).from(0.96)
        "reverse":
            $Console/Reverse/Seal.rotation = -0.2
            $Console/Reverse/Seal.scale = Vector2.ONE * 0.42
            for part in ["Window", "Tick-14", "Tick14"]:
                $Console/Reverse/Axis.get_node(part).scale.x = 1.15 if assisted else 1.0
            _last_gold = true
            _process(0.0)


func _rest_motion() -> void:
    console.cancel()
    assembly.reset()
    $Console/Partner.show()
    _intro.reset()
    strip.matched = 0.0
    strip.slide = 0.0
    $Console/Rail/Train.position.x = _train_rest
    for i in 3:
        get_node("Console/Rail/Stop%d" % i).modulate = Color.WHITE
    $Console/Scale/Balance.progress = 0.5
    chase.clear()
    $Console/Press/Roller.progress = 0.0
    $Console/Lens/Projection.progress = 0.0
    $Console/Reverse/Axis/Mechanism.progress = 0.0
    _rest_decorations()


func _rest_decorations() -> void:
    _age = 0.0
    _watch_age = 0.0
    $Console/Partner.rotation = _owl_angle
    $Console/Partner.position = _partner_rest
    $Console/Board/Watch/Long.rotation = _minute_angle
    $Console/Lens/Pointer.position.y = _arrow_y


func _process(delta: float) -> void:
    if _motion_enabled:
        _age += delta
        $Console/Partner.rotation = _owl_angle + deg_to_rad(owl_tilt) * sin(TAU * _age / owl_period)
        if _device == "board" and _watch_age < watch_settle:
            # 멎은 시계는 조절 직후에만 흔들리고 원래 단서 눈금으로 돌아온다.
            _watch_age = minf(_watch_age + delta, watch_settle)
            var phase := _watch_age / watch_settle
            var recoil := sin(phase * TAU * 2.0) * (1.0 - phase)
            $Console/Board/Watch/Long.rotation = _minute_angle + deg_to_rad(watch_tremor) * recoil
        elif _device.begins_with("lens"):
            $Console/Lens/Pointer.position.y = _arrow_y + pointer_lift * sin(TAU * _age / pointer_period)
    if _device != "reverse" or assembly.fitting:
        return
    var prior_decoy: bool = plates.active and plates.decoy
    if plates.active:
        _sweep = plates.tick(_sweep, _sweep + delta, sweep_duration)
    else:
        _sweep = fmod(_sweep + delta, sweep_duration * 2)
    # Remap each side separately so the needle enters the printed arc at
    # the exact instant its input window opens, even on a displaced plate.
    var center: float = plates.center() if plates.active else 0.5
    var offset := pingpong(_sweep, sweep_duration) - center * sweep_duration
    var elapsed := absf(offset)
    var radius := _gold_radius()
    var width := _gold_width()
    _golden = elapsed<=radius
    var edge := center if offset < 0.0 else 1.0 - center
    var distance := width * elapsed / radius if _golden else remap(elapsed, radius, edge * sweep_duration, width, edge)
    var progress := center + signf(offset) * distance
    if plates.active:
        plates.mark_false(progress, width)
    var broken: bool = plates.stuttering()
    if _motion_enabled:
        $Console/Reverse/Axis/Mechanism.progress = (0.5 if plates.lost else roundf(progress * 2.0) * 0.5) if broken else progress
    $Console/Reverse/Axis/Needle.rotation = (progress-.5)*deg_to_rad(144)
    if plates.active:
        plates.brake.follow($Console/Reverse/Axis/Needle.rotation,_sweep >= sweep_duration)
    _approaching = offset<0.0 if _sweep<sweep_duration else offset>0.0
    var prev_wing := _wing
    _wing = assembly.reflecting() and elapsed<=radius+assembly.early_flap
    assembly.signal_impact(offset, radius, _golden, broken, _dimmed())
    var focus: Line2D = $Console/Reverse/Axis/Focus
    focus.visible = _wing
    if _wing:
        focus.scale = Vector2.ONE if _dimmed() else Vector2.ONE * lerpf(.54,1.16,smoothstep(0.0,radius+assembly.early_flap,elapsed))
    if _last_gold == _golden and prev_wing == _wing and prior_decoy == (plates.active and plates.decoy):
        return
    _last_gold = _golden
    $Console/Reverse/Axis/Flash.visible = _golden and not _dimmed()
    $Console/Reverse/Window.text = "X    반사" if _golden or _wing else "대기"
    $Console/Reverse/Window.add_theme_color_override("font_color", Brass if _golden or _wing else Muted)
    _show_beat()
    if _golden and assembly.reflecting():
        _message("지금 X를 눌러 도장을 받아친다.")
    elif prev_wing and not _wing:
        if plates.penalized:
            _message(plates.hint())
        elif plates.warmup > 0:
            plates.warmup -= 1
            _message("이번 박자는 보기만 한다. 금빛에서 X.")
        else:
            _miss_plate()
    elif plates.active and (prior_decoy != plates.decoy or _wing):
        _message(plates.hint())
    if _queued and _golden:
        _queued = false
        _submit(true)


func _gold_width() -> float:
    return GOLD_FRACTION*.5*(1.15 if assisted else 1.0)


func _gold_radius() -> float:
    if not plates.active:
        return sweep_duration * _gold_width()
    return 0.5 * plates.span(2.0 * sweep_duration * _gold_width() / reflection_speed, sweep_duration, assembly.early_flap)
