extends "res://city/field.gd"
const Bindings := preload("res://interface/keys/bindings.gd")
const Pointer := preload("res://interface/keys/pointer.gd")
const RESTORED_KEYS := {KEY_M:"UI_MAP", KEY_C:"ECO_CALL", KEY_Q:"SYS_THERM", KEY_R:"SYS_ECHO", KEY_X:"SYS_REVERT"}

const BENCH := preload("res://art/slices/desk.tres")
const ORDER := [[], ["rail","board"], ["scale"], ["prism0","prism1","prism2","Vault"],
        ["type2","type1","type0"], ["switch0","switch1","switch2","switch3","Archive"],
        ["lens0","lens1","lens2","reverse"]]
@export_group("도시 화면")
@export var book_scene: PackedScene
@export var machines_scene: PackedScene
@export var last_proof_scene: PackedScene
@export var winding_scene: PackedScene
var winding: CanvasLayer
@export var credits_scene: PackedScene
var last_proof: CanvasLayer:
    get:
        if not last_proof:
            last_proof = last_proof_scene.instantiate()
            last_proof.hide()
            add_child(last_proof)
        return last_proof
var notebook: CanvasLayer:
    get:
        if not notebook:
            notebook = book_scene.instantiate()
            notebook.hide()
            add_child(notebook)
            notebook.route_mounted.connect($PixelLayer.refresh_backdrops)
            notebook.notes_opened.connect($Growth.check_album)
            notebook.closed.connect(_leave_book)
            notebook.freight_requested.connect(_take_cart)
            notebook.badges_requested.connect(_open_badges)
            notebook.reference_requested.connect(_hud_command)
            notebook.sound.connect($Soundscape.cue)
        return notebook
var machines: CanvasLayer:
    get:
        if not machines:
            machines = machines_scene.instantiate()
            machines.hide()
            add_child(machines)
            machines.finished.connect(_finish_machine)
            machines.terrace.turned.connect(_preview_mirror)
            machines.sound.connect($Soundscape.cue)
        return machines
@export_group("심문 및 수집 완료")
@export var ask_question: String
@export var station_question: String
@export var repeat_question: String
@export var recall_ask: String
@export var recall_first: String
@export_multiline var complete_lines: String
var _after: Callable
## Progress is stored before these scenes play. The mark stays until the street
## returns, so leaving the game early keeps the scene for the next visit.
enum Untold {SOLVED = 1, RESTORED, ARRIVAL}
## Seconds without a confirm key before that key may close the credits.
@export_range(0.0, 3.0, 0.1) var credits_quiet := 1.2
## Where the speaker stands from Nora after the final reversal and at the archive.
@export_range(120.0, 600.0, 10.0) var finale_distance := 260.0
## 7화 심부름 길에 마르코가 승강기 앞에서 기다리는 자리.
@export_range(8300.0, 9900.0, 10.0) var lift_witness := 8800.0
@export var archive_place := Vector2(-320, 78)
var _credits_tap := 0.0
var _dawn_pending := false
var _case_receipt := ""
var _daybreak: Tween
var _choice := 0
var _proof := 0
var _credits: Tween
var stage_street := false
var _boarding := false
var _arriving: Node2D
var _retired: Node2D
var _depart_frame := -1


## Detach the old colliders immediately. Destroy the off-tree nodes after
## the destination has drawn. Keep at most one outgoing district.
func _remove_street() -> void:
    $Block.remove_child(street)
    if _retired:
        _retired.free()
    else:
        get_tree().process_frame.connect(_release_street)
    _retired = street
    _depart_frame = Engine.get_process_frames()


func _release_street() -> void:
    if Engine.get_process_frames() == _depart_frame:
        return
    get_tree().process_frame.disconnect(_release_street)
    _retired.queue_free()
    _retired = null


func _exit_tree() -> void:
    if _arriving:
        _arriving.free()
        _arriving = null
    if _retired:
        get_tree().process_frame.disconnect(_release_street)
        _retired.free()
        _retired = null


func _ready() -> void:
    $HUD/Dispatch.sent.connect(_order_sent)
    $HUD/Dispatch.cue.connect(music.cue)
    hud.command.connect(_hud_command)
    $HUD/ClimbNote.requested.connect(_hud_command)
    hud.question_picked.connect(_pick_question)
    hud.line_started.connect(_story_sound)
    hud.evidence_picked.connect(_pick_proof)
    hud.insight.finished.connect(_focus_line)
    if hud.preferences:
        hud.preferences.changed.connect(_light_preference)
        hud.preferences.changed.connect(_motion_preference)
    record.save_path = save_path
    if initial_growth:
        record.growth = initial_growth
    if not record.journal:
        record.save_failed.connect(hud.save_warning, CONNECT_DEFERRED)
    record.restore()
    state = record.growth
    hero.stepped.connect(_foot.bind("Step"))
    hero.jumped.connect(_foot.bind("Jump"))
    if not stage_street:
        enter_street()


## During a live reload the desktop keeps this branch paused until its
## residents and scenery can enter on their own frame.
func enter_street() -> void:
    if record.has("6:won") and not record.has("square"):
        travel(1 if record.zone == 1 else 6)
    else:
        travel(record.zone, false, false, false, record.resume_at)
        if record.level == 7 and state.runs.get("epilogue_pending",false):
            _restore_lens()
    stage_street = false
    hud.save_status(record)


## While boarding, changing streets or riding the wire, a walk can be held
## through the stop. Other busy scenes (testimony, etc.) still own input.
func changing_district() -> bool:
    return _boarding or _hooking or _arriving != null


