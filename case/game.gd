extends Node2D

signal entered_city

const Bindings := preload("res://interface/keys/bindings.gd")
const Pointer := preload("res://interface/keys/pointer.gd")

const Book = preload("res://case/investigation.gd")
const Stage = Book.Stage
const Clue = Book.Clue
const Site = Book.Site
const PROOF_SITES := {&"Hat": Site.HAT, &"Capsule": Site.TUBE, &"Drain": Site.DRAIN}
const SITE_NOTES := {Site.HAT:"hat", Site.TUBE:"tube", Site.DRAIN:"trail"}
const NOTE_PROMPTS := {Site.HAT:"N   모자 기록", Site.TUBE:"N   기송관 기록", Site.DRAIN:"N   발자국 기록"}
const ITEMS := [
    preload("res://art/slices/plate.tres"), preload("res://art/slices/strap.tres"),
    preload("res://art/slices/letter.tres"), preload("res://art/slices/print.tres")
]
const POSTAGE = preload("res://art/slices/stamp.tres")
const COMPANION = preload("res://art/slices/owl.tres")
const BENCH = preload("res://art/slices/desk.tres")
const KEY = preload("res://art/slices/key.tres")

enum Mode {FIELD, TALK, BENCH, BAG, RING, RESUME, CONFIRM, BUSY, END, WEIGH}

@export_range(0.15, 1.0) var hold_time := 0.32
@export_range(0.0, 0.4, 0.01) var compare_guard_seconds := 0.18
@export_range(10, 90) var hint_delay := 40.0
@export var ending_train_seconds := 3.6
@export var eaves_prompt_offset := Vector2(54,-192)

@onready var book := $Investigation
var world: Node
var hero: Node
var hud: Node
var text: Node
var audio: Node
var mode := Mode.FIELD
var growth: Node
var city: Node
var choice := 0
var _site := 0
var _holding := 0.0
var _pointer_ring := false
var _confirm_delay := 0.0
var _idle := 0.0
var _tip_after := ""
var _retry_mode := Mode.RESUME


func bind_journal(journal: RefCounted, stage_street := false) -> void:
    # Campaign restores its record in the child's _ready, before this host.
    $Investigation.journal = journal
    if has_node("Campaign"):
        $Campaign/Record.journal = journal
        $Campaign.stage_street = stage_street


func _ready() -> void:
    if has_node("Campaign"):
        if book.journal:
            book.restore()
        city = $Campaign
        _use_city()
        return
    world = $World
    world.wiring_spotted.connect(_save)
    world.backlog.bind(self)
    hero = $World/Detective
    hud = $HUD
    text = $Dialogue
    audio = $Sound
    growth = $Growth
    if not book.journal:
        get_tree().auto_accept_quit = false
        get_window().close_requested.connect(_close, CONNECT_ONE_SHOT)
        book.save_failed.connect(hud.save_warning, CONNECT_DEFERRED)
    $Epilogue.hide()
    hud.insight.finished.connect(_focus_line)
    hud.command.connect(_hud_command)
    hud.evidence_picked.connect(_choose_evidence)
    if book.restore():
        if book.stage == Stage.NORMAL:
            _start(true)
            return
        if book.original_street:
            book.resume_x = world.from_original_street(book.resume_x)
            if book.growth.runs.has("offer_x"):
                book.growth.runs.offer_x = world.from_original_street(book.growth.runs.offer_x)
        world.reset_position(book.resume_x)
        growth.bind(book.growth,-1)
        world.apply_stage()
        if not book.journal:
            _menu(Mode.END if book.stage == Stage.SOLVED else Mode.RESUME)
        elif book.stage == Stage.SOLVED:
            if book.journal.current.city.is_empty():
                _menu(Mode.END)
            else:
                _continue_city()
                return
        else:
            _field(_hint())
            growth.dossier.registry.point_out()
    else:
        _start()
    hud.save_status(book)


func _start(resuming := false) -> void:
    growth.active = false
    growth.hide()
    growth.get_node("Visuals").bind(self,null,-1)
    growth.get_node("Prototype").bind(self,null,-1)
    $Epilogue.hide()
    world.reset_position(book.resume_x if resuming else 0.0)
    world.apply_stage()
    if resuming:
        _field(text.controls)
        return
    _say(text.opening, text.controls, false, &"arrival")
    hud.chapter(1, "공중에 뜬 배달 모자", "3번 운송구")


