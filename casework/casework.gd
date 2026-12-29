extends CanvasLayer
@export_multiline var advance_line: String
const Bindings := preload("res://interface/keys/bindings.gd")
const Pointer := preload("res://interface/keys/pointer.gd")
## 수사 기록은 게임과 한 슬롯에 저장한다. 대사 중에는 지면을 덮어 필드를 그대로 보여 준다.
const Registry = preload("res://casework/registry.gd")
const Lab = preload("res://casework/models/bench.gd")
const Board = preload("res://casework/models/board.gd")
const FILES = Registry.FILES
const Argument = preload("res://casework/models/argument.gd")
const Exposure = preload("res://casework/onsite/exposure.gd")
const Revision=preload("res://casework/models/revision.gd")
enum View { INDEX, LAB, BOARD, REVIEW, REASON, CORRECTION }
@export_range(2.0, 20.0, 0.5, "suffix:px") var pin_drag_distance := 8.0
var argument
@export var pages_scene: PackedScene
@export var exposure_scene: PackedScene
var field_study: Control
var turn: Node2D
var spread: Control:
    get:
        if not spread:
            var pages := pages_scene.instantiate()
            add_child(pages)
            turn = pages.get_node("Turn")
            spread = pages.get_node("Spread")
            spread.reprint.connect(turn.refresh)
            spread.registry = registry
            for command in spread.commands.get_children():
                command.activated.connect(key)
        return spread
var registry := Registry.new()
var game
var state
var data
var view := View.INDEX
var ch := 0
var choice := 0
var page: Resource
var model
var board
var tips := 0
var _dirty := false
var _save_delay := 0.0
var _continued := Callable()
var _from_book := false
var _drag := Vector2.INF
var _origin := Vector2.INF
var _slide_changed := false
var _recent := false
var _field_print := ""
var _ink := 0
var _arrived := false
var _preview_id := ""


func _ready() -> void:
    hide()
    set_process(false)


func bind(host, progress, district: int) -> void:
    game = host
    state = progress
    data = progress.research
    registry.bind(game,state,district)
    _continued = Callable()
    _from_book = false
    _dirty = false
    _arrived = false
    if visible:
        _fold()


func _cue(id: StringName = &"select") -> void:
    game.growth._cue(id)


func _process(delta: float) -> void:
    if registry.zone >= 0:
        var item: Resource
        if view == View.INDEX and choice < 6:
            item = FILES.files[ch].pages[choice]
        elif view == View.REVIEW:
            item = page
        var id: String = item.id if item else ""
        if id != _preview_id:
            _preview_id = id
            var eligible: bool = item != null and (data.proved(id) or registry.can_open(item))
            game.reconstruction.prepare_page(id if eligible else "")
    if _dirty:
        _save_delay -= delta
        if _save_delay <= 0.0:
            save()


func _mark() -> void:
    _dirty = true
    _save_delay = 0.45


func save() -> void:
    if _dirty:
        _dirty = false
        game.save_now()


func _memory() -> void:
    # open() may switch districts before the previous (now closed) page is discarded.
    if not visible:
        return
    if view in [View.LAB,View.REASON] and model and not data.proved(page.id):
        data.work[page.id] = model.snapshot()
        if view==View.REASON and argument:
            data.work[page.id].merge(argument.snapshot())
        _mark()
    elif view in [View.BOARD,View.CORRECTION] and board and board.book==FILES.files[ch] and not data.closed(ch):
        data.boards[str(ch)] = board.snapshot()
        _mark()


func _unfold(next: View, step := 1) -> void:
    var fresh := not visible or on_site()
    _cover_table()
    if fresh:
        var grade: int=state.count_branch("GFX")
        spread.get_node("Album").material.set_shader_parameter("pigment",clampf(grade/7.0,0.0,1.0))
        game.lock_growth()
        show()
        set_process(true)
        spread.appear()
    elif next!=view:
        turn.begin(step,false)
    release_drag()
    view = next
    # Do not read all the page getters to pick one. Each builds its sheet
    # on first use and keeps that instance for later page turns.
    match next:
        View.INDEX: spread.show_page(spread.index)
        View.LAB: spread.show_page(spread.lab)
        View.BOARD: spread.show_page(spread.panel)
        View.REVIEW: spread.show_page(spread.review)
        View.REASON: spread.show_page(spread.reason)
        View.CORRECTION: spread.show_page(spread.revision)
    if fresh:
        turn.prime()
    else:
        turn.refresh()