func travel(index: int, via_lift := false, on_foot := false, freight := false, place: Dictionary = {}) -> void:
    if _arriving:
        return
    if index < 0 or index > mini(record.level, 6):
        hud.hint("노선 폐쇄    ·    " + goal(), 4.2)
        return
    if index == 6 and not state.has("SYS_REVERT"):
        _field()
        hud.hint(_need("SYS_REVERT"))
        return
    _mode(Mode.BUSY)
    _dawn_pending = false
    _clear_light_cues()
    var first_entry := street == null
    if street:
        music.cue(&"travel")
        # Mount at the first safe point after input and physics. Waiting
        # for the render counter to advance costs another frame at low FPS.
        _arriving = districts[index].instantiate()
        while true:
            await get_tree().process_frame
            if not _arriving or not is_inside_tree():
                return
            if can_process():
                break
        _remove_street()
    _last_goal = ""
    _wind_told = false
    _old_wind = false
    var previous := zone
    zone = index
    record.zone = index
    chapter = story.get_child(index)
    street = _arriving if _arriving else districts[index].instantiate()
    _arriving = null
    $Block.add_child(street)
    points = street.get_node("Points")
    _spots.clear()
    for spot in points.get_children():
        if spot.name != &"Hook":
            _spots.append(spot)
    errand = street.get_node_or_null("Errand")
    if errand:
        _spots.append_array(errand.enter(self))
    roofs = street.get_node("Upper")
    $Detective/Follow.limit_top = roundi(roofs.get_node("SkyLimit").position.y)
    # 좌우 충돌벽 바깥의 보도 폭은 같다. 구역을 갈 때마다 새 거리에서 계산한다.
    $Detective/Follow.limit_right = roundi(street.get_node("Street/East").position.x
            + street.get_node("Street/West").position.x)
    _film_sites.clear()
    for site in get_tree().get_nodes_in_group(&"film_site"):
        if street.is_ancestor_of(site):
            _film_sites.append(site)
    _traces.clear()
    projection=null
    impressions=null
    for site in get_tree().get_nodes_in_group(&"evidence_replay"):
        if street.is_ancestor_of(site):
            projection=site
            projection.stop()
            impressions=site.get_node_or_null("../Impressions")
            if impressions:
                impressions.clear()
            break
    for detail in get_tree().get_nodes_in_group(&"street_evidence"):
        if street.is_ancestor_of(detail):
            _traces.append(detail)
    _clockwork.clear()
    for device in get_tree().get_nodes_in_group(&"street_clockwork"):
        if street.is_ancestor_of(device):
            _clockwork.append(device)
    thermal = false
    echo_left = 0
    pixel = false
    angles = [0, 0, 0]
    _wire_used = false
    hero.wind = 0
    $Echo.hide()
    hero.velocity = Vector2.ZERO
    hero.position = street.get_node("Spawn").position
    var resuming: bool = not place.is_empty() and place.zone == index and _allows_street_resume() \
            and _clear_sidewalk(place.x)
    if resuming:
        hero.position = Vector2(place.x, street.get_node("Street/Ground").position.y)
        hero.facing = place.facing
        hero.align_art()
    elif freight and street.has_node("FreightArrival"):
        hero.position = street.get_node("FreightArrival").position
    elif via_lift:
        hero.position = points.get_node("Lift").position - Vector2(112, 0)
        if not (state.has("ACH_TRAIN") and state.settings.skip):
            points.get_node("Lift/Icon").play_once(0.7, false, true)
    elif on_foot and (index < record.level or has("visited")):
        # 처음에는 거리 입구로, 걸어서 되돌아올 땐 출발지 표지판 옆으로 돌아온다.
        for sign in points.get_children():
            if sign.destination == previous and sign.has_node("Arrival"):
                hero.position = sign.get_node("Arrival").global_position
                break
    elif index == 0 and record.has("square") and story.carrying_otto(record):
        # Give the injured owl and the repair bench a clear sight line.
        # A chosen entry sign or an exact saved position still takes priority.
        hero.position = points.get_node("Desk/SpringApproach").global_position
        hero.facing = 1.0
        hero.align_art()
    if index==3 and state.runs.get("untold",0)==Untold.SOLVED:
        hero.position = points.get_node("Vault/Visitor").global_position
        _stage_clara()
    elif index==3 and _all("prism",3) and not has("won"):
        _stage_clara()
    $Detective/Follow.reset_smoothing()
    $Detective/Follow.force_update_scroll()
    owl.position = hero.position + Vector2(-126, -182)
    growth.bind(state,zone)
    if index==1 and growth.asides._passing_line()=="pass_station":
        # 의회 탑과 인쇄소를 오가는 길은 승강기와 인쇄소 방면 사이뿐이다.
        points.get_node("NPC").position.x = lift_witness
    horizon.arrive(zone, street, record.has("6:won") or record.level == 7, record.has("square") or record.level == 7)
    if zone == 0 and record.level == 7 and record.returned_count() == 5:
        horizon.cloud_over(false)
    horizon.reduce(hud.preferences and hud.preferences.values.motion, hud.preferences and hud.preferences.values.soft_light)
    hero.arrive(resuming)
    growth.dossier.registry.point_out()
    apply_growth(not first_entry)
    # The desktop handles its own reveal on load. Do not layer a bright
    # arrival flash under it, especially when the player reduced motion.
    if not stage_street and not (state.has("ACH_TRAIN") and state.settings.skip):
        _shine_in(Color(1,0.96,0.81,0.73))
    if record.has("6:won") and not record.has("square"):
        if index == 6:
            _ending()
        elif index == 1:
            _say(story.arrival + "\n" + story.square, _leave_square, null, false, &"square")
    elif state.runs.has("unread_case"):
        growth.read_testimony(int(state.runs.unread_case)-1)
    elif state.runs.has("untold"):
        _say([chapter.solved, chapter.restored, _arrival_lines()][int(state.runs.untold)-1])
    elif mark("visited") and (record.level == index or (index == 0 and record.level == 1)):
        state.runs.untold = Untold.ARRIVAL
        _say(_arrival_lines())
        hud.chapter(index + 1, chapter.case_title(state.research), chapter.region)
    else:
        var line := goal()
        # A tracked lead already names its district; naming the street twice crowds the line.
        _field(line if line.begins_with(chapter.region) or growth.dossier.registry.tracked_district() >= 0 else chapter.region + "     ·     " + line)
    if first_entry or resuming:
        record.save_game(place if resuming else {}, first_entry)
    else:
        record.queue_checkpoint()


func _arrival_lines() -> String:
    if zone == 1 and record.level == 1 and not state.research.proved("weight"):
        return chapter.intro + "\n" + story.weigh_first
    if zone == 0:
        if story.carrying_otto(record):
            return story.quiet_bench
        if record.has("5:asked"):
            return story.understood
    return chapter.intro


func _hud_command(code: int) -> void:
    if not can_process():
        return
    if code == KEY_P and growth.compare_city(true):
        return
    _input(Bindings.shortcut(code))
    if code == KEY_E:
        growth.salvage.listen(Bindings.shortcut(code, false))


func _pick_question(index: int) -> void:
    if mode == Mode.ASK and can_process():
        _choice = index
        _hud_command(KEY_E)


func _pick_proof(index: int) -> void:
    if mode == Mode.PROOF and can_process():
        _proof = index
        _show_proof()
        music.cue(&"select")