func _focus_line() -> void:
    $Growth/Visuals.dialogue(true, $PixelLayer/Resolution.material)


func _set_mode(next: Mode, film := false) -> void:
    mode = next
    if mode != Mode.TALK:
        $Growth/Visuals/Discovery.cancel()
    $Growth/Visuals.dialogue(mode == Mode.TALK and not film,$PixelLayer/Resolution.material)
    _idle = 0
    _holding = 0
    _pointer_ring = false
    _confirm_delay = 0.0
    hero.can_move = mode == Mode.FIELD
    hero.examining = mode in [Mode.RING, Mode.BAG]
    hud.clear()


func _field(tip := "") -> void:
    _set_mode(Mode.FIELD)
    $FirstSteps.field_started()
    if tip in [text.controls, "A / D   걷기          E   조사"]:
        hud.lesson(tip, 3.8, true)
    elif not tip.is_empty():
        if tip == book.growth.PENCIL.rewards.backlog:
            hud.hint(tip, 5.0, false, _hint())
        else:
            hud.hint(tip, 3.8, tip != text.hints[6])


func _say(words: String, next_tip := "", deduction := false, scene := &"") -> void:
    _set_mode(Mode.TALK, deduction and book.growth.has("UI_RING"))
    _tip_after = next_tip
    hud.say(words, hero.position.y < 575 or book.stage == Stage.SOLVED, deduction, scene)


func _menu(which: Mode) -> void:
    _set_mode(which)
    if which == Mode.END:
        if not book.journal and (FileAccess.file_exists(book.save_path + ".city") or FileAccess.file_exists(book.save_path + ".city.bak")):
            hud.panel("전차 노선도     /     이어하기", "도시 탐사 기록",
                "마지막 방문 구역에서 조사를 재개한다.\nTab   사건 수첩에서 다음 목표 확인",
                "E   이어하기          R   처음부터", COMPANION)
            return
        hud.panel("1화     /     임시 기록", "공중에 뜬 배달 모자",
            "배달부 자작극으로 적어 둠   ·   완료 도장 비움\n다음 단서   ·   화물 열차의 검열인",
            "E   중앙역으로" if book.journal else "E   중앙역으로          R   다시 시작", KEY)
    elif which == Mode.CONFIRM:
        hud.panel("1화     /     다시 시작", "조사 기록 초기화",
            "모든 구역의 수집품과 복원 기록을 삭제한다.\n이 작업은 되돌릴 수 없다.",
            "R   처음부터          Esc   뒤로", COMPANION)
    else:
        hud.panel("기송관 우체국     /     1화", "공중에 뜬 배달 모자",
            "게임 Lv. %d    ·    경험치 %d\n증기 우표 %d장" % [book.growth.rank(), book.xp, book.stamps],
            "E   이어하기          R   처음부터", COMPANION)


func _hud_command(code: int) -> void:
    if not can_process() or city:
        return
    if mode == Mode.RING and code == KEY_E:
        _submit()
        return
    _input(Bindings.shortcut(code))
    if code == KEY_E and mode == Mode.FIELD and _holding > 0:
        _open_ring(true)
    if code == KEY_E and growth.active:
        growth.salvage.listen(Bindings.shortcut(code, false))


func _open_ring(separate_confirm: bool) -> void:
    _set_mode(Mode.RING)
    _pointer_ring = separate_confirm
    # A double tap on the field prompt must not submit the first slot.
    _confirm_delay = compare_guard_seconds if separate_confirm else 0.0
    choice = 0
    _ring()


func _choose_evidence(index: int) -> void:
    if mode != Mode.RING or not can_process():
        return
    _confirm_delay = 0.0
    choice = index
    audio.get_node("Tick").play()
    _ring()