func _fold(enter_film := false) -> void:
    _cover_table()
    _field_print = ""
    if registry.zone >= 0 and not enter_film:
        game.reconstruction.prepare_page("")
    _preview_id = ""
    save()
    # 현장에서 시작한 필름은 아직 수첩 한 장도 펼친 적이 없을 수 있다.
    if turn:
        turn.release()
        spread.reset_gauge()
        spread.set_process(false)
    hide()
    set_process(false)
    release_drag()


func _return_field(hint := "", back := false) -> void:
    var subject := _field_print if view in [View.REVIEW,View.INDEX] else ""
    _memory()
    _fold()
    var return_to_book := back and _from_book
    _from_book = false
    if return_to_book:
        game.return_to_book()
        return
    if not hint:
        hint = game.goal() if registry.zone>=0 else game._hint()
    game._field(hint)
    if not subject.is_empty():
        game.get_node("PixelLayer/ClueFocus").consider(game,registry.zone,subject)


func _say(lines: String, then: Callable) -> void:
    _fold()
    if not lines:
        then.call()
    elif registry.zone<0:
        _continued = then
        game._say(lines)
    else:
        game._say(lines,then)


func finish_dialogue() -> bool:
    if not _continued.is_valid():
        return false
    var callback := _continued
    _continued = Callable()
    callback.call()
    return true


func open(focus := "") -> void:
    if not registry.accessible():
        return
    # A targeted action such as reading the invoice starts a proof. Only
    # browsing the case log inherits the book's return destination.
    _from_book = focus.is_empty() and game.mode == (game.Mode.BAG if registry.zone < 0 else game.Mode.BOOK)
    if _from_book and registry.zone >= 0:
        game.get_node("Book").suspend()
    ch = registry.chapter() if focus.is_empty() else FILES.district(focus)
    if ch<0 or ch>registry.chapter():
        ch = registry.chapter()
        focus = ""
    choice = registry.recommend() if focus.is_empty() else data.TOPICS[ch].find(focus)
    if not focus and registry.requested():
        choice = data.TOPICS[ch].find(data.project)
    if data.closed(ch) and focus.is_empty():
        choice = 0
    _index()


func _index() -> void:
    registry.review_origin = ""
    _memory()
    model = null
    argument = null
    board = null
    _unfold(View.INDEX,-1)
    spread.contents(ch,choice)


func _glimpse() -> void:
    if registry.zone<0 or not data.crossings.ready(ch,data.negatives):return
    if registry.return_for_survey(ch):
        _return_field(registry.site_tip(ch))
        return
    var review:bool=not data.crossings.needed(ch)
    _fold()
    game.reconstruction.glimpse(ch,_index if review else _entry)


## 수첩과 같은 물증, 선행 추론, 장비, 필름 완료 상태를 사용한다.
func film_ready(id: String) -> bool:
    if registry.zone < 0 or not registry.accessible() or not data.negatives.pending(id):
        return false
    var proof := FILES.page(id)
    return proof != null and FILES.district(id) <= registry.chapter() and registry.can_open(proof)


func develop_here(id: String) -> bool:
    if not film_ready(id) or game.mode != game.Mode.FIELD or game.reconstruction.active:
        return false
    _from_book = false
    registry.review_origin = ""
    ch = FILES.district(id)
    choice = data.TOPICS[ch].find(id)
    page = FILES.page(id)
    _start_film()
    return true


func _start_film() -> void:
    _fold(true)
    game.reconstruction.begin(page.id, _enter_lab)