func _input(event: InputEvent) -> void:
    if film_focus.subject:
        film_focus.handle(event)
        return
    if event.is_pressed() and not event.is_echo():
        film_focus.interrupt_pan()
    if mode == Mode.BUSY or event.is_echo():
        return
    if $HUD/Dispatch.visible:
        if event is InputEventKey and event.pressed:
            get_viewport().set_input_as_handled()
            $HUD/Dispatch.key(Bindings.code(event))
        return
    if mode == Mode.TALK and hud.dialogue_input(event):
        return
    if reconstruction.replaying and (Bindings.back_click(event) or event is InputEventKey and event.pressed and (
            event.physical_keycode==KEY_ESCAPE or event.keycode==KEY_ESCAPE)):
        var back := _after
        _after = Callable()
        if back.is_valid():back.call()
        return
    if mode == Mode.WINDING:
        if event is InputEventKey and event.pressed and Bindings.code(event) in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
            winding.turn()
        return
    if mode == Mode.NEGATIVE:
        last_proof.handle(event)
        return
    if survey.handle(event):
        return
    if reconstruction.active and mode not in [Mode.TALK,Mode.PROOF]:
        reconstruction.handle(event)
        return
    if film_paused and event is InputEventMouseButton and event.pressed:
        if Bindings.back_click(event):
            _review_input(KEY_ESCAPE)
            return
        var direction := Pointer.wheel(event)
        if direction:
            _review_input(KEY_D if direction > 0 else KEY_A)
            return
    if event is InputEventKey and event.pressed and _review_input(Bindings.code(event)):
        return
    if growth.handle(event) or not event.is_pressed():
        return
    if Bindings.back_click(event):
        event = Bindings.shortcut(KEY_ESCAPE)
    var wheel := Pointer.wheel(event)
    if wheel and mode in [Mode.BOOK,Mode.ASK,Mode.PROOF]:
        event = Bindings.shortcut(KEY_D if wheel > 0 else KEY_A)
    if event is InputEventMouseButton and mode == Mode.MACHINE:
        machines.pointer(event)
        return
    var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
    if not event is InputEventKey and not (mode == Mode.TALK and click):
        return
    if click:
        get_viewport().set_input_as_handled()
    var key: int = KEY_E if click else Bindings.code(event)
    var ok := key in [KEY_E, KEY_ENTER, KEY_KP_ENTER] or (key == KEY_SPACE and mode != Mode.FIELD)
    match mode:
        Mode.TALK:
            if ok and hud.finish_line():
                return
            if ok or hud.skip_read(key):
                if hud.insight.visible:
                    hud.insight.finish()
                    return
                if ok and hud._scene == &"tower" and story.dispatch_after > 0 and \
                        hud._line_number == chapter.solved.count("\n") + 1 + story.dispatch_after and \
                        (state.has("SYS_THERM") or state.has("SYS_ECHO")):
                    hud.talk.hide()
                    $HUD/Dispatch.open(state.has("SYS_THERM"), state.has("SYS_ECHO"),
                            not hud.preferences or not hud.preferences.values.motion)
                    return
                music.cue(&"select")
                if hud.advance():
                    duet.advance()
                else:
                    var done := _after
                    _after = Callable()
                    if done.is_valid():
                        done.call()
                    else:
                        _field(goal())
        Mode.ASK:
            if key == KEY_ESCAPE:
                _field()
            elif key in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT, KEY_W, KEY_S, KEY_UP, KEY_DOWN]:
                var step := 1 if key in [KEY_D, KEY_RIGHT, KEY_S, KEY_DOWN] else -1
                _choice = posmod(_choice + step, 3 if _has_interview() else 2)
                _ask()
            elif ok:
                if _choice == 2 and _has_interview():
                    var tag := _interview_tag()
                    if tag == "challenged":
                        start_challenge()
                        return
                    if mark(tag):
                        record.save_game()
                        _visuals()
                    var scene := &"receipt" if zone == 0 else &""
                    _say(chapter.interview_return if tag == "interview_return" else chapter.interview, Callable(), null, false, scene)
                elif _choice == 0 and zone == 5 and not has("asked"):
                    _proof = 0
                    _request_proof()
                elif _choice == 0:
                    if mark("asked"):
                        record.save_game()
                        _visuals()
                    _say(chapter.ask)
                else:
                    _say(chapter.after if record.level == 7 else chapter.talk)
        Mode.PROOF:
            if key == KEY_ESCAPE:
                if reconstruction.active:
                    reconstruction.resume_channels()
                else:
                    _ask()
            elif key in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT, KEY_W, KEY_S, KEY_UP, KEY_DOWN]:
                var step := 1 if key in [KEY_D, KEY_RIGHT, KEY_S, KEY_DOWN] else -1
                _proof = posmod(_proof + step, _proof_items().size())
                music.cue(&"select")
                _show_proof()
            elif ok:
                _submit_proof()
        Mode.BOOK:
            notebook.handle_key(event)
        Mode.REPAIR:
            if key == KEY_C:
                growth.open()
            elif key == KEY_ESCAPE:
                _field()
            elif ok:
                _repair()
        Mode.MACHINE:
            machines.handle_key(event)
        Mode.ERRAND:
            errand.board.handle_key(key)
        Mode.CREDITS:
            # Keys still tapping through the last conversation must not close the credits.
            var now := _credits.get_total_elapsed_time()
            if key == KEY_ESCAPE or (ok and now - _credits_tap > credits_quiet):
                _finish_roll()
            elif ok:
                _credits_tap = now
        Mode.FIELD:
            if RESTORED_KEYS.has(key) and not state.has(RESTORED_KEYS[key]):
                hud.explain(_need(RESTORED_KEYS[key]))
            elif key in [KEY_TAB, KEY_M]:
                _mode(Mode.BOOK)
                notebook.tracked=growth.dossier.registry.tracked_district()
                notebook.open(key == KEY_M, story, record, _book_goal(), challenge_open())
            elif ok:
                _interact()
            elif key == KEY_Q and state.has("SYS_THERM"):
                growth.tried("SYS_THERM")
                thermal = not thermal
                thermal_remaining = 8.0
                echo_left = 0
                $Echo.hide()
                if is_instance_valid(projection):
                    projection.stop()
                _visuals()
                if thermal:
                    growth.get_node("Scout").glint()
                music.cue(&"reveal")
                if thermal and state.has("ACH_FORGE"):
                    hud.hint("열감 투시    ·    Q   해제", 1.5)
            elif key == KEY_R and state.has("SYS_ECHO"):
                growth.tried("SYS_ECHO")
                thermal = false
                _replay()
                growth.get_node("Scout").glint()
                growth.get_node("PrintLine").reprint()
                if zone in [1, 2] and not has("echo"):
                    _rare("echo")
            elif key == KEY_T and state.can_switch_layers(zone):
                if state.echo_decks() and roofs.hold_support(hero):
                    $HUD/ClimbNote.clear()
                elif not roofs.echo_deck:
                    $HUD/ClimbNote.before_switch(self)
                pixel = not pixel
                _visuals(hero)
                music.cue(&"reveal")
            elif key == KEY_F and not (record.level < 7 and record.has("6:won")) and (Input.is_action_pressed("up") or not _hook()) and hero.ask_otto():
                music.cue(&"travel")
            elif key == KEY_F and state.has("MOV_WIRE"):
                _wire()
            elif key == KEY_T:
                hud.explain("이곳에서는 전환할 수 없다." if state.has("ACH_DEEP") else "아직 사용할 수 없는 기능이다.")
            elif key == KEY_V:
                hud.explain("주변에 사용할 대상이 없다." if state.has("SYS_INTER") else "아직 사용할 수 없는 기능이다.")
            elif key == KEY_G:
                hud.explain("주변에 사용할 대상이 없다." if state.relay_open() else "아직 사용할 수 없는 기능이다.")
            elif key in [KEY_F, KEY_P] or (key == KEY_L and state.research.negatives.entries.is_empty()):
                hud.explain("아직 사용할 수 없는 기능이다.")
            elif key == KEY_X and state.has("SYS_REVERT"):
                var spot := _nearest()
                if spot and spot.name == &"chest":
                    growth.tried("SYS_REVERT")
                    _rare("chest")
                else:
                    hud.hint("검열 상자 앞에서 X   봉인 해제")
            elif key == KEY_BACKSPACE and not growth.dossier.registry.tracking.is_empty():
                growth.dossier.registry.untrack()
                hud.hint(goal(), 4, true)
                hud.explain("단서 추적을 해제했다.")