func _input(event: InputEvent) -> void:
    if mode == Mode.BUSY or event.is_echo():
        return
    if mode == Mode.TALK and hud.dialogue_input(event):
        return
    if mode == Mode.WEIGH:
        if Bindings.back_click(event):
            event = Bindings.shortcut(KEY_ESCAPE)
        if event is InputEventKey and event.pressed:
            world.backlog.balance.handle_key(Bindings.code(event))
        return
    if mode not in [Mode.END,Mode.RESUME,Mode.CONFIRM] and growth.handle(event):
        return
    if Bindings.back_click(event):
        event = Bindings.shortcut(KEY_ESCAPE)
    var wheel := Pointer.wheel(event)
    if wheel and mode in [Mode.BAG,Mode.RING] and not hud.exhibit_open():
        event = Bindings.shortcut(KEY_D if wheel > 0 else KEY_A)
    if event.is_action_released(&"inspect"):
        if mode == Mode.RING and not _pointer_ring and not Input.is_action_pressed(&"inspect"):
            _submit()
        elif mode == Mode.FIELD and _holding > 0 and not Input.is_action_pressed(&"inspect"):
            _holding = 0.0
            hud.hold_progress(0)
            var spot: Node2D = world.nearby()
            if spot and PROOF_SITES.get(spot.name, 0) == _site and not (book.solved & _site):
                _open_ring(true)
        return
    if not event.is_pressed():
        return
    var e := event.is_action_pressed(&"inspect")
    var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
    if click and (mode == Mode.TALK or hud.exhibit_open()):
        # A last line can reveal a clickable direction under the same press.
        get_viewport().set_input_as_handled()
    var key: int = Bindings.code(event) if event is InputEventKey else KEY_NONE
    var accept: bool = e or (click and (mode == Mode.TALK or hud.exhibit_open())) or key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
    var cancel := event.is_action_pressed(&"ui_cancel")
    var tab := event.is_action_pressed(&"satchel")
    var restart: bool = not book.journal and key == KEY_R
    var step := int(event.is_action_pressed(&"right")) - int(event.is_action_pressed(&"left"))
    if mode in [Mode.BAG, Mode.RING] and not step:
        step = int(key in [KEY_S, KEY_DOWN]) - int(key in [KEY_W, KEY_UP])
    match mode:
        Mode.TALK:
            if accept and hud.finish_line():
                return
            if accept or (event is InputEventKey and hud.skip_read(key)):
                if book.stage == Stage.NORMAL or book.growth.rank() >= 2:
                    audio.get_node("Tick").play()
                if not hud.advance():
                    if growth.dossier.finish_dialogue():
                        return
                    if book.stage == Stage.SOLVED:
                        _menu(Mode.END)
                    else:
                        _field(_tip_after)
                        if book.journal and book.stage == Stage.NORMAL:
                            _save()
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
                    hud.hint("기록을 지울 수 없다. 저장 폴더 확인이 필요하다.")
        Mode.BAG:
            var letter := key == KEY_F
            if hud.exhibit_open():
                if accept or cancel or tab or letter:
                    if book.stage == Stage.NORMAL:
                        _field(_hint())
                    else:
                        _bag()
                return
            if letter and book.stage != Stage.NORMAL:
                hud.clear()
                hud.exhibit.archive(false,book.growth)
            elif cancel or tab:
                _field(_hint())
            elif step and book.stage != Stage.NORMAL:
                choice = wrapi(choice + step, 0, 4)
                _bag()
            elif accept:
                if _can_read_invoice():
                    if book.growth.research.proved("ink"):
                        _gain(Clue.READ, text.decoded)
                    else:
                        growth.dossier.open(_invoice_page())
                else:
                    _field(_hint())
        Mode.RING:
            if cancel:
                _field()
            elif accept and _pointer_ring and _confirm_delay <= 0.0:
                _submit()
            elif step:
                _choose_evidence(wrapi(choice + step, 0, 4))
        Mode.FIELD:
            if $FirstSteps.blocked(key):
                return
            if tab:
                if book.stage == Stage.NORMAL or book.growth.has("UI_LENS"):
                    choice = 2 if book.stage == Stage.DETAIL else 0
                    _bag()
                else:
                    if book.growth.rank() >= 2:
                        hud.hint("단서 가방 미복원    ·    " + _hint())
            elif e:
                _inspect()
            elif cancel and (book.stage == Stage.NORMAL or book.growth.rank() >= 2):
                _holding = 0
                hud.hint(_hint())