func _entry() -> void:
    _field_print = ""
    if choice==6:
        if data.count(ch)<6:
            choice = registry.recommend()
            spread.contents(ch,choice,true)
        elif not data.closed(ch) and data.crossings.needed(ch):
            _glimpse()
        else:
            board = Board.new()
            board.configure(FILES.files[ch],data.boards.get(str(ch),{}))
            if data.closed(ch):
                board.select_theory(board.versions.find(board.book.supported))
                for i in 6:
                    board.anchor(i)
                    board.connect_to(board.findings.find(board.claims[i]))
                board.reviewed = true
                board.revision.review()
            elif board.solved() and board.revision.stage!=Revision.Stage.PENDING:
                _revise()
                return
            _unfold(View.BOARD)
            spread.theory(board,"",data.closed(ch))
        return
    page = FILES.files[ch].pages[choice]
    if data.proved(page.id):
        _show_review(false)
        return
    var prior := registry.prerequisite(page)
    if prior:
        _navigate(FILES.district(prior.id),data.TOPICS[FILES.district(prior.id)].find(prior.id))
        return
    var part := registry.unmet(page)
    if not part.is_empty():
        if data.project != page.id:
            data.project = page.id
            _mark()
        var source: Node2D = game.growth.supply_for(part)
        if source:
            _return_field(game.growth.supply_hint(part,source))
            game.growth._point_to_purchase(source.source())
        elif state.has("ECO_CALL") or game.growth.near_offer():
            _fold()
            game.growth.open()
        else:
            var desk: Node2D = game.world.get_node("Spots/Bench") if registry.zone<0 else game.points.get_node_or_null("Desk")
            _return_field(game.growth.workbench_hint()+"    ·    "+state.entry(part).title)
            if desk:
                if registry.zone<0:
                    game.world.point_to(desk)
                else:
                    game.growth._guide_to(desk.position-Vector2(0,92))
        return
    if data.project and page.id != data.project:
        data.project = ""
        _mark()
    if not registry.exists(page.id):
        if registry.tracking==page.id:
            registry.untrack()
            _return_field()
            return
        _return_field(registry.field_route(page))
        registry.focus(page)
        return
    if registry.room_locked(page):
        _return_field(registry.room_tip(page))
        if page.id=="cups" and registry.zone==3:
            var spot: Node2D = game.points.get_node(game._next_device())
            game.growth._guide_to(spot.global_position-Vector2(0,92))
        return
    if registry.zone>=0 and data.negatives.pending(page.id):
        _start_film()
        return
    _enter_lab()


func _screen_film(from_index: bool) -> void:
    if from_index and choice==6:
        return
    var item:Resource = FILES.files[ch].pages[choice] if from_index else page
    if not registry.film(item.id) or game.reconstruction.active:
        return
    _fold(true)
    game.reconstruction.replay(item.id,_index if from_index else _show_review.bind(false))


func _compare() -> void:
    var link := registry.related(page.id)
    if not link: return
    var returning := not registry.review_origin.is_empty()
    turn.begin(1 if returning else -1,false)
    registry.review_origin = "" if returning else page.id
    page = FILES.page(link)
    _field_print = ""
    _recent = false
    spread.reward(page,false)
    turn.refresh()
    _cue(&"latch")


func _enter_lab() -> void:
    if data.work.has(page.id):
        _laboratory(true)
    else:
        _say(page.opening,_laboratory.bind(false))


func _laboratory(resume: bool) -> void:
    var prior: Dictionary = data.work.get(page.id,{})
    var step := int(prior.get("step",0))
    model = Lab.new()
    var restored:=false
    if resume and not prior.is_empty():
        model.configure(page,page.visible_step(step),false,page.route_for(step))
        restored=model.resume(prior)
    if not restored:
        model.configure(page,0)
    data.prepare_study(page.id,model,not restored)
    if restored and prior.has("claim") and not page.observation.is_empty():
        if model.solved() and model.slot+1==model.route.size() and (model.study or model.kind!="film" or model.paused):
            _interpret(prior)
            return
    if page.arranged and model.kind==page.instruments[0]:
        model.values=model.reference.duplicate()
        _interpret(prior if restored and prior.has("claim") else {})
        return
    tips = 0
    if Exposure.supports(model,registry):
        _lay_out()
        return
    _unfold(View.LAB)
    _memory()
    spread.experiment(model,tips)


func on_site() -> bool:
    return field_study != null and field_study.visible


func _cover_table() -> void:
    if on_site():
        field_study.dismiss()
        if turn:
            turn.get_parent().show()


func _lay_out() -> void:
    if not field_study:
        field_study = exposure_scene.instantiate()
        add_child(field_study)
        field_study.command.connect(key)
        field_study.changed.connect(_handled_sample)
    if turn:
        turn.release()
        spread.reset_gauge()
        spread.set_process(false)
        turn.get_parent().hide()
    release_drag()
    view = View.LAB
    game.lock_growth()
    show()
    set_process(true)
    var still: bool = game.hud.preferences != null and game.hud.preferences.values.motion
    field_study.present(model,data,still,tips,state.PENCIL.learned(state.runs,"garden"))
    _memory()


