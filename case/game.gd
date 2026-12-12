extends Node2D

const Book = preload("res://case/investigation.gd")
const Stage = Book.Stage
const Clue = Book.Clue
const Site = Book.Site
const PROOF_SITES := {&"Hat": Site.HAT, &"Capsule": Site.TUBE, &"Drain": Site.DRAIN}
const ITEMS := [
    preload("res://art/slices/plate.tres"), preload("res://art/slices/strap.tres"),
    preload("res://art/slices/letter.tres"), preload("res://art/slices/print.tres")
]
const POSTAGE = preload("res://art/slices/stamp.tres")
const COMPANION = preload("res://art/slices/owl.tres")
const BENCH = preload("res://art/slices/desk.tres")
const KEY = preload("res://art/slices/key.tres")

enum Mode {FIELD, TALK, BENCH, BAG, RING, RESUME, CONFIRM, BUSY, END}

@export_range(0.15, 1.0) var hold_time := 0.32
@export_range(10, 90) var hint_delay := 40.0
@export var ending_train_seconds := 3.6

@onready var book := $Investigation
@onready var world := $World
@onready var hero := $World/Detective
@onready var hud := $HUD
@onready var text := $Dialogue
@onready var audio := $Sound
var mode := Mode.FIELD
@onready var growth := $Growth
var city: Node
var choice := 0
var _site := 0
var _holding := 0.0
var _idle := 0.0
var _tip_after := ""
var _retry_mode := Mode.RESUME


func _ready() -> void:
    get_tree().auto_accept_quit = false
    get_window().close_requested.connect(_close, CONNECT_ONE_SHOT)
    $Epilogue.hide()
    book.save_failed.connect(hud.save_warning, CONNECT_DEFERRED)
    if book.restore():
        world.reset_position(book.resume_x)
        growth.bind(book.growth,-1)
        world.apply_stage()
        _menu(Mode.END if book.stage == Stage.SOLVED else Mode.RESUME)
    else:
        _start()
    hud.save_status(book)


func _start() -> void:
    growth.active = false
    growth.hide()
    growth.get_node("Visuals").bind(self,null,-1)
    growth.get_node("Overlay/Tip").hide()
    growth.get_node("Prototype").bind(self,null,-1)
    $Epilogue.hide()
    world.reset_position(0)
    world.apply_stage()
    _say(text.opening, text.controls)
    hud.hint("제1화     공중에 뜬 배달 모자       /       3번 운송구", 3.3)


func _set_mode(next: Mode) -> void:
    mode = next
    _idle = 0
    _holding = 0
    hero.can_move = mode == Mode.FIELD
    hero.examining = mode in [Mode.RING, Mode.BAG]
    hud.clear()
    if is_instance_valid(growth):
        growth.get_node("Overlay/Tip").hide()


func _field(tip := "") -> void:
    _set_mode(Mode.FIELD)
    if not tip.is_empty():
        hud.hint(tip, 3.8)


func _say(words: String, next_tip := "") -> void:
    _set_mode(Mode.TALK)
    _tip_after = next_tip
    hud.say(words, hero.position.y < 575 or book.stage == Stage.SOLVED)


func _menu(which: Mode) -> void:
    _set_mode(which)
    if which == Mode.END:
        if FileAccess.file_exists(book.save_path + ".city") or FileAccess.file_exists(book.save_path + ".city.bak"):
            hud.panel("전차 노선도     /     이어하기", "도시 탐사 기록",
                "마지막으로 조사한 구역에서 이어갈 수 있어.\nTab으로 수첩을 펼치면 다음 실마리가 보여.",
                "E   이어하기          R   처음부터", COMPANION)
            return
        hud.panel("제1화     /     사건 해결", "공중에 뜬 배달 모자",
            "사라진 배달부의 위장 실종극을 밝혀냈어.\n그런데 열차엔 왜 같은 검열인이 찍혀 있었을까?",
            "E   중앙역으로          R   다시 시작", KEY)
    elif which == Mode.CONFIRM:
        hud.panel("제1화     /     다시 시작", "처음부터 조사할까?",
            "모든 구역의 수집품과 복원 기록이 지워져.\n다시 시작하려면 R을 한 번 더 눌러 줘.",
            "R   처음부터          Esc   돌아가기", COMPANION)
    else:
        hud.panel("기송관 우체국     /     제1화", "공중에 뜬 배달 모자",
            "마지막 조사 지점에서 이어갈 수 있어.\n증기 우표 %d장    ·    게임 경험치 %d" % [book.stamps, book.xp],
            "E   이어하기          R   처음부터", COMPANION)