func _process(delta: float) -> void:
    if _confirm_delay > 0.0:
        _confirm_delay -= delta
    if mode != Mode.FIELD:
        return
    _idle = _idle + delta if absf(hero.velocity.x) < 1 else 0.0
    if world.reveal_left > 0:
        world.reveal_left = maxf(0.0, world.reveal_left - delta)
        if world.reveal_left == 0:
            if world.on_sill() and not book.growth.research.proved("hat"):hud.hint(tr("노라") + "    " + tr(text.discovery.get_slice("|",1)), 3.5)
        else:
            if hud.notice.visible:hud.dismiss_hint()
            hud.prompt.hide()
            growth.field_tick(delta)
            return
    elif world.on_sill() and not book.growth.research.proved("hat") and not world.saw_wiring() and not world.suggested and not hero.crouched:
        world.suggested = true
        hud.hint(tr("오토") + "    " + tr(text.sight.get_slice("|",1)), 3.4)
    elif world.suggested and hero.is_on_floor() and not world.on_sill() and not world.saw_wiring():
        # Back on the ground, the hint about the eaves is stale. Offer it again on the next climb.
        world.suggested = false
        hud.dismiss_hint(tr(text.sight.get_slice("|",1)))
    if world.looking_from_sill:
        _idle = 0.0
    if _idle >= hint_delay and $FirstSteps.enabled() and not hud.notice.visible and not hud.prompt.visible:
        hud.lesson(_hint(), 4, true)
        _idle = 0
    _field_prompt(delta)
    growth.field_tick(delta)
    if not world.looking_from_sill:
        $FirstSteps.watch(delta)


func _on_moved_crate() -> bool:
    if book.stage != Stage.MOBILITY or book.found(Clue.INVOICE) or not hero.is_on_floor():
        return false
    var hull: CollisionShape2D = $World/Spots/Crate/Box/Hull
    var top: float = hull.global_position.y - hull.shape.size.y * 0.5
    return absf(hero.global_position.y - top) < 2.0 and \
            absf(hero.global_position.x - hull.global_position.x) <= $World/Spots/Crate.reach


func _can_compare_above() -> bool:
    return world.on_sill() and book.found(Clue.PLATE) and not book.growth.research.proved("hat") \
            and not book.growth.research.work.has("hat")


func nearby_proof() -> String:
    if book.stage!=Stage.TRACE or not book.solved:
        return ""
    var spot: Node2D = world.nearby()
    if not spot or not PROOF_SITES.has(spot.name):
        return ""
    var site: int = PROOF_SITES[spot.name]
    var id: String = SITE_NOTES[site]
    return id if book.solved & site and not book.growth.research.proved(id) else ""


func _field_prompt(delta: float) -> void:
    if growth.studying() and _can_compare_above() and (world.saw_wiring() or $FirstSteps.enabled()):
        var prompt: String = "E   쇠판과 대조" if world.saw_wiring() else "S   처마 밑 살피기"
        hud.nearby(prompt,world.sight.get_global_transform_with_canvas().origin+eaves_prompt_offset)
        hud.hold_progress(0.0)
        return
    var spot: Node2D = world.nearby()
    if not spot and _on_moved_crate():
        spot = $World/Spots/Crate
    if _holding > 0:
        if not spot or PROOF_SITES.get(spot.name, 0) != _site:
            _holding = 0
        else:
            _holding += delta
            if _holding >= hold_time:
                _open_ring(false)
                return
    # 뛰어넘기와 첫 조사, 증거를 대는 중인 입력은 이동 중에도 보인다.
    if not spot or (book.stage >= Stage.MOBILITY and _holding <= 0 and not growth.studying() \
            and spot != world.backlog.get_node("Runaway")):
        hud.prompt.hide()
        return
    var anchor := spot.get_global_transform_with_canvas().origin + Vector2(spot.prompt_x, -spot.prompt_height)
    if spot == $World/Spots/Awning:
        anchor.x = hero.get_global_transform_with_canvas().origin.x + 237
    hud.nearby(_prompt(spot.name), anchor)
    hud.hold_progress(_holding / hold_time)