func _handled_sample(sound: StringName) -> void:
    _cue(sound)
    _memory()


func _show_review(recent: bool) -> void:
    _recent = recent
    _unfold(View.REVIEW)
    spread.reward(page,recent)
    _field_print = page.id if recent and spread.review.get_node("Card/ProofPrint").visible else ""
    if recent:
        _cue(&"restore")


func _reading(replay:=false) -> String:
    if page.id=="hat" and state.runs.get("cap_eaves",0)==1:
        return page.field_result
    var lead:String=page.opening+"\n" if replay else ""
    if page.id == "order" and game.record.has("0:safe"):
        return lead + page.result + "\n" + game.story.safe_note
    return lead + page.result


## On the canopy, the plate can be compared with the wiring in situ. A
## partly tested cap always stays on the player's own bench.
func compare_at_eaves() -> bool:
    if registry.zone>=0 or game.mode!=game.Mode.FIELD or not game.world.on_sill() or not game.world.saw_wiring():
        return false
    var cap := FILES.page("hat")
    if data.work.has("hat") or not registry.can_open(cap):
        return false
    _from_book=false
    registry.review_origin=""
    ch=0
    choice=data.TOPICS[ch].find(cap.id)
    page=cap
    state.runs.cap_eaves=1
    game.world.reveal_left=0.0
    _complete()
    return true


func _complete() -> void:
    if data.negatives.pending(page.id) or not registry.can_open(page) or not data.prove(page.id):
        _index()
        return
    if registry.tracking==page.id:
        registry.tracking = ""
    model = null
    _dirty = false
    # proven()이 이 입증을 곧바로 저장하므로 우표와 지급 표식도 같은 저장에 넣는다.
    var advanced: bool = registry.zone >= 0 and game.record.advance_postage(page.id)
    var announce: bool = advanced and game.record.mark("advance_notice")
    var extra: String = game.growth.proven(page.id)
    var lines := _reading()
    if announce:
        lines += "\n" + advance_line
    if page.id=="cart" and registry.zone!=2:
        lines+="\n"+game.story.cart_return
    elif page.id=="order" and not data.records.has("consent"):
        lines+="\n"+game.story.fetch_type
    if extra:
        lines+="\n"+extra
    if page.on_restore:
        lines+="\n"+page.on_restore
    _say(lines,_show_review.bind(true))


func _check_lab() -> void:
    if model.next_layer():
        release_drag()
        _cue(&"latch")
        _memory()
        spread.gauge.mark_turn()
        spread.experiment(model,tips)
        return
    if model.study and model.study.send():
        _cue(&"fit" if model.solved() else &"error")
        spread.gauge.mark_turn()
        _memory()
        spread.update_device(model,tips)
        return
    if model.study and not model.solved():
        spread.update_device(model,tips,model.study.feedback())
        _cue(&"select")
        return
    if not model.solved() or (model.kind=="film" and not model.study and not model.paused):
        var warning := "아직 맞지 않는 부분이 있다. 맞춘 자국은 그대로 남는다."
        match model.kind:
            "order": warning = "앞뒤 기록이 이어지지 않는다. 단서의 시간을 다시 살핀다."
            "pipe","mirror": warning = "세 검수점을 차례로 지난 뒤 출구까지 닿아야 한다."
            "film": warning = "R 키로 필름을 멈춘 뒤 양쪽 숫자를 맞춘다." if not model.paused else "서로 다른 순간을 가리키는 필름이 있다."
            "overlay": warning = "네 모서리와 펀치의 방향을 함께 살핀다."
        spread.update_device(model,tips,warning)
        _cue(&"select")
        return
    _cue(&"success")
    if model.slot+1<model.route.size():
        _drag=Vector2.INF
        turn.begin(1,false)
        var step: int = model.slot+1
        var sequence: PackedStringArray = model.route
        model = Lab.new()
        model.configure(page,step,false,sequence)
        tips = 0
        _memory()
        save()
        spread.experiment(model,0)
        turn.refresh()
        return
    if not page.observation.is_empty():
        _interpret({})
    else:
        _complete()


func _interpret(memory: Dictionary) -> void:
    argument=Argument.new()
    argument.prepare(page,memory)
    _resume_argument()


func _resume_argument() -> void:
    _unfold(View.REASON)
    spread.interpret(argument)
    _memory()