func _open_badges() -> void:
    if mode == Mode.BOOK and not growth.workshop_open():
        growth.open(true)


func return_to_book() -> void:
    _mode(Mode.BOOK)
    notebook.tracked = growth.dossier.registry.tracked_district()
    if state.runs.erase("try_UI_BOARD"):
        notebook.open(false, story, record, _book_goal(), challenge_open(), true)
    else:
        notebook.resume(_book_goal(), challenge_open())


func _take_cart(destination: int) -> void:
    # 화물 적재대는 승객 전차와 노선도만 공유한다. 전차를 기다릴 필요가 없다.
    if mode!=Mode.BOOK:
        return
    if not record.freight(destination):
        _field(goal())
        return
    await travel(destination,false,false,true)
    if is_inside_tree() and mode == Mode.FIELD:
        hud.hint(chapter.region+"    ·    화물 적재대",1.75)


func _leave_book(destination: int) -> void:
    if destination >= 0:
        if not state.has("UI_MAP"):
            _field(_need("UI_MAP"))
        elif state.tram_wait() > 0:
            _field("다음 전차까지 %d초" % state.tram_wait())
        elif destination == 6 and not state.has("SYS_REVERT"):
            _field(_need("SYS_REVERT"))
        else:
            var departure := zone
            state.runs.train_cd = 4.0
            await travel(destination)
            if is_inside_tree() and (departure == 1 or destination == 1):
                growth.asides.boarded()
    else:
        _field()


func _focus_line() -> void:
    $Growth/Visuals.dialogue(true, $PixelLayer/Resolution.material)
    if _dawn_pending:
        _dawn()


func _say(lines: String, next := Callable(), track: Node2D = null, deduction := false, scene := &"") -> void:
    # The same flag is present when resuming this scene after an interruption.
    if zone == 5 and state.runs.get("untold",0) == Untold.SOLVED and lines == chapter.solved:
        scene = &"family"
        next = _finish_archive
    _mode(Mode.TALK, deduction and state.has("UI_RING"), scene == &"family")
    _after = next
    if track and state.has("SYS_OWL") and state.motion_stage() == 4 and state.owl_moving():
        duet.start(track, owl_distance)
    if track:
        scene = StringName(track.name.to_lower())
    hud.say(lines, hero.position.y < 575, deduction, scene)


func _proof_items() -> PackedStringArray:
    return chapter.challenge_names if challenge_open() else story.proof_names


func start_challenge() -> void:
    _proof = 0
    _request_proof()


func _request_proof() -> void:
    _mode(Mode.PROOF)
    if challenge_open():
        _stronger_proof()
        hud.compare_statement(chapter)
    else:
        hud.exhibit.choose(story.proof_question, state)
    _show_proof()


## 증인의 말을 더 곧장 깨는 물증을 이미 밝혔다면 마지막 칸에 올린다.
func _stronger_proof() -> void:
    var page: String = chapter.stronger_page
    if page.is_empty() or chapter.challenge_pages[-1] == page or not state.research.proved(page):
        return
    chapter.challenge_pages[-1] = page
    chapter.challenge_names[-1] = chapter.stronger_name
    chapter.challenge_notes[-1] = chapter.stronger_note
    chapter.challenge_wrong[-1] = ""


func _show_proof() -> void:
    hud.present_evidence(_proof, _proof_items()[_proof])


func _submit_proof() -> void:
    var local := challenge_open()
    var objection: String = chapter.challenge_wrong[_proof] if local else story.proof_wrong[_proof]
    if not objection.is_empty():
        _say(objection, _request_proof)
        return
    if local:
        if mark("challenged"):
            record.save_game()
            if not reconstruction.active:
                _visuals()
            music.cue(&"success")
        var answer: String = chapter.stronger_answer if chapter.challenge_pages[_proof] == chapter.stronger_page else chapter.challenge_answer
        _say(answer, reconstruction.resume_channels if reconstruction.active else Callable())
        return
    # Only the original chapter flag is needed. An older save with the answer remains valid.
    var first := mark("asked")
    record.save_game()
    _visuals()
    _say(chapter.ask, Callable(), null, first, &"match")
    if first and not hud.insight.visible:
        music.cue(&"success")


func _second_visit() -> void:
    if mark("greeted"):
        record.save_game()
    _ask()


func _ask() -> void:
    _mode(Mode.ASK)
    var questions := [station_question if zone == 1 else ask_question, repeat_question]
    if has("asked"):
        questions[0] = recall_ask
        if record.level < 7:
            questions[1] = recall_first
    elif zone == 5:
        questions[0] = story.proof_prompt
    if challenge_open():
        questions.append(chapter.challenge_label)
    elif _has_interview():
        questions.append(chapter.interview_return_label if _interview_tag() == "interview_return" else chapter.interview_label)
    _choice = clampi(_choice, 0, questions.size()-1)
    for i in questions.size():
        questions[i] = ("[color=#9c2e1b][b]›   " + questions[i] + "[/b][/color]") if _choice == i else ("     " + questions[i])
    var text := ("\n" if questions.size()==3 else "\n\n").join(questions)
    hud.panel(chapter.region + "     /     심문", chapter.speaker, text,
            "A / D   질문 바꾸기       E   묻기       Esc   닫기", hud.FACES[chapter.speaker][0], questions.size())


func _ride_lift(spot: Node2D) -> void:
    _mode(Mode.BUSY)
    var gate := spot.get_node("Icon")
    _boarding = true
    var opening: float = gate.reopen()
    music.cue(&"fit")
    await get_tree().create_timer(opening + 0.045, false).timeout
    _boarding = false
    if is_instance_valid(spot) and points == spot.get_parent() and mode == Mode.BUSY:
        travel(spot.destination, true)