func _prompt(id: StringName) -> String:
    var parcel: Node2D = world.backlog.nearby(hero.global_position)
    if parcel:
        return world.backlog.prompt(parcel)
    if book.stage == Stage.NORMAL:
        if id == &"Crate":
            return "Space   뛰어넘기"
        return "E   우편 캡슐 조사" if id == &"Capsule" else ""
    if id == &"Bench" and book.found(3):
        return "E   검수 작업대    N   수사 수첩" if not book.growth.research.alley_ready() else "E   검수 작업대"
    if id == &"Crate" and hero.crouched and growth.asides.available("crate"):
        return "E   상자 뒤에 숨기"
    if book.stage == Stage.TRACE and PROOF_SITES.has(id):
        if book.solved & PROOF_SITES[id]:
            return NOTE_PROMPTS[PROOF_SITES[id]] if nearby_proof() else ""
        return "E   단서 대조"
    if book.stage == Stage.CENSORED:
        if id == &"Crate" and not book.found(Clue.PLATE):
            return "E   조사"
        if id == &"Hat" and not book.found(Clue.STRAP):
            return "E   조사"
    if book.stage == Stage.MOBILITY:
        if not book.found(Clue.INVOICE):
            if id == &"Crate":
                return "Space   차양 오르기"
            if id == &"Awning":
                return "E   송장 조사"
        if id == &"Drain" and not book.found(Clue.TRACK):
            return "E   틈 살피기" if hero.crouched else "S   앉기"
    if id == &"Lever" and book.stage == Stage.TRACE and book.solved == 7:
        return "E   압력 레버" if book.growth.research.alley_ready() else "E   수사 수첩 대조"
    if id == &"Gate" and book.stage == Stage.RELEASED:
        return "E   열쇠 쓰기"
    return ""


func _inspect() -> void:
    if _can_compare_above() and world.saw_wiring() and growth.dossier.compare_at_eaves():
        return
    var spot: Node2D = world.nearby()
    if not spot:
        hud.hint(_hint())
        return
    if spot.get_parent() == world.backlog:
        world.backlog.interact(spot)
        return
    var id := spot.name
    if book.stage == Stage.TRACE and PROOF_SITES.has(id):
        _site = PROOF_SITES[id]
        if book.solved & _site:
            var focus := nearby_proof()
            if focus:
                growth.dossier.open(focus)
            else:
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
            elif book.found(Clue.PLATE) and growth.asides.behind_box(spot):
                return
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
    book.save_at(hero.position.x, hero.facing)


func _censor() -> void:
    _set_mode(Mode.BUSY)
    var impact: float = hud.stamp_in()
    await get_tree().create_timer(impact, false).timeout
    hud.stamp_hit()
    audio.get_node("Hit").play()
    book.stage = Stage.CENSORED
    growth.show()
    growth.bind(book.growth,-1)
    world.apply_stage()
    _save()
    await get_tree().create_timer(0.76, false).timeout
    _say(text.censored, "A / D   걷기          E   조사")


func _gain(clue: int, line: String) -> void:
    var old := [book.stamps,book.xp,book.growth.rank()]
    var stage: int = book.stage
    if not book.collect(clue):
        return
    var lead = growth.dossier.registry
    if lead.tracking and lead.exists(lead.tracking):
        lead.untrack()
    if clue in [Clue.PLATE, Clue.STRAP]:
        if book.found(Clue.PLATE | Clue.STRAP):
            growth.offer_desk()
            line += "\n" + text.first_desk
        else:
            line += "\n" + text.first_stamp
    if clue in [Clue.INVOICE,Clue.TRACK] and book.found(15) and not book.growth.research.proved("strap"):
        line += "\n" + text.open_book
    elif book.stage != stage and _next_errand():
        line += "\n" + _next_errand()
    _save()
    world.apply_stage(true)
    growth.refresh()
    world.collect_stamp(clue)
    _say(line, "" if growth.near_offer() else _hint())
    growth.announce(book.growth.bonus_notice(old[0],old[1],old[2]))


func _bench() -> void:
    if book.stage == Stage.NORMAL:
        hud.hint(_hint())
    else:
        growth.use_desk()


func lock_growth() -> void:
    _set_mode(Mode.BENCH)


func close_growth(previous: int) -> void:
    if book.stage != previous:
        _say(_next_errand(), _hint())
    else:
        _field()
        if not growth._suggest_trial():hud.hint(_hint(), 3.8)


## Tools bought early move the case on at a clue instead of the workbench. The errand is told either way.
func _next_errand() -> String:
    var reading: String = text.detail_strap if not book.growth.research.proved("strap") \
            else text.detail if book.growth.has("GFX_01") else text.detail_blur
    return {Stage.MOBILITY: text.mobility, Stage.DETAIL: reading, Stage.TRACE: text.tracing}.get(book.stage, "")