func _submit_argument() -> void:
    if argument.valid():
        _cue(&"latch")
        if argument.next_question():
            turn.begin(1,false)
            spread.interpret(argument)
            turn.refresh()
            _memory()
            save()
            return
        _complete()
        return
    _cue(&"error" if argument.row >= 0 else &"select")
    spread.interpret(argument, false, true)
    _memory()


func _judge() -> void:
    if data.closed(ch):
        _index()
        return
    board.reviewed = true
    if not board.solved():
        var warning := "빈 압정이 남았다." if board.linked()<6 else "엇갈린 실이 있다. 붉은 글씨를 다시 읽는다."
        if board.matches()==6:
            warning = "여섯 반증이 맞았다. 가설에 모순이 있다."
        elif board.first_gap()>=0:
            board.row = board.first_gap()
            board.inking = false
        spread.theory(board,warning)
        _cue()
        return
    board.revision.stage=Revision.Stage.OLD
    _revise()


func _revise() -> void:
    _unfold(View.CORRECTION)
    spread.correct_memo(board,data.closed(ch))
    _memory()


func _correct(code: int, dx: int, dy: int) -> void:
    var edit: Revision=board.revision
    if data.closed(ch):
        if code==KEY_V:
            _say(board.book.conclusion,_index)
        elif code==KEY_E:
            _index()
        return
    if edit.stage==Revision.Stage.PAIRED:
        if code==KEY_E:
            _record()
        return
    if edit.stage==Revision.Stage.OLD:
        if code not in [KEY_X,KEY_E]:
            return
        edit.stage=Revision.Stage.CUT
        _cue(&"latch")
    elif dx or dy:
        edit.move(dx,dy)
        _cue()
    elif code==KEY_E:
        edit.compare()
        _cue(&"fit" if edit.stage==Revision.Stage.PAIRED else &"error" if edit.note else &"select")
    elif code==KEY_H:
        edit.note=edit.folder.nudge
        _cue()
    else:
        return
    _memory()
    spread.correct_memo(board,false)


func _record() -> void:
    if not board.solved() or not board.revision.supported():
        return
    if data.close(ch):
        _dirty = true
        save()
        game.growth.refresh()
        _cue(&"success")
        _say(FILES.files[ch].conclusion,_concluded)


func _concluded() -> void:
    game._field(game.goal() if registry.zone>=0 else game._hint())


func _navigate(chapter: int, entry: int) -> void:
    var next := posmod(chapter,registry.chapter()+1)
    if next!=ch:
        turn.begin(signi(chapter-ch),true)
        ch = next
    choice = posmod(entry,7)
    spread.contents(ch,choice,true)
    turn.refresh()


func _testimony() -> void:
    if ch<=0 or not data.proved("tape") or registry.zone<0:
        return
    var episode: Node = game.story.get_child(ch)
    var lines := ""
    for pair in [["npc","talk"],["asked","ask"],["a","clues"],["b","clues"]]:
        if game.record.has("%d:%s" % [ch,pair[0]]):
            var one: String = episode.clues[int(pair[0]=="b")] if pair[1]=="clues" else episode.get(pair[1])
            if one:
                lines+=("\n" if lines else "")+one
    if lines:
        _say(lines,_index)