func _interact() -> void:
    var clipping: Node2D = roofs.nearby(hero)
    if clipping:
        $Growth/PrintLine.take("roof/"+clipping.id,clipping.global_position)
        state.research.records[clipping.id] = true
        music.wake()
        if growth.dossier.registry.tracking==clipping.id:
            growth.dossier.registry.untrack()
        music.cue(&"reveal")
        _visuals()
        record.save_game()
        reconstruction.prepare_clipping(clipping.id)
        _say(clipping.dialogue)
        return
    var site := film_site()
    if site:
        film_focus.inspect(site)
        return
    var spot := _nearest()
    if not spot:
        hud.hint(goal(), 4)
        return
    var id := String(spot.name)
    if errand and errand.owns(spot):
        errand.interact(spot)
        return
    if spot.destination >= 0:
        if (id == "Lift" or (id == "Drain" and zone == 0)) and record.level < 6:
            hud.hint("지름길 폐쇄    ·    수로 복구 필요")
        elif id == "Lift" and not (state.has("ACH_TRAIN") and state.settings.skip):
            _ride_lift(spot)
        else:
            travel(spot.destination, id == "Lift", true)
        return
    if id == "reverse" and record.level == 7:
        growth.overclock()
        return
    if id == "reverse" and has("won"):
        replay_stamp()
        return
    if id in ["a","b"] and zone == 3 and not state.has("SYS_THERM"):
        hud.hint(_need("SYS_THERM"))
        return
    if not has(id) and _needs(id) != "":
        hud.hint(_needs(id) + "    ·    " + spot.caption)
        return
    match id:
        "NPC":
            var thanks: String = growth.take_thanks(zone) if has("won" if zone == 3 else "npc") else ""
            if not has("npc"):
                var encounter: String = chapter.talk
                if chapter.repeat_greeting:
                    encounter = encounter.rsplit("\n",true,1)[0]
                _reward("npc", encounter)
            elif thanks:
                save_now()
                _say(thanks, _resume_visit)
            elif record.recipient_at(zone) > 0:
                var recipient: int = record.recipient_at(zone)
                if zone == 0 and not has("after"):
                    _say(chapter.after, _give_copy.bind(recipient))
                else:
                    _give_copy(recipient)
            elif errand and (errand.offers() or errand.reports()):
                errand.talk()
            elif record.level == 7 and not has("after"):
                _say(chapter.after, _file_return.bind(0))
            elif state.has("SYS_INTER"):
                _choice = 2 if has("asked") and _new_interview() else 0
                if chapter.repeat_greeting and not has("asked") and not has("greeted"):
                    _say(chapter.talk.rsplit("\n",true,1)[-1], _second_visit)
                else:
                    _ask()
            else:
                hud.hint(_need("SYS_INTER"),4.0)
        "a", "b":
            $Growth/PrintLine.take(id,spot.get_node("Icon").global_position)
            if id=="a" and zone in [2,6] and state.can_hear_metal():
                music.cue(&"shell" if zone==2 else &"ingot")
                growth.get_node("Footfall").examine(points.get_node("a"))
            var revisit := _revisit(id)
            if revisit:
                _say(story.collectible(record, zone, revisit))
            else:
                var lines: String = chapter.clues[int(id == "b")]
                if story.carrying_otto(record):
                    lines = story.without_otto(lines)
                if lines:
                    _reward(id, lines)
        "Desk":
            _bench()
        "heat", "diary":
            _rare(id)
        "delivery":
            if record.has("1:asked"):
                _rare(id)
            else:
                hud.hint("선행 조사    ·    중앙역 역장 심문")
        "safe":
            if record.has("1:echo") and record.has("2:echo"):
                _rare(id)
            else:
                hud.hint("금고 번호    ·    중앙역과 주조소에서 R로 잔상 재생")
        "chest":
            hud.hint("X   검열 역전" if state.has("SYS_REVERT") else _need("SYS_REVERT"))
        "Seat":
            if record.level == 7:
                var resting: String = story.bench
                if record.returned_count() < story.copies.size():
                    resting = resting.rsplit("\n",true,1)[0]
                _say(resting, _finish_bench if record.waiting_at_bench() else Callable(), duet.get_node("Bench"))
            else:
                _say(_arrival_lines())
        "Sky":
            var sky_lines: String = chapter.after if has("won") else story.collectible(record, zone, "echo")
            _say(story.without_otto(sky_lines) if story.carrying_otto(record) else sky_lines)
        _:
            _operate(id)


func _give_copy(person: int) -> void:
    var lines: String = story.copies[person-1] + "\n" + story.get_child(person).after
    if record.returned_count() == story.copies.size()-1:
        lines += "\n" + story.delivered
    _say(lines, _file_return.bind(person), null, false, &"exchange")
    $ReturnPacket.offer(hero, points.get_node("NPC"), person, hud.preferences and hud.preferences.values.motion)


## 끝까지 들었을 때만 기록한다. 우체국장이 된 토비의 인사와 편지는 별도 후일담이다.
func _file_return(person: int) -> void:
    record.mark("%d:after" % person)
    if zone == 0:
        mark("after")
        if record.returned_count() == 5:
            horizon.cloud_over(_animated_sky())
    _visuals()
    _field(goal())
    save_now()


func _finish_bench() -> void:
    record.mark("last_bench")
    _field(goal())
    save_now()


func _reward(id: String, lines: String) -> void:
    var before := [state.stamps,state.xp,state.rank()]
    var first := mark(id)
    if first:
        growth.refresh()
        apply_growth()
    if first and id == "won" and zone != 6:
        state.runs.untold = Untold.SOLVED
        if zone in [1, 2, 4]:
            _bring_witness(Vector2(finale_distance, 0))
    record.save_game()
    if id == "won" and zone == 6:
        _ending(first)
    else:
        # 호외가 화면을 덮는 동안에는 업적 알림을 미룬다.
        var printed: bool = zone == 4 and id == "won"
        var shot := &"press" if printed else &""
        _say(lines, _finish_paper if printed else Callable(), null, first and id == "won", shot)
    if first:
        music.wake()
        if id in ["a","b"]:
            $Growth/Visuals.discovery(points.get_node(id + "/Icon"))
        if id != "won" or not hud.insight.visible:
            music.cue(&"success")
        var receipt: String = state.bonus_notice(before[0],before[1],before[2])
        if zone in [4,5,6] and id == "won":
            _case_receipt = receipt
        else:
            growth.announce(receipt)


func _finish_paper() -> void:
    _field(goal())
    _show_case_receipt(4)


func _finish_archive() -> void:
    _field(goal())
    _show_case_receipt(5)


## The journal already contains the reward. On a mid-scene reload only
## remind the player of the badge, without replaying or guessing the payout.
func _show_case_receipt(district: int) -> void:
    var line := _case_receipt
    _case_receipt = ""
    var badge: String = state.STORY_BADGES[district]
    if line.is_empty() and state.has(badge):
        line = "업적 달성  " + state.entry(badge).title
    if not line.is_empty():
        growth.announce(line, goal())


func _rare(id: String) -> void:
    var before := [state.stamps,state.xp,state.rank()]
    if not mark(id):
        return
    var lines: String = story.collectible(record, zone, id)
    record.save_game()
    apply_growth()
    growth.refresh()
    var spot := points.get_node_or_null(NodePath(id))
    var origin := spot.get_node_or_null("Icon") if spot else null
    if origin and id!="echo":
        $Growth/PrintLine.take(id,origin.global_position)
    $Growth/Visuals.discovery(origin if origin else (spot if spot else hero))
    music.cue(&"secret")
    if _full and not story.carrying_otto(record):
        lines += "\n" + complete_lines
    _say(lines)
    growth.announce("수집 %d / 15    " % record.count_rare() + state.bonus_notice(before[0],before[1],before[2]))


func _ready_for_case() -> bool:
    return has("npc") and has("a") and has("b") and (zone == 1 or has("asked"))