func _input(event: InputEvent) -> void:
    if mode == Mode.BUSY or event.is_echo():
        return
    if mode not in [Mode.END,Mode.RESUME,Mode.CONFIRM] and growth.handle(event):
        return
    if event.is_action_released(&"inspect"):
        if mode == Mode.RING:
            _submit()
        elif mode == Mode.FIELD and _holding > 0:
            _holding = 0.0
            if _site == Site.TUBE:
                world.spin()
            hud.hint("E를 꾹 눌러 단서 고리를 열어 봐.")
        return
    if not event.is_pressed():
        return
    var e := event.is_action_pressed(&"inspect")
    var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
    var accept: bool = e or click or (event is InputEventKey and event.keycode == KEY_ENTER)
    var cancel := event.is_action_pressed(&"ui_cancel")
    var tab := event.is_action_pressed(&"satchel")
    var restart: bool = event is InputEventKey and event.physical_keycode == KEY_R
    var step := int(event.is_action_pressed(&"right")) - int(event.is_action_pressed(&"left"))
    match mode:
        Mode.TALK:
            if accept:
                if book.stage == Stage.NORMAL or book.growth.rank() >= 2:
                    audio.get_node("Tick").play()
                if not hud.advance():
                    if book.stage == Stage.SOLVED:
                        _menu(Mode.END)
                    else:
                        _field(_tip_after)
        Mode.RESUME, Mode.END:
            if restart:
                _retry_mode = mode
                _menu(Mode.CONFIRM)
            elif accept:
                if mode == Mode.END:
                    _continue_city()
                else:
                    _field(_hint())
        Mode.CONFIRM:
            if cancel:
                _menu(_retry_mode)
            elif restart:
                if book.reset_case():
                    _start()
                else:
                    hud.hint("기록을 지울 수 없어요. 저장 폴더를 확인해 주세요.")
        Mode.BAG:
            if cancel or tab:
                _field(_hint())
            elif step:
                choice = wrapi(choice + step, 0, 4)
                _bag()
            elif accept:
                if _can_read_invoice():
                    _gain(Clue.READ, text.decoded)
                else:
                    _field(_hint())
        Mode.RING:
            if cancel:
                _field()
            elif step:
                choice = wrapi(choice + step, 0, 4)
                audio.get_node("Tick").play()
                _ring()
        Mode.FIELD:
            if tab:
                if book.stage == Stage.NORMAL or book.growth.has("UI_LENS"):
                    choice = 2 if book.stage == Stage.DETAIL else 0
                    _bag()
                else:
                    if book.growth.rank() >= 2:
                        hud.hint("가방도 잠겼어. " + _hint())
            elif e:
                _inspect()
            elif cancel and (book.stage == Stage.NORMAL or book.growth.rank() >= 2):
                _holding = 0
                hud.hint(_hint())


func _process(delta: float) -> void:
    if mode != Mode.FIELD:
        return
    _idle += delta
    if _idle >= hint_delay:
        hud.hint(_hint(), 4)
        _idle = 0
    _field_prompt(delta)
    growth.field_tick(delta)


func _field_prompt(delta: float) -> void:
    var spot: Node2D = world.nearby()
    if _holding > 0:
        if not spot or PROOF_SITES.get(spot.name, 0) != _site:
            _holding = 0
        else:
            _holding += delta
            if _holding >= hold_time:
                _set_mode(Mode.RING)
                choice = 0
                _ring()
                return
    if not spot or (book.stage == Stage.CENSORED and not book.found(3)):
        hud.prompt.hide()
        return
    var anchor := spot.get_global_transform_with_canvas().origin - Vector2(0, spot.prompt_height)
    if spot == $World/Spots/Awning:
        anchor.x = hero.get_global_transform_with_canvas().origin.x + 237
    if book.stage != Stage.NORMAL and not book.growth.has("UI_GUIDE") and spot.name != &"Bench":
        hud.prompt.hide()
        return
    hud.nearby(_prompt(spot.name), anchor)


func _prompt(id: StringName) -> String:
    if book.stage == Stage.TRACE and PROOF_SITES.has(id):
        if book.solved & PROOF_SITES[id]:
            return "대조 완료"
        return "E   길게 눌러 대조"
    match id:
        &"Crate": return "Space   뛰어넘기" if book.stage == Stage.NORMAL else "Space   상자 밟기"
        &"Awning": return "" if book.found(Clue.INVOICE) else "E   송장 조사"
        &"Hat": return "E   배달 모자"
        &"Capsule": return "E   우편 캡슐"
        &"Drain":
            if book.stage == Stage.MOBILITY and not book.found(Clue.TRACK):
                return "E   틈 살피기" if hero.crouched else "S   앉기"
            return "E   배수구"
        &"Lever": return "E   압력 레버"
        &"Bench": return "E   검수 작업대"
        &"Gate": return "E   열쇠 쓰기" if book.stage == Stage.RELEASED else "E   철문"
    return ""