func apply_growth() -> void:
    world.apply_stage()


func save_now() -> void:
    _save()


func next_feature() -> String:
    if not growth.active:
        return book.next_feature()
    if book.stage == Stage.RELEASED and book.growth.reason("GFX_02").is_empty():
        return "GFX_02"
    # The first six stamps cover both upgrades. Never recommend spending
    # the last stamps on color if it would strand a player without a jump.
    if book.stage==Stage.CENSORED and book.found(Clue.PLATE | Clue.STRAP) and not book.growth.has("GFX_01"):
        if book.growth.reason("GFX_01").is_empty() and book.stamps >= book.growth.entry("GFX_01").cost + book.growth.entry("MOV_BASE").cost:
            return "GFX_01"
    var tool: String = growth.dossier.registry.next_tool()
    return tool if tool else book.next_feature()


## The tool the field story is blocked on right now; the casebook defers to it.
func main_tool() -> String:
    return book.next_feature() if book.can_repair() else ""


func _can_read_invoice() -> bool:
    return choice == 2 and book.stage == Stage.DETAIL and not book.found(Clue.READ)


func _invoice_page() -> String:
    var dossier = growth.dossier
    var prior: Resource = dossier.registry.prerequisite(dossier.FILES.page("ink"))
    return prior.id if prior else "ink"


func return_to_book() -> void:
    _bag()


func _bag() -> void:
    _set_mode(Mode.BAG)
    if book.stage == Stage.NORMAL:
        hud.exhibit.archive(false, null)
        return
    var body: String = text.notes[choice]
    var inspect := ""
    if choice == 2 and not book.found(Clue.READ):
        # A prepaid lens can expose the bag before the second field clue is found.
        if not _can_read_invoice():
            body = tr("붉은 검열인에 덮인 찢긴 송장이다. 밑의 글씨는 아직 읽히지 않는다.") + "\n" + tr(_hint())
        elif _invoice_page()=="strap":
            body = "검열인 밑의 글씨가 뭉개졌다. 먼저 턱끈과 의뢰장의 구멍을 포개 문서 대조를 복원한다."
            inspect = "E   턱끈 대조      "
        elif not book.growth.has("GFX_01"):
            body = "돋보기로도 인주와 인쇄가 한 덩어리로 보인다. 작업대에서 실루엣 복구로 색을 되찾는다."
            inspect = "E   복원 조건      "
        else:
            body = "검열인 아래에 화물 기록이 남아 있다."
            inspect = "E   송장 판독      "
    if not book.found(1 << choice):
        hud.panel("단서 가방     /     %d / 4" % (choice + 1), "미발견", "아직 수집하지 않은 단서", "A / D   넘기기      F   의뢰장      B   업적      Tab   닫기", COMPANION)
        return
    hud.panel("단서 가방     /     %d / 4            우표 %d장    게임 경험치 %d" % [choice + 1, book.stamps, book.xp],
        text.names[choice], body, "A / D   넘기기      F   의뢰장      " + inspect + "Tab   닫기",
        ITEMS[choice])


func _ring() -> void:
    hud.select(choice, text.names[choice], hero.get_global_transform_with_canvas().origin)
    if _pointer_ring:
        hud.get_node("Screen/Ring/Instruction/Apply").caption = "대조"


func _submit() -> void:
    var clue := 1 << choice
    var before := [book.stamps,book.xp,book.growth.rank()]
    if not book.present(_site, clue):
        _save()
        audio.get_node("Error").play()
        var targets := [$World/Spots/Hat, $World/Spots/Hat, $World/Spots/Capsule, $World/Spots/Drain]
        if book.growth.has("UI_GUIDE"):
            world.point_to(targets[choice])
        _say(text.wrong[choice], _hint())
        return
    _save()
    var wired: bool = world.saw_wiring()
    if _site == Site.TUBE:
        world.spin()
    elif _site == Site.HAT:
        world.show_circuit()
        world.hat.play_once()
    var proved: bool = book.growth.research.proved(SITE_NOTES[_site])
    var responses := {Site.HAT: text.seen_hat, Site.TUBE: text.seen_capsule, Site.DRAIN: text.seen_drain} if proved else \
            {Site.HAT: text.hat_wired if wired else text.hat, Site.TUBE: text.capsule, Site.DRAIN: text.drain}
    _say(responses[_site], _hint() if proved else NOTE_PROMPTS[_site], book.solved == 7)
    if book.solved != 7:
        hud.match_piece(choice)
    if book.growth.last_badge:
        hud.hint(book.growth.bonus_notice(before[0],before[1],before[2]))