func _operate(id: String) -> void:
    # The canal terminals keep moving the bridges after the case is closed.
    if (has("won") and not id.begins_with("switch")) or not _ready_for_case():
        if id == "scale" and not has("won") and (not has("a") or not has("b")) \
                and not state.research.proved("replace") and growth.asides.available("scale_check",true):
            _mode(Mode.MACHINE)
            machines.open_device("scale", -1)
            return
        hud.hint(goal(), 4)
        return
    if id == "Vault" and _all("prism", 3):
        if not state.research.proved("wall"):
            hud.hint("문틀은 보이지만 손이 벽에 막힌다    ·    N   그림자가 없는 벽", 4)
            return
        if mark("room"):
            record.save_game(street_position())
            _refresh_films()
        var desk = growth.dossier
        if desk.develop_here("cups"):
            return
        if not state.research.proved("cups") and not desk.registry.exists("cups"):
            var slip: Resource = desk.FILES.page("cups")
            hud.hint(desk.registry.field_route(slip),4.0)
            desk.registry.focus(slip)
            return
    if growth.dossier.gate(id):
        return
    var missing := _main_feature()
    if missing and (zone != 3 or id == "Vault") and zone in [1,2,3,4]:
        hud.hint(_need(missing),4.3)
        return
    if id == "scale" and not thermal:
        hud.hint("Q   열감 투시로 뜨거운 추 확인")
        return
    if id.begins_with("switch"):
        var number := id.right(1).to_int()
        if not _all("switch", number):
            hud.hint(goal())
            return
        pixel = not pixel if has(id) else number % 2 == 0
        if pixel == (number % 2 == 0):
            mark(id)
        record.save_game()
        music.cue(&"reveal")
        points.get_node("Archive/Icon").play_once(1.24)
        _visuals(points.get_node(id + "/Light"))
        hud.hint("도트    ·    다리 복원" if pixel else "선화    ·    통로 개방")
    elif id == "Archive" and _all("switch", 4) and not pixel:
        _bring_witness(archive_place)
        _reward("won", chapter.solved)
    elif id.begins_with("prism"):
        if not has(id):
            _mode(Mode.MACHINE)
            machines.open_terrace(id, angles)
        else:
            hud.hint(goal())
    elif id == "Vault" and _all("prism", 3):
        _stage_clara()
        _reward("won", chapter.solved)
    elif id == _next_device() and id not in ["Vault", "Archive"]:
        _mode(Mode.MACHINE)
        machines.assisted = state.linked("SYS")
        machines.backups = state.backups()
        machines.open_device(id)
    else:
        hud.hint(goal())


func _resume_visit() -> void:
    _field()
    _interact()


func _stage_clara() -> void:
    var visitor: Node2D = points.get_node("Vault/Attendant")
    _bring_witness(visitor.global_position-hero.global_position)


func terrace_tip() -> String:
    if not _all("prism",3):
        return _toward(_next_device()) + "열쇠 탁본과 테라스 거울 대조"
    if not has("room") and not state.research.proved("cups"):
        return _toward("Vault") + "화단 벽   ·   E   문 너머 조사"
    return _toward("Vault") + "화단 벽   ·   E   클라라와 두 자리 확인"


func _preview_mirror(index: int, step: int) -> void:
    var calm: bool = hud.preferences and hud.preferences.values.motion
    points.get_node("prism%d/Icon" % index).align_to(step,false,calm)
    music.cue(&"select")


func _finish_mirror(id: String, commit: bool) -> void:
    var slot := int(id.right(1))
    if not commit:
        var calm: bool = hud.preferences and hud.preferences.values.motion
        points.get_node(id + "/Icon").align_to(angles[slot],false,calm)
        _field()
        return
    angles[slot] = machines.terrace.choice
    state.runs[id] = angles[slot]
    # Only the three beams together test the hypothesis. Previous saves may
    # already have individually latched bases. Leave those latched.
    var focused := angles == MirrorMarks.angles()
    if focused:
        for i in 3:
            mark("prism%d" % i)
    record.save_game()
    _visuals()
    if focused:
        music.cue(&"success")
        _stage_clara()
        _field("빛이 모여 화단 벽에 문이 드러났다. 클라라 곁으로 돌아간다.")
        film_focus.reveal(points.get_node("Vault/Icon"))
    elif _untouched_mirror().is_empty():
        _field("빛이 흩어진다. 탁본과 세 거울의 방향을 다시 대조한다.")
    else:
        _field(_toward(_untouched_mirror()) + "다음 거울의 받침과 탁본 대조")


func _untouched_mirror() -> String:
    for i in 3:
        var id := "prism%d" % i
        if not has(id) and not state.runs.has(id):
            return id
    return ""


func _next_device() -> String:
    if zone == 3 and not _all("prism",3):
        var untouched := _untouched_mirror()
        if untouched: return untouched
        var expected := MirrorMarks.angles()
        for i in 3:
            if angles[i] != expected[i]:
                return "prism%d" % i
    for id in ORDER[zone]:
        if not has(id):
            return id
    return ""


func _finish_machine(id: String, success: bool) -> void:
    if id == "scale_check":
        _field()
        if success:
            if hud.motion.enabled:points.get_node("scale/Icon").play_once(0.56)
            growth.asides.test_balance()
        return
    if id.begins_with("prism"):
        _finish_mirror(id, success)
        return
    if _practice:
        _practice = false
        _field("검열 역전 성공" if success else goal())
        return
    if success:
        mark(id)
        if id == "type2":
            # The three words now share one bed. Older saves finish whatever slug was left.
            for i in 3:
                mark("type%d" % i)
                street.get_node("Decor/press%d" % (11 + i)).play_once()
        elif id.begins_with("lens") or id == "reverse":
            # 렌즈가 맞물릴 때만 끈다. 다시 맞추는 중이거나 취소했다면 Q를 유지한다.
            thermal = false
            thermal_remaining = 0.0
            points.get_node(id + "/Icon").play_once(1.4)
        if _next_device().is_empty():
            _reward("won", chapter.solved)
            return
        record.save_game()
        _visuals()
    _field(goal())


func lock_growth() -> void:
    _mode(Mode.WORKSHOP)


func _foot(id: String) -> void:
    if state and state.rank() >= 3:
        get_node(id).play()


func _need(id: String) -> String:
    var target: Resource = state.entry(id)
    if state.rank() < target.level:
        return "%s   ·   게임 Lv. %d 필요    /    균열과 제보로 경험치 획득" % [target.title,target.level]
    if state.stamps < target.cost:
        var supply: Node2D=growth.supply_for(id)
        if supply and state.has("UI_GUIDE"):
            return growth.supply_hint(id,supply)
        return "균열 수거   ·   %s까지 우표 %d장" % [target.title,target.cost-state.stamps]
    return "%s   ·   %s 복원    우표 %d장" % [growth.workbench_hint(),target.title,target.cost]


## Arrow toward a clue spot that is still off to one side.
func _toward(id: String) -> String:
    return _heading(points.get_node_or_null(id))


func _heading(spot: Node2D) -> String:
    if spot == null or absf(spot.global_position.x - hero.global_position.x) < 160.0:
        return ""
    return ("A" if hero.global_position.x > spot.global_position.x else "D") + "   "