func _inspect() -> void:
    var spot: Node2D = world.nearby()
    if not spot:
        hud.hint(_hint())
        return
    var id := spot.name
    if book.stage == Stage.TRACE and PROOF_SITES.has(id):
        _site = PROOF_SITES[id]
        if book.solved & _site:
            hud.hint(_hint())
        else:
            _holding = 0.001
        return
    match id:
        &"Capsule":
            if book.stage == Stage.NORMAL:
                _censor()
            else:
                if book.growth.has("SYS_PRESS"):
                    world.spin()
                hud.hint(_hint())
        &"Crate":
            if book.stage == Stage.CENSORED and not book.found(Clue.PLATE):
                _gain(Clue.PLATE, text.plate)
            else:
                hud.hint(_hint())
        &"Hat":
            if book.stage == Stage.CENSORED and not book.found(Clue.STRAP):
                _gain(Clue.STRAP, text.strap)
            else:
                hud.hint(_hint())
        &"Awning":
            if book.stage == Stage.MOBILITY and not book.found(Clue.INVOICE):
                _gain(Clue.INVOICE, text.invoice)
            else:
                hud.hint(_hint())
        &"Drain":
            if book.stage == Stage.MOBILITY and not book.found(Clue.TRACK):
                if Input.is_action_pressed(&"crouch"):
                    _gain(Clue.TRACK, text.prints)
                else:
                    hud.hint(text.hints[5])
            else:
                hud.hint(_hint())
        &"Bench":
            _bench()
        &"Lever":
            if book.stage == Stage.TRACE and book.solved == 7:
                _release()
            else:
                hud.hint(_hint())
        &"Gate":
            if book.stage == Stage.RELEASED:
                _exit_gate()
            else:
                hud.hint(_hint())


func _save() -> void:
    book.save_at(hero.position.x)


func _censor() -> void:
    _set_mode(Mode.BUSY)
    hud.stamp_in()
    await get_tree().create_timer(0.2).timeout
    audio.get_node("Hit").play()
    book.stage = Stage.CENSORED
    growth.show()
    growth.bind(book.growth,-1)
    world.apply_stage()
    _save()
    await get_tree().create_timer(0.76).timeout
    _say(text.censored, "A / D   걷기          E   건드리기")


func _gain(clue: int, line: String) -> void:
    var old := [book.stamps,book.xp,book.growth.rank()]
    if not book.collect(clue):
        return
    if clue in [Clue.PLATE, Clue.STRAP] and book.found(3):
        growth.offer_desk()
        line += "\n" + text.first_desk
    _save()
    world.apply_stage(true)
    world.collect_stamp()
    growth.refresh()
    _say(line, "" if growth.near_offer() else _hint())
    hud.hint(book.growth.bonus_notice(old[0],old[1],old[2]),2.3)


func _bench() -> void:
    if book.stage == Stage.NORMAL:
        hud.hint(_hint())
    else:
        growth.open()


func lock_growth() -> void:
    _set_mode(Mode.BENCH)


func close_growth(previous: int) -> void:
    if book.stage != previous:
        match book.stage:
            Stage.MOBILITY: _say(text.mobility, _hint())
            Stage.DETAIL: _say(text.detail, _hint())
            Stage.TRACE: _say(text.tracing, _hint())
    else:
        _field(_hint())


func apply_growth() -> void:
    world.apply_stage()


func save_now() -> void:
    _save()


func next_feature() -> String:
    return book.next_feature()


func _can_read_invoice() -> bool:
    return choice == 2 and book.stage == Stage.DETAIL and not book.found(Clue.READ)


func _bag() -> void:
    _set_mode(Mode.BAG)
    if book.stage == Stage.NORMAL:
        hud.panel("기송관 우체국     /     단서 가방", "공중에 뜬 배달 모자", text.hints[0], "Tab   닫기", COMPANION)
        return
    var body: String = text.notes[choice]
    if choice == 2 and not book.found(Clue.READ):
        # A prepaid lens can expose the bag before the second field clue is found.
        body = "검열 자국 아래 글씨가 보이기 시작했어.\n송장을 펴서 화물 기록을 확인해 보자." if _can_read_invoice() else _hint()
    if not book.found(1 << choice):
        hud.panel("단서 가방", "빈 기록", "아직 발견하지 못했어.", "A / D   넘기기      B   업적      Tab   닫기", COMPANION)
        return
    hud.panel("단서 가방     /     %d  ·  4            우표 %d장    게임 경험치 %d" % [choice + 1, book.stamps, book.xp],
        text.names[choice], body, "A / D   넘기기         " + ("E   송장 판독         " if _can_read_invoice() else "") + "Tab   닫기",
        ITEMS[choice])


func _ring() -> void:
    hud.select(choice, text.names[choice], hero.get_global_transform_with_canvas().origin)