func key(input: int) -> void:
    if not visible:
        return
    if _drag.is_finite():
        release_drag()
    var code := KEY_E if input in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] else input
    var dx := int(code in [KEY_RIGHT,KEY_D])-int(code in [KEY_LEFT,KEY_A])
    var dy := int(code in [KEY_DOWN,KEY_S])-int(code in [KEY_UP,KEY_W])
    if code==KEY_N:
        _return_field("", true)
        return
    if view==View.REVIEW:
        var insert=spread.insert
        if code==KEY_F:
            if insert.turn():
                _cue(&"latch")
            return
        if insert.visible:
            if code in [KEY_E,KEY_ESCAPE]:
                insert.shut()
                _cue()
            elif code==KEY_V and insert.dialogue():
                _say(insert.dialogue(),_show_review.bind(false))
            return
    if code==KEY_ESCAPE:
        if view==View.INDEX or view==View.REVIEW:
            _return_field("", true)
        else:
            _index()
        return
    match view:
        View.INDEX:
            if dx or dy:
                _cue()
                _navigate(ch+dx,choice+dy)
            elif code==KEY_E:
                _entry()
            elif code==KEY_L and choice==6 and data.count(ch)==6:
                _glimpse()
            elif code==KEY_L:
                _screen_film(true)
            elif code==KEY_V:
                _testimony()
        View.LAB:
            if on_site():
                if code == KEY_TAB:
                    _unfold(View.LAB)
                    spread.experiment(model,tips)
                elif code == KEY_E:
                    if field_study.validate():
                        _check_lab()
                else:
                    field_study.act(code,dx,dy)
                return
            if code == KEY_TAB and Exposure.supports(model,registry):
                _lay_out()
                return
            if code==KEY_E:
                _check_lab()
                return
            if dx or dy:
                model.adjust(dx,dy)
            elif code==KEY_X:
                model.undo()
            elif code==KEY_H:
                tips = (tips+1) % (3 if model.study else 4)
            elif code==KEY_R and model.study and model.kind=="film":
                if model.study.sample.face=="handoff": model.study.focus=model.study.FILM
                model.study.running=not model.study.running
            elif code==KEY_F and model.study:
                model.action()
            elif code==KEY_R and model.kind=="film":
                model.action()
                spread.experiment(model,tips)
            elif code==KEY_F and model.kind=="film":
                model.paused = true
                model.cursor = posmod(model.cursor-1,model.period)
                spread.experiment(model,tips)
            elif code==KEY_F:
                model.action()
            else:
                return
            if model.kind=="balance" and data.proved("lead") and registry.zone>=0 and (dx!=0 or dy!=0):
                game.music.weigh(model.reading(model.focus)-model.reading(model.focus,true))
            else:
                _cue()
            spread.gauge.mark_turn()
            _memory()
            spread.update_device(model,tips)
        View.CORRECTION:
            _correct(code,dx,dy)
        View.BOARD:
            if data.closed(ch):
                if code==KEY_F:
                    _revise()
                elif code==KEY_E:
                    _index()
                return
            if code!=KEY_E:
                board.replacing=false
            if code==KEY_F:
                _judge()
                return
            if dx:
                board.select_theory(board.theory+dx)
            elif dy:
                if board.inking:
                    board.target = posmod(board.target+dy,6)
                else:
                    board.row = posmod(board.row+dy,6)
            elif code in [KEY_X,KEY_BACKSPACE]:
                board.undo()
            elif code==KEY_E:
                if board.inking:
                    var source: int=board.row
                    if board.confirm_pin():
                        spread.panel.get_node("Thread").stitch(source)
                        _cue(&"latch")
                else:
                    board.anchor(board.row)
            elif code==KEY_H:
                board.clue()
            else:
                return
            _cue()
            _memory()
            spread.theory(board)
        View.REASON:
            if code==KEY_E:
                _submit_argument()
            elif code==KEY_H:
                _memory()
                _say(argument.reading.hint,_resume_argument)
            elif dx or dy:
                argument.move(dx,dy)
                _memory()
                _cue()
                spread.interpret(argument,dx!=0)
        View.REVIEW:
            if code==KEY_E:
                _index()
            elif code==KEY_L:
                _screen_film(false)
            elif code==KEY_R:
                _compare()
            elif code==KEY_V:
                _say(_reading(true),_show_review.bind(false))


func release_drag() -> void:
    if view==View.BOARD and _drag.is_finite():
        spread.pull_thread()
    if view == View.LAB and _drag.is_finite():
        spread.gauge.drop_row = -1
        if _slide_changed and model:
            if model.study: model.study.finish_slide()
            else: model.finish_slide()
    _slide_changed = false
    _drag = Vector2.INF
    _origin = Vector2.INF


func _finding(at: Vector2) -> int:
    var rows: Control = spread.panel.get_node("Findings")
    for row in rows.get_children():
        if Pointer.contains(row,at):
            return row.get_index()
    return -1


func _thread(at: Vector2, drop: bool) -> void:
    var target := _finding(at)
    if drop:
        var moved := at.distance_to(_drag) > pin_drag_distance
        release_drag()
        if target >= 0:
            board.target = target
            key(KEY_E)
        elif moved:
            key(KEY_X)
        return
    spread.pull_thread(at if target < 0 else Vector2.INF)
    if target >= 0 and target != board.target:
        board.target = target
        spread.theory(board)