func _main_feature() -> String:
    var gates := [[], ["SYS_INTER"], ["MOV_DASH","SYS_THERM"], ["SYS_ECHO"], ["MOV_WIRE"], [], ["SYS_REVERT"], []]
    for id in gates[record.level]:
        if not state.has(id):
            return id
    if record.level == 6 and record.has("square") and not state.has("SYS_OWL"):
        var prior: String = state.last_tool()
        return prior if prior else "SYS_OWL"
    return ""


func main_tool() -> String:
    return _main_feature()


func next_feature() -> String:
    var main := _main_feature()
    if main or not growth.active:
        return main
    return growth.dossier.registry.next_tool()


func apply_growth(arriving := false) -> void:
    points.get_node("a").caption = chapter.clue_name(0, state.research)
    points.get_node("b").caption = chapter.clue_name(1, state.research)
    if mode == Mode.WINDING:
        music.visit(-1)
    else:
        var by_rail: bool = zone == 1 and state.has("ACH_CASE1")
        music.visit(zone if by_rail or state.rank() >= 5 or state.has("ECO_TOWN") else -1,
                state.rank() >= 9 or state.has("ECO_TOWN"), arriving)
    _visuals()


func save_now() -> void:
    # Automatic pickups and repairs keep a stationary sidewalk position.
    record.save_game(street_position())


func close_growth(previous: int) -> void:
    if previous < 7 and record.level == 7:
        _restore_lens()
    elif state.runs.erase("try_UI_BOARD"):
        _mode(Mode.BOOK)
        notebook.tracked = growth.dossier.registry.tracked_district()
        notebook.open(false, story, record, _book_goal(), challenge_open(), true)
    else:
        _field()
        if not growth._suggest_trial():hud.hint(goal(), 4, true)


func replay_stamp() -> void:
    if not state.has("ACH_FINAL"):
        return
    _practice = true
    _mode(Mode.MACHINE)
    machines.assisted = state.linked("SYS")
    machines.backups = state.backups()
    machines.open_device("reverse")


func _bench() -> void:
    if zone == record.level and zone < 6 and record.can_repair():
        _mode(Mode.REPAIR)
        hud.panel("사건 기록     /     %d화" % (zone+1),chapter.case_title(state.research),
            "사건을 보고하면 다음 노선이 열린다.\n보고 비용 무료    ·    보유 우표 %d장" % state.stamps,
            "E   무료 보고      C   기능 복원      Esc   취소",BENCH)
    else:
        growth.use_desk()


func _repair() -> void:
    if not record.repair():
        _field(goal())
        return
    state.runs.untold = Untold.RESTORED
    record.save_game()
    _visuals()
    music.cue(&"restore")
    _shine_in()
    _say(chapter.restored)
    hud.hint("새 노선 개방    ·    %s" % story.get_child(record.level).region)


func _story_sound(scene: StringName, number: int) -> void:
    if scene == &"square":
        hud.upper_dialogue = true
    if scene == &"family":
        music.read_names(number <= story.archive_lines)
    elif scene == &"tower":
        var at: int = number - chapter.solved.count("\n") - 1
        hud.upper_dialogue = at >= story.spring_line + 1
        if at == 1 and horizon.cover < 1.0:
            # Even a quick reader sees the true sky before Werner refers to it.
            _cancel_sky()
            horizon.drop(false)
        if at == story.spring_line and story.spring_line > 0:
            music.cue(&"shell")
        if at == story.finale.count("\n") + 1:
            # Otto finishes his own sentence before the spring runs down.
            _wound_down = true
            if _animated_sky():film_focus.hold_otto()
            _cancel_sky()
            _daybreak = horizon.open_sky(_animated_sky())
    elif scene == &"square" and number == story.arrival.count("\n") + 1 + story.clara_line:
        _cancel_sky()
        _daybreak = horizon.open_sky(_animated_sky(), street.get_node("Square/Guest3"))


## The speaker stands within view instead of answering from the far end of the street.
func _bring_witness(offset: Vector2) -> void:
    var npc: Node2D = points.get_node("NPC")
    npc.position = hero.position + offset - npc.get_node("Icon").position * Vector2(1, 0)


func _order_sent() -> void:
    hud.talk.show()
    if hud.advance():
        duet.advance()


func _ending(deduction := false) -> void:
    _wound_down = false
    _bring_witness(Vector2(finale_distance, 0))
    music.cue(&"finale")
    _say(chapter.solved + "\n" + story.finale, func(): travel(1), null, deduction, &"tower")
    _dawn_pending = hud.insight.visible
    if not _dawn_pending:
        _dawn()


func _light_preference() -> void:
    if hud.preferences.values.soft_light:
        _clear_light_cues()
    elif hud.preferences.values.motion:
        _cancel_sky()
    horizon.reduce(hud.preferences and hud.preferences.values.motion, hud.preferences and hud.preferences.values.soft_light)


## Reduced motion chosen from the pause menu also stills the traces already on this street.
func _motion_preference() -> void:
    if not is_instance_valid(street) or not is_instance_valid(roofs):
        return
    var calm: bool = hud.preferences.values.motion
    if calm:
        film_focus.interrupt_pan()
        if film_focus.still_otto:film_focus.cancel()
        if $ReturnPacket.visible:
            film_focus.cancel()
            $ReturnPacket.settle()
    _refresh_films()
    roofs.mark_trail(state, calm)
    growth._refresh_letter()
    for spot in points.get_children():
        var residue := spot.get_node_or_null("Residue")
        if residue:
            residue.get_node("Motion").visible = not calm and state.has("GFX_02")


func _clear_light_cues() -> void:
    if film_focus and film_focus.still_otto:film_focus.cancel()
    # 빠르게 다음 거리로 가거나 일시정지 중 빛을 줄인 뒤에도 이전 섬광이 남지 않는다.
    if _shine:
        _shine.kill()
        _shine = null
        $Effects/Light.color = _light
    _cancel_sky()


func _cancel_sky() -> void:
    if _daybreak:
        _daybreak.kill()
        _daybreak = null


func _animated_sky() -> bool:
    return not hud.preferences or not (hud.preferences.values.soft_light or hud.preferences.values.motion)


func _dawn() -> void:
    _dawn_pending = false
    _cancel_sky()
    _daybreak = horizon.drop(_animated_sky())


func _leave_square() -> void:
    record.mark("square")
    await travel(0)
    # Otto lies still in her arms. The reward waits until the credits have rolled.
    if zone == 0 and mode == Mode.FIELD:
        hud.hint(goal(), 4, true)


func _restore_lens() -> void:
    const Lens := preload("res://city/story/negative/exposure.gd")
    # An old save made during the final conversation resumes at the same conversation.
    if not record.has(Lens.INSTALLED) or record.has("lens:read2"):
        _reunion()
    elif record.has(Lens.WINDING[0]) and not record.has(Lens.WINDING[-1]):
        _mode(Mode.WINDING)
        music.visit(-1)
        winding = winding_scene.instantiate()
        add_child(winding)
        winding.open(self, _wake)
    elif record.has("lens:begin"):
        _project()
    else:
        _say(last_proof.introduce(), _project)