func _release() -> void:
    if not book.growth.research.alley_ready():
        growth.dossier.open()
        return
    _set_mode(Mode.BUSY)
    book.stage = Stage.RELEASED
    _save()
    await world.pull_pressure(hud.preferences and hud.preferences.values.motion != 0)
    audio.get_node("Reward").play()
    world.backlog.spill(hud.preferences and hud.preferences.values.motion != 0)
    _say(text.release + "\n" + text.mail_spill, _hint(), false, &"blank")


func _exit_gate() -> void:
    if not book.growth.research.alley_ready():
        growth.dossier.open()
        return
    _set_mode(Mode.BUSY)
    book.stage = Stage.SOLVED
    var before := [book.stamps,book.xp,book.growth.rank()]
    book.growth.badge("ACH_CASE1")
    hud.hint(book.growth.bonus_notice(before[0],before[1],before[2]))
    _save()
    world.open_gate()
    audio.get_node("Gate").play()
    await get_tree().create_timer(0.92, false).timeout
    _ending()


func _ending() -> void:
    _set_mode(Mode.BUSY)
    $Epilogue.show()
    var train := $Epilogue/Freight
    var end_pos := 883.0
    train.position.x = -888
    audio.get_node("Whistle").play()
    var travel := create_tween()
    travel.tween_property(train, "position:x", end_pos, ending_train_seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    await travel.finished
    _say(text.ending)


func _hint() -> String:
    if growth.near_offer():
        return "E   부엉이 작업대    ·    우표 %d장" % book.stamps
    var trial: String = growth.trial_goal()
    if trial:return trial
    var index := 0
    if book.can_repair():
        var id: String = next_feature()
        if not id:
            return "Tab   단서 가방"
        if id=="GFX_01" and book.stage==Stage.CENSORED:
            return growth.workbench_hint()+"    ·    색과 점프를 모두 복원할 수 있다."
        if book.stamps < book.growth.entry(id).cost:
            return "E   균열 수거    ·    %s까지 우표 %d장" % [book.growth.entry(id).title, book.growth.entry(id).cost - book.stamps]
        return growth.workbench_hint() + "    ·    다음 조사에 필요한 기능   " + book.growth.entry(id).title
    elif book.stage == Stage.CENSORED:
        index = 2 if book.found(Clue.PLATE) else 1
    elif book.stage == Stage.MOBILITY:
        index = 5 if book.found(Clue.INVOICE) else 4
    elif book.stage == Stage.DETAIL:
        if not book.growth.research.proved("ink"):
            var file: Object = growth.dossier.registry
            var ink: Resource = file.FILES.page("ink")
            if file.prerequisite(ink) or file.unmet(ink):
                return file.goal()
            return "N   수사 수첩    ·    송장 판독"
        index = 6
    elif book.stage == Stage.TRACE:
        if book.solved != 7:
            var remaining := PackedStringArray()
            for site in [Site.DRAIN, Site.TUBE, Site.HAT]:
                if not (book.solved & site):
                    remaining.append({Site.HAT:"모자", Site.TUBE:"캡슐", Site.DRAIN:"배수구"}[site])
            if not (book.solved & Site.DRAIN) and next_feature() == "ANI_01" and book.stamps >= book.growth.entry("ANI_01").cost:
                return growth.workbench_hint() + "    ·    발자국을 재려면   부드러운 걸음"
            return "대조  %d / 3     ·     %s     ·     E   단서 대조" % [3 - remaining.size(), "  /  ".join(remaining)]
        if not book.growth.research.alley_ready():
            return growth.dossier.registry.goal()
        index = 8
    elif book.stage >= Stage.RELEASED:
        index = 9
        var parcels: String = world.backlog.goal()
        if parcels:
            return text.hints[index] + "    ·    " + parcels
    return text.hints[index]


func _continue_city() -> void:
    _set_mode(Mode.BUSY)
    growth.active = false
    world.camera.enabled = false
    var rail: AudioStreamPlayer = world.through_pipe
    var passed := rail.get_playback_position() if rail.playing else 0.0
    stop_audio()
    # Only the investigation record travels on the tram. Retire the first
    # street's input, type and sound listeners before attaching the city.
    for retired: Node in [growth, world, hud, $PixelLayer, $Epilogue, $FirstSteps, text, audio]:
        remove_child(retired)
        retired.queue_free()
    world = null
    audio = null
    text = null
    city = preload("res://city/campaign.tscn").instantiate()
    city.initial_growth = book.growth
    city.get_node("Soundscape").arrival_position = passed
    city.save_path = book.save_path + ".city"
    city.get_node("Record").journal = book.journal
    add_child(city)
    _use_city()


func _use_city() -> void:
    mode = Mode.BUSY
    hero = city.hero
    hud = city.hud
    growth = city.growth
    set_process(false)
    set_process_input(false)
    entered_city.emit()


func pause_on_escape() -> bool:
    # Esc belongs to the topmost investigation view first. F10 is available
    # during timed experiments and scenes with their own cancel action.
    var current: Node = city if city else self
    if city and (city.mode == city.Mode.WINDING or city.get_node("HUD/Dispatch").visible):
        return true
    if current.mode == current.Mode.TALK and current.hud.readback.sheet.visible:
        return false
    return _field_available()


func _field_available() -> bool:
    var scene: Node = city if city else self
    if not city and mode == Mode.END:
        return true
    if scene.mode not in [scene.Mode.FIELD, scene.Mode.TALK]:
        return false
    if city and (city.survey.active or city.reconstruction.active or city.film_paused):
        return false
    return not scene.growth.panel_open()


func interrupt_input() -> void:
    var scene: Node = city if city else self
    scene.growth.get_node("Proof").restore()
    scene.growth.release_directions()
    scene.growth.dossier.release_drag()
    scene.growth.salvage.cancel_tap()
    if not city and _holding > 0:
        _holding = 0.0
        hud.hold_progress(0)


func resume_input(inspect_held: bool) -> void:
    # Keep an existing jump buffer across pause unless the menu used the jump key.
    var scene: Node = city if city else self
    scene.hero.reset_motion_input(false)
    # An E used for Continue is a new press, even if it is down on this frame.
    if not inspect_held or not Input.is_action_pressed(&"inspect"):
        scene.growth.cancel_hold()
        if not city and mode == Mode.RING and not _pointer_ring:
            _field(_hint())


func save_reason() -> String:
    var scene: Node = city if city else self
    if scene.mode != scene.Mode.FIELD or not _field_available() or _holding > 0:
        return "대화나 조사를 마치고 거리로 돌아오면 저장할 수 있다."
    if not scene.hero.is_on_floor() and not scene.hero.on_restored_pavement():
        return "발판에 내려선 뒤 저장할 수 있다."
    if scene.growth.delivery_active():
        return "배달을 마친 뒤 저장할 수 있다."
    return ""


func checkpoint(manual: Book.Slot.ManualSave = null) -> bool:
    if city:
        # Closing on the first visible frame should keep the pre-load backup
        # if the committed street and the investigation are still identical.
        var arriving: bool = manual == null and city.hero.on_restored_pavement()
        return city.record.save_game(city.street_position(true), arriving, manual)
    if book.stage == Stage.NORMAL and mode == Mode.TALK:
        # Before the first conversation is finished the opening must replay.
        return true
    return book.save_at(hero.position.x, hero.facing, manual)


func stop_audio() -> void:
    if city:
        city.music.stop_all()
    for player in find_children("*", "AudioStreamPlayer", true, false):
        player.stop()


func _close() -> void:
    if city:
        city.save_now()
    elif book.stage != Stage.NORMAL and mode != Mode.RESUME and mode != Mode.CONFIRM:
        _save()
    # Release active streams while the mixer and scene tree are both alive.
    process_mode = Node.PROCESS_MODE_DISABLED
    stop_audio()
    var deadline := Time.get_ticks_msec() + 100
    while Time.get_ticks_msec() < deadline:
        await get_tree().process_frame
    get_tree().quit()