func handle(event: InputEvent) -> bool:
    if not visible:
        return false
    if event is InputEventKey:
        if event.pressed and not event.is_echo():
            key(Bindings.code(event))
    elif event is InputEventMouseButton:
        if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
            if view==View.BOARD and _drag.is_finite():
                _thread(event.position,true)
            elif view == View.LAB and _drag.is_finite():
                _drag_device(event.position, true)
                release_drag()
            else:
                release_drag()
        elif event.pressed:
            _click(event.position,event.button_index)
    elif event is InputEventMouseMotion and _drag.is_finite() and view==View.BOARD:
        if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
            release_drag()
        elif event.position.distance_to(_drag) > pin_drag_distance:
            _thread(event.position,false)
    elif event is InputEventMouseMotion and _drag.is_finite() and view == View.LAB:
        # A release outside the window may not have generated a button event.
        if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
            release_drag()
            return true
        _drag_device(event.position, false)
    return true


func _drag_device(at: Vector2, drop: bool) -> void:
    var gauge = spread.gauge
    var point: Vector2 = gauge.get_global_transform_with_canvas().affine_inverse() * at
    if model.study:
        var tray=gauge.get_node("Tray")
        var dest:=Vector2i((_origin+(point-_drag)/tray.insert.stride).round())
        if not model.study.slide(dest,not _slide_changed): return
        _slide_changed=true
        tray.tap()
    elif model.kind == "order":
        gauge.drop_row = gauge.row_at(point) if point.distance_to(_drag) > pin_drag_distance else -1
        if not drop or not model.place_strip(gauge.drop_row):
            return
        _cue(&"latch")
        gauge.mark_turn()
    elif model.kind == "overlay":
        var dest := Vector2i((_origin + (point - _drag) / gauge.sheet_spacing).round())
        if not model.slide_sheet(dest, not _slide_changed):
            return
        _slide_changed = true
    else:
        return
    _memory()
    spread.update_device(model,tips)


func _over(page_control: Control, targets: Array, at: Vector2) -> bool:
    for target in targets:
        if Pointer.contains(page_control.get_node(target),at):
            return true
    return false