func _wake() -> void:
    winding.queue_free()
    winding = null
    _restore_lens()


func _project() -> void:
    music.visit(zone,true)
    if record.mark("lens:begin"):
        record.save_game()
    last_proof.open(self, _reunion)


func _reunion() -> void:
    _say(story.repair, _roll, duet.get_node("Repair"))


func _roll() -> void:
    _mode(Mode.CREDITS)
    _credits_tap = 0.0
    music.visit(7, true)
    add_child(credits_scene.instantiate())
    $Credits/Roll/Leaf/Hint/Action.activated.connect(_hud_command)
    $Credits/Roll.position.y = 85
    _credits = create_tween()
    _credits.tween_property($Credits/Roll, "position:y", 0.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
    _credits.tween_interval(6.0)
    _credits.tween_callback(_finish_roll)


func _finish_roll() -> void:
    state.runs.erase("epilogue_pending")
    record.save_game()
    _credits.kill()
    $Credits.hide()
    $Credits.queue_free()
    music.visit(0, true)
    _field(goal())
    _show_case_receipt(6)


## 수첩에서는 거리의 방향키를 빼고 받을 사람과 남은 수만 적는다.
func _book_goal() -> String:
    if record.level == 7:
        for i in range(5):
            if record.recipient_at(i) > 0:
                if record.hides_addresses():
                    return "%s   ·   %d / 5" % [story.addresses[record.recipient_at(i)-1], record.returned_count()]
                return "%s에게 기록 건네기   ·   %d / 5" % [story.get_child(record.recipient_at(i)).speaker, record.returned_count()]
    return goal()


func _return_goal() -> String:
    var count := "돌려준 기록  %d / 5" % record.returned_count()
    if record.recipient_at(zone) > 0:
        return count + "    ·    " + _toward("NPC") + "E   %s에게 건네기" % chapter.speaker
    # 노선도는 우체국을 토비의 기본 주소로 쓴다. 수로에서 직접 만나도 된다.
    for i in range(5):
        if record.recipient_at(i) > 0:
            if record.hides_addresses():
                return count + "    ·    " + story.addresses[record.recipient_at(i)-1] + "    ·    H   받을 곳 보기"
            return count + "    ·    M   " + story.get_child(i).region
    if record.waiting_at_bench():
        return count + "    ·    " + ((_toward("Seat") + "E   ") if zone == 0 else "M   ") + "우체국 벤치"
    return ""


## 아직 듣지 않은 주민의 부탁은 다음 목적지 옆에 덧붙인다.
func _favor() -> String:
    return "    ·    %s의 부탁" % chapter.speaker if errand and errand.offers() else ""


func goal() -> String:
    var lead=growth.dossier.registry
    if lead.tracking and lead.tracked_district()>=0:
        var item: Resource=lead.FILES.page(lead.tracking)
        return lead.field_route(item)
    if errand and errand.active():
        return errand.goal()
    if record.level == 7:
        var returns := _return_goal()
        if returns:
            return returns
        if state.relay_open():
            return "의회 탑    E   오버클럭    G   연쇄 역전    ·    Tab   수첩"
        return "의회 탑   오버클럭 도전    ·    B   업적    Tab   수첩"
    if record.has("6:won"):
        var final_part := next_feature()
        if zone == 0 and final_part == "SYS_OWL" and state.stamps >= state.entry(final_part).cost:
            return growth.workbench_hint() + "    ·    오토의 태엽 맞추기"
        return _need(final_part) if zone == 0 and final_part else "우체국 검수 작업대로 복귀"
    if record.level == 6 and not state.has("SYS_REVERT"):
        return _need("SYS_REVERT")
    if zone != record.level:
        var here: Resource = lead.waiting_here()
        if here:
            return lead.field_route(here)
        var case_lead: Resource = lead.errand()
        if case_lead:
            return lead.field_route(case_lead)
        var dest: String = story.get_child(record.level).region
        return (("M   노선도에서 " + dest + " 선택") if state.has("UI_MAP") else ("다음 목적지    ·    " + dest)) + _favor()
    if has("won"):
        return growth.workbench_hint() + "    ·    사건 보고" + _favor()
    if not has("npc"):
        return "E   %s에게 말 걸기         Tab   수첩" % chapter.speaker
    if not state.has("SYS_INTER"):
        return _need("SYS_INTER")
    if zone >= 1 and not has("asked"):
        return "E   %s에게 다시 말 걸어 심문" % chapter.speaker
    if not has("a"):
        return _toward("a") + ("Q   열감 투시    ·    " if zone in [3, 6] else "") + chapter.clue_names[0] + " 조사하기"
    # 첫 단서를 줍고 숨을 돌린 다음, 골목에서 남긴 의문을 정리한다.
    if lead.chapter() == 0:
        return lead.goal()
    if not has("b"):
        if zone == 4:
            return _heading(points.get_node_or_null("../Paths/RoofStart")) + "첫 차양 끝에서 점프    ·    Shift   대시    ·    R   옥상에서 호외 추적"
        if zone == 6:
            return _toward("b") + "R   검열 명령서의 잔상 추적"
        return _toward("b") + chapter.clue_names[1] + " 조사하기"
    if zone==1 and not has("rail") and not has("board") and state.research.proved("iron") \
            and not state.research.proved("rails"):
        return _toward("rail") + points.get_node("rail").caption + "    ·    E   조사"
    if zone == 6 and state.research.proved("order") and not lead.exists("consent"):
        # 노라가 활자판을 찾으러 가자고 한 직후에는 인쇄소 길이 먼저다.
        var trip: Resource = lead.errand()
        if trip:
            return lead.field_route(trip)
    if growth.dossier.registry.needs_board():
        var board: String = growth.dossier.registry.goal()
        var gear: String = growth.dossier.registry.next_tool()
        # A workbench step carries the direction and stamp count like every other tool step.
        return _need(gear) if gear and board.begins_with("작업대") else board
    if next_feature() != "":
        return _need(next_feature())
    var id := _next_device()
    if id.is_empty():
        return "E   조사하기"
    if id.begins_with("prism") or id=="Vault":
        return terrace_tip()
    if id.begins_with("switch") or id == "Archive":
        return _toward(id) + "다리   도트    /    문   선화    ·    다음 목표   " + points.get_node(id).caption
    match id:
        "lens0": return _toward(id) + "첫 렌즈    ·    Q   검열 흔적 추적"
        "lens1": return _toward(id) + "두 번째 렌즈    ·    R   잔상 재생"
        "lens2": return _toward(id) + "세 번째 렌즈    ·    F   와이어 고리"
        "reverse":
            if state.research.proved("double") and not state.runs.has("fitted_axis") and not has("won"):
                return "태양 편집기    ·    E   태엽심 정렬"
            return "태양 편집기    ·    X   금빛일 때 역전"
        "scale": return _toward(id) + "Q   열감 투시    ·    " + points.get_node(id).caption + " 조사하기"
    return _toward(id) + points.get_node(id).caption + "    ·    E   조사"