func _submit() -> void:
    var clue := 1 << choice
    var before := [book.stamps,book.xp,book.growth.rank()]
    if not book.present(_site, clue):
        _save()
        audio.get_node("Error").play()
        var targets := [$World/Spots/Hat, $World/Spots/Hat, $World/Spots/Capsule, $World/Spots/Drain]
        if book.growth.has("UI_GUIDE"):
            world.point_to(targets[choice])
        _say("부엉이|" + text.wrong[choice], _hint())
        return
    _save()
    if _site == Site.TUBE:
        world.spin()
    else:
        audio.get_node("Reward").play()
    var responses := {Site.HAT: text.hat, Site.TUBE: text.capsule, Site.DRAIN: text.drain}
    _say(responses[_site], _hint())
    if book.growth.last_badge:
        hud.hint(book.growth.bonus_notice(before[0],before[1],before[2]))


func _release() -> void:
    _set_mode(Mode.BUSY)
    book.stage = Stage.RELEASED
    _save()
    audio.get_node("Lever").play()
    world.apply_stage(true)
    var camera: Camera2D = world.camera
    var pan := create_tween()
    pan.tween_property(camera, "offset:x", world.tube.global_position.x - hero.position.x, 0.35)
    await get_tree().create_timer(0.29 if book.growth.has("ACH_PUSH") else 0.58).timeout
    world.roll_key()
    create_tween().tween_property(camera, "offset:x", 0.0, 1.13)
    await get_tree().create_timer(1.22).timeout
    audio.get_node("Reward").play()
    _say(text.release, _hint())


func _exit_gate() -> void:
    _set_mode(Mode.BUSY)
    book.stage = Stage.SOLVED
    var before := [book.stamps,book.xp,book.growth.rank()]
    book.growth.badge("ACH_CASE1")
    hud.hint(book.growth.bonus_notice(before[0],before[1],before[2]))
    _save()
    world.open_gate()
    audio.get_node("Lever").play()
    await get_tree().create_timer(0.92).timeout
    _ending()


func _ending() -> void:
    _set_mode(Mode.BUSY)
    $Epilogue.show()
    var train := $Epilogue/Freight
    var end_pos := 883.0
    train.position.x = -888
    audio.get_node("Lever").play()
    var travel := create_tween()
    travel.tween_property(train, "position:x", end_pos, ending_train_seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    await travel.finished
    _say(text.ending)


func _hint() -> String:
    if growth.near_offer():
        return "여기서 E로 첫 복원   ·   우표 %d장으로 뭘 먼저 되찾을까?" % book.stamps
    var index := 0
    if book.can_repair():
        var id: String = next_feature()
        if not id:
            return "Tab으로 단서 가방을 열어 보자."
        if book.stamps < book.growth.entry(id).cost:
            return "바닥에 떠 있는 균열을 E로 모아 봐. 검수 작업대에서 " + book.growth.entry(id).title + " 가능해."
        return "오른쪽 작업대에서 E   ·   뭘 먼저 복원할까? 다음 조사에 필요한 기능은 「" + book.growth.entry(id).title + "」"
    elif book.stage == Stage.CENSORED:
        index = 2 if book.found(Clue.PLATE) else 1
    elif book.stage == Stage.MOBILITY:
        index = 5 if book.found(Clue.INVOICE) else 4
    elif book.stage == Stage.DETAIL:
        index = 6
    elif book.stage == Stage.TRACE:
        index = 8 if book.solved == 7 else 7
    elif book.stage >= Stage.RELEASED:
        index = 9
    return text.hints[index]


func _continue_city() -> void:
    _set_mode(Mode.BUSY)
    $Epilogue.hide()
    $PixelLayer.hide()
    growth.active = false
    growth.hide()
    remove_child(growth)
    growth.queue_free()
    world.camera.enabled = false
    world.hide()
    world.process_mode = Node.PROCESS_MODE_DISABLED
    remove_child(world)
    world.queue_free()
    hud.hide()
    for sound in audio.get_children():
        if sound is AudioStreamPlayer:
            sound.stop()
    city = preload("res://city/campaign.tscn").instantiate()
    city.initial_growth = book.growth
    city.save_path = book.save_path + ".city"
    add_child(city)


func _close() -> void:
    if city:
        city.save_now()
        city.get_node("Soundscape").stop_all()
    elif book.stage != Stage.NORMAL and mode != Mode.RESUME and mode != Mode.CONFIRM:
        _save()
    # Release active streams while the mixer and scene tree are both alive.
    process_mode = Node.PROCESS_MODE_DISABLED
    for player in audio.get_children():
        if player is AudioStreamPlayer:
            player.stop()
    var deadline := Time.get_ticks_msec() + 100
    while Time.get_ticks_msec() < deadline:
        await get_tree().process_frame
    get_tree().quit()