func _click(at: Vector2, button: int) -> void:
    if on_site():
        field_study.click(at,button)
        return
    if view == View.LAB and _drag.is_finite():
        if button in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
            return
        release_drag()
    if button in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
        if view==View.REASON and not argument.proofs.is_empty() and (
                spread.reason.get_global_transform_with_canvas().affine_inverse()*at).x < spread.reason.size.x*0.5:
            key(KEY_D if button==MOUSE_BUTTON_WHEEL_DOWN else KEY_A)
        elif view == View.LAB and not Pointer.contains(spread.gauge, at):
            return
        elif view==View.LAB and model.study and (model.kind in ["stamp","film"] or model.study.sample.kind=="joints"):
            key(KEY_D if button==MOUSE_BUTTON_WHEEL_DOWN else KEY_A)
        elif view==View.LAB and (model.network or model.kind=="overlay"):
            if model.network:
                var gauge = spread.gauge
                var cell: int = gauge.pick_cell(gauge.get_global_transform_with_canvas().affine_inverse() * at)
                if cell < 0 or model.network.period(cell) == 1:
                    return
                model.focus = cell
            model.action(1 if button==MOUSE_BUTTON_WHEEL_DOWN else -1)
            _cue()
            spread.gauge.mark_turn()
            _memory()
            spread.update_device(model,tips)
        else:
            key(KEY_S if button==MOUSE_BUTTON_WHEEL_DOWN else KEY_W)
        return
    if button==MOUSE_BUTTON_RIGHT:
        if view==View.BOARD and board.inking:
            key(KEY_X)
        else:
            key(KEY_ESCAPE)
        return
    if button!=MOUSE_BUTTON_LEFT:
        return
    if Pointer.contains(spread.commands,at):
        return
    match view:
        View.INDEX:
            for row in spread.index.get_node("List").get_children():
                if Pointer.contains(row,at):
                    if choice==row.get_index():
                        key(KEY_E)
                    else:
                        _navigate(ch,row.get_index())
                    return
            if Pointer.contains(spread.index.get_node("Tape"),at):
                _navigate(ch,6)
                key(KEY_E)
            elif _over(spread.index,["Question","Exhibit","Subhead","Note","Steps","Hint","Alternative"],at):
                key(KEY_E)
        View.LAB:
            var gauge = spread.gauge
            var local: Vector2 = gauge.get_global_transform_with_canvas().affine_inverse()*at
            if not Rect2(Vector2.ZERO,gauge.size).has_point(local):
                return
            if model.study:
                var tray=gauge.get_node("Tray")
                var position: Vector2=tray.get_global_transform_with_canvas().affine_inverse()*at
                if model.kind=="overlay" and tray.insert.can_drag(position):
                    _drag=local
                    _origin=Vector2(model.study.parts[0],model.study.parts[1])
                    return
                var action: int=tray.hit(position)
                if action!=KEY_NONE:
                    key(action)
                else:
                    tray.tap()
                    _memory()
                    spread.update_device(model,tips)
            elif model.network:
                var cell: int = gauge.pick_cell(local)
                if cell>=0:
                    model.focus = cell
                    key(KEY_F)
            elif model.kind=="overlay":
                _drag = local
                var k: int = model.plate*3
                _origin = Vector2(model.values[k],model.values[k+1])
            else:
                var row: int = gauge.row_at(local)
                var step: int = gauge.arrow_at(local)
                var changed: bool = model.focus != row
                model.focus = row
                if step:
                    key(KEY_A if step < 0 else KEY_D)
                else:
                    if model.kind == "order":
                        _drag = local
                    if changed:
                        _cue()
                        _memory()
                    spread.update_device(model,tips)
        View.CORRECTION:
            var edit: Revision=board.revision
            if edit.stage==Revision.Stage.OLD:
                var paper: Control = spread.revision
                var local: Vector2 = paper.get_global_transform_with_canvas().affine_inverse() * at
                var pins: Rect2 = paper.get_node("OldPin").get_rect().merge(paper.get_node("QuestionPin").get_rect())
                if pins.has_point(local) or _over(paper,["Assumption","Observation","Finding"],at):
                    key(KEY_X)
            elif edit.stage==Revision.Stage.PAIRED:
                if _over(spread.revision,["Finding","StateSlip","Observation"],at):
                    key(KEY_E)
            else:
                for side in 2:
                    for i in 3:
                        var card: Control=spread.revision.papers[side].get_child(i)
                        if Pointer.contains(card,at):
                            edit.side=side
                            if side:
                                edit.second=i
                            else:
                                edit.first=i
                            key(KEY_E)
                            return
        View.BOARD:
            if data.closed(ch):
                if _over(spread.panel,["Undertext","Help"],at):
                    key(KEY_F)
                elif _over(spread.panel,["FootWash","Status"],at):
                    key(KEY_E)
                return
            if _over(spread.panel,["Theory","Top","Version"],at):
                key(KEY_D)
                return
            for row in spread.panel.get_node("Claims").get_children():
                if Pointer.contains(row,at):
                    board.row=row.get_index()
                    board.inking=false
                    key(KEY_E)
                    _drag=at
                    return
            var target := _finding(at)
            if target>=0:
                if not board.inking:
                    board.anchor(board.row)
                board.target=target
                key(KEY_E)
        View.REASON:
            var tabs: Control = spread.reason.get_node("References")
            if tabs.visible:
                for slot in tabs.get_children():
                    if slot.visible and Pointer.contains(slot,at):
                        var offset: int = slot.get_index() - argument.selected
                        if offset:
                            argument.move(offset, 0)
                            _memory()
                            _cue()
                            spread.interpret(argument,true)
                        return
            for i in 2:
                if Pointer.contains(spread.reason.get_node("Claim%d" % i),at):
                    if argument.row==i:
                        key(KEY_E)
                    else:
                        key(KEY_W if i == 0 else KEY_S)
                    return
            var source: Control = spread.reason.get_node("Source")
            if not argument.proofs.is_empty() and Pointer.contains(source,at):
                var local := source.get_global_transform_with_canvas().affine_inverse()*at
                key(KEY_A if local.x<source.size.x*0.5 else KEY_D)
        View.REVIEW:
            if spread.insert.visible:
                if Pointer.contains(spread.insert,at):
                    key(KEY_E)
            elif _over(spread.review,["Next","Hint","NextKeys"],at):
                if not _recent and registry.related(page.id):
                    key(KEY_R)
                else:
                    ch = registry.chapter()
                    choice = registry.recommend()
                    key(KEY_E)
            elif _over(spread.review,["Title","Card","Finding","Count"],at):
                key(KEY_E)


func gate(id: String) -> bool:
    if not registry.blocked_device(id):
        return false
    var fact: String = registry.device_proof(id)
    open("" if fact=="!" else fact)
    return true
