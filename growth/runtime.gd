extends Node2D
const Bindings := preload("res://interface/keys/bindings.gd")
## Shared layer for the prototype alley and each district. No persistent HUD.
@onready var asides := $Asides
@onready var dossier := $Dossier
@onready var salvage := $Salvage
@export var offer_reach := 104.0
@export var offer_delay := 0.4
@export_range(2.4, 10.0, 0.1, "suffix:s") var max_receipt_seconds := 7.0
var _grace := 0.0

const Editions = preload("res://growth/press/editions.tres")
const Archive = preload("res://growth/redaction/archive.tres")
var _letter: Node2D
var suspect: Node2D
var _case := -1
## Keep the packed art in Arrival's dependency graph. A fresh session should
## not construct each button, key cap and translation for every closed panel.
@export_group("복원 화면")
@export var workshop_scene: PackedScene
@export var challenges_scene: PackedScene
@export var redaction_scene: PackedScene
@export var press_scene: PackedScene
var _shop: CanvasLayer
var _games: CanvasLayer
var _redaction: CanvasLayer
var _press: CanvasLayer
var shop: CanvasLayer:
    get:
        if not _shop:
            _shop = _panel(workshop_scene)
            _shop.request_buy.connect(_buy)
            _shop.request_page.connect(_return_to_experiment)
            _shop.part_seated.connect($Visuals.patch)
            _shop.closed.connect(_close)
            _shop.sound.connect(_cue)
            _shop.settings_changed.connect(_update.bind(true))
            _shop.preview.connect(_preview)
            if game and game.has_node("PixelLayer"):
                game.get_node("PixelLayer").refresh_backdrops()
            if active:
                _frame_workshop()
        return _shop
var games: CanvasLayer:
    get:
        if not _games:
            _games = _panel(challenges_scene)
            _games.sound.connect(_cue)
            _games.finished.connect(_finish)
            _games.get_node("Report").mistake.connect(_report_error)
            _games.get_node("Report").accepted.connect(_file_report)
            _games.get_node("Overclock").accepted.connect(_file_overclock)
        return _games
var redaction: CanvasLayer:
    get:
        if not _redaction:
            _redaction = _panel(redaction_scene)
            _redaction.sound.connect(_cue)
            _redaction.resolved.connect(_file_case)
            _redaction.closed.connect(_resume_case)
        return _redaction
var press: CanvasLayer:
    get:
        if not _press:
            _press = _panel(press_scene)
            _press.sound.connect(_cue)
            _press.settled.connect(_pressed)
            _press.closed.connect(_after_press)
        return _press
@onready var game := get_parent()
var state
var zone := -1
var active := false
var area: Dictionary
var routes: Node
var emergency := false
var _mail := 0.0
@export_group("특급 배달")
@export_range(40, 95, 1, "suffix:px") var ring_reach := 73.0
@export_range(0.1, 2.0, 0.1, "suffix:s") var ring_seconds := 0.7
@export var runner_center := Vector2(0, -72)
@export var mail_to := PackedStringArray(["클라라에게","마르코에게","그레타에게"])
@export var mail_reply: PackedStringArray
const DESTINATIONS := [3,1,2]
var _rings := 0
var _path: Node2D
var _last_pass := Vector2.ZERO
var _recipient := 0
var _rank_time := 15.0
var _guide_due := false
var _clock := 0.0
var _before := 0
var _from_book := false
var _stamp_book := false
var _current := -1
var _report_receipt := ""
var _wire_collect := false
var _merge_catch := false
@onready var _rifts: Array[Node] = $Rifts.get_children()


func _ready() -> void:
    $Visuals/Patch/Catch/Text.clickable = true
    $Visuals/Patch/Catch/Text.activated.connect(_catch_press)
    $Rifts.hide()


func _panel(scene: PackedScene) -> CanvasLayer:
    var layer: CanvasLayer = scene.instantiate()
    layer.hide()
    add_child(layer)
    return layer


func workshop_open() -> bool:
    return _shop != null and _shop.visible


func panel_open() -> bool:
    return dossier.visible or workshop_open() or (_games and _games.visible) or \
            (_redaction and _redaction.visible) or (_press and _press.visible)


func release_directions() -> void:
    if _games:
        _games.release_directions()


func cancel_hold() -> void:
    if _games:
        _games.cancel_hold()


func bind(progress, index: int) -> void:
    _trial = null
    _trial_due = true
    if _mail > 0 and index != 0:
        _mail = 0
        _remove_rings()
        $Overlay/Clock.hide()
    var previous := zone
    state = progress
    zone = index
    active = true
    dossier.bind(game,state,zone)
    asides.bind(game,state,zone)
    suspect=null
    for signal_site in get_tree().get_nodes_in_group(&"restore_signal"):
        if (game.world if zone<0 else game.street).is_ancestor_of(signal_site):
            suspect=signal_site
            break
    $Guide.cancel()
    $Overlay/Receipt.close()
    _guide_due = zone >= 0 and state.resonance() > 0
    _letter = game.street.get_node_or_null("RedLetter") if zone >= 0 else null
    routes = $Routes.get_child(index+1)
    var key := str(zone)
    for k in state.archive:
        if k != key:
            state.archive[k].away = true
    # 다방 소식보다 먼저 새로 열어야 황금 균열 하나로 줄어들지 않는다.
    if not state.archive.has(key) or state.reopens(state.archive[key],_regular_mask()):
        state.archive[key] = _new_area()
    area = state.archive[key]
    var harvest := "harvest_"+key
    if zone>=0 and previous>=0 and previous!=zone and state.research.proved("flower") and state.runs.get(harvest,0)<game.record.level:
        var used := int(area.mask)&_regular_mask()
        for i in 4:
            if used & (1<<i):
                state.runs[harvest]=game.record.level
                area.mask=int(area.mask)&~(1<<i)
                area.gold=int(area.gold)|(1<<i)
                area.delay=0.0
                area.away=false
                break
    salvage.bind()
    $Footfall.bind()
    $Scout.reset()
    $PrintLine.reset()
    $Visuals.bind(game,state,zone)
    if _shop:
        _frame_workshop()
    $Prototype.bind(game,state,zone)
    # Both visual layers just refreshed during bind.
    _refresh_sites()


func _frame_workshop() -> void:
    var painting: Sprite2D = game.world.get_node("City") if zone < 0 else game.street.get_node("Vista")
    var region := maxi(0, zone)
    _shop.frame_field(painting.texture, $Visuals.shadows[region], $Visuals.sunlight[region],
            game.record.flags if zone >= 0 else {}, $Visuals.petals())


func _new_area() -> Dictionary:
    var golden := 0
    for i in 4:
        if randi_range(0,99) < 25 + 5*state.tune("OC_GOLD"):
            golden |= 1 << i
    return {"mask":0, "delay":0.0, "away":false, "gold":golden}


func _cue(id: StringName) -> void:
    if id == &"latch":
        if state.rank() >= 2:
            $Visuals/Patch/Sound/Latch.play()
    elif zone == -1:
        if state.rank() >= 2:
            game.audio.get_node("Reward" if id in [&"success",&"restore"] else "Tick").play()
    else:
        game.music.cue(id)


func proven(id: String) -> String:
    # 새 물증의 다음 행동이 이전 도구 시연보다 우선한다.
    if _trial:tried(_trial.id)
    if zone >= 0:
        game.music.wake()
    var line := ""
    var stage: int = game.book.stage if zone < 0 else 0
    if id == "ink" and zone < 0 and game.book.collect(game.Clue.READ):
        line = game.text.decoded
        if game.book.stage != stage:
            line += "\n" + game._next_errand()
        game.world.collect_stamp(game.Clue.READ)
    if zone>=0 and id==game.chapter.challenge_proof and game.challenge_open():
        line = game.chapter.challenge_lead
    _update()
    return line


func _update(background := false) -> void:
    game.apply_growth()
    refresh()
    if background and zone >= 0:
        game.record.queue_checkpoint(game.street_position())
    else:
        game.save_now()


func _preview(id: String) -> void:
    if not active:
        return
    $Prototype.refresh(id)
    var pixels: int = state.pixels()
    if id.begins_with("GFX") and state.rank() >= 3 and not state.has(id):
        pixels = state.CATALOG.pixels[id.right(2).to_int()]
    game.get_node("PixelLayer/Resolution").material.set_shader_parameter("block_size",float(pixels))


func offer_desk() -> void:
    state.runs.offer_x = game.hero.position.x
    _grace = offer_delay


## 같은 작업대도 승강기나 지름길에서 돌아올 때는 반대편에 있다.
func workbench_hint() -> String:
    var desk: Node2D = game.world.spots.get_node("Bench") if zone < 0 else game.points.get_node_or_null("Desk")
    if desk == null:
        return "검수 작업대"
    var feet: Vector2 = game.hero.global_position
    if (desk.contains(feet) if zone < 0 else desk.near(feet)):
        return "E   검수 작업대"
    if absf(desk.global_position.x - feet.x) < desk.reach:
        return "검수 작업대"
    return ("A" if feet.x > desk.global_position.x else "D") + "   검수 작업대"


func delivery_active() -> bool:
    return _mail > 0


func near_offer() -> bool:
    if zone != -1 or not active or state.runs.get("desk_used",false) or not state.runs.has("offer_x"):
        return false
    return absf(game.hero.position.x - state.runs.offer_x) <= offer_reach and nearest() < 0


func use_desk() -> void:
    if _wind_otto():
        return
    open()
    if workshop_open():
        _shop.guard_entry()


func open(badges := false) -> void:
    if not active or _mail > 0:
        return
    if zone == -1 and not game.book.found(3):
        game.hud.hint(game._hint())
        return
    if zone < 0 and not badges and state.runs.has("offer_x"):
        state.runs.erase("offer_x")
        state.runs.desk_used = true
        game.save_now()
    _before = game.book.stage if zone < 0 else game.record.level
    _from_book = (badges and game.mode == game.Mode.BAG) if zone < 0 else game.mode == game.Mode.BOOK
    if _from_book and zone >= 0:
        game.get_node("Book").suspend()
    if zone >= 0:
        state.can_fix_owl = zone == 0 and game.record.has("square") and game._nearest() == game.points.get_node("Desk")
    game.lock_growth()
    shop.otto_still = zone >= 0 and game.story.carrying_otto(game.record)
    shop.observed = suspect if is_instance_valid(suspect) and suspect.noticed else null
    var target: Resource = dossier.registry.requested() if not badges else null
    var missing: String = dossier.registry.unmet(target) if target else ""
    shop.open(state,missing if missing else game.next_feature(),badges,dossier.registry)


func _return_to_experiment(id: String) -> void:
    $Visuals/Patch.skip_print()
    _from_book = false
    if _advanced() or not dossier.registry.accessible():
        _close()
        return
    # Opening the page never plays a film, moves the hero or presents a proof.
    _update(zone >= 0)
    dossier.open(id)


func _advanced() -> bool:
    return (game.book.stage if zone < 0 else game.record.level) != _before


## 멎은 오토를 안고 왔을 때는 상점을 거치지 않는다. 결제와 저장은 _buy()가 그대로 맡는다.
func _wind_otto() -> bool:
    if zone != 0 or not game.record.has("square") or game._nearest() != game.points.get_node("Desk"):
        return false
    state.can_fix_owl = true
    if state.reason("SYS_OWL") != "":
        return false
    _before = game.record.level
    _from_book = false
    game.lock_growth()
    _buy("SYS_OWL")
    _close()
    return true


func _buy(id: String) -> void:
    var former: int = state.resonance()
    if not state.purchase(id):
        shop.refresh(state.reason(id))
        return
    if state.entry(id).trial_spot:
        state.runs["try_" + id] = 1
        _trial_due = true
    if zone >= 0 and state.resonance() > former:
        _guide_due = true
    if zone == -1:
        game.book.sync()
    elif id == "SYS_OWL":
        if game.record.repair():
            const Lens := preload("res://city/story/negative/exposure.gd")
            game.record.mark(Lens.INSTALLED)
            game.record.mark(Lens.WINDING[0])
            state.runs.epilogue_pending = true
    _update()
    var feedback := ""
    if state.last_badge:
        feedback = "업적 달성   " + state.last_badge
        state.last_badge = ""
    if workshop_open():
        shop.allow_link = not _advanced()
        shop.refresh(feedback)


func _close() -> void:
    $Visuals/Patch.skip_print()
    # Installing the last part always starts the ending, even from a book link.
    var nested := _from_book
    _from_book = false
    if nested and (zone < 0 or game.record.level == _before):
        game.return_to_book()
    else:
        game.close_growth(_before)
    # Keep purchases and the final repair synchronous. Returning to the
    # street or notebook need not wait for a second disk write.
    _update(zone >= 0 and game.record.level == _before)


var _trial: Resource
var _trial_due := false


func _trial_target(entry: Resource) -> Node2D:
    if entry.trial_district != -2 and zone != entry.trial_district:return null
    if zone < 0:
        return game.world.get_node("Spots/Gate") if entry.trial_spot=="Gate" and game.book.stage >= game.Stage.RELEASED else null
    if entry.trial_spot=="chest" and game.has("chest"):return null
    return game.points.get_node_or_null(entry.trial_spot)


func trial_goal() -> String:
    if not _trial or _mail > 0:return ""
    var target := _trial_target(_trial)
    if not target:return ""
    var direction := ""
    if absf(target.global_position.x - game.hero.global_position.x)>160.0:
        direction = "D   " if target.global_position.x > game.hero.global_position.x else "A   "
    var key: String = _trial.trial_key + "   " if _trial.trial_key else ""
    return direction + key + _trial.trial_text


func tried(id: String) -> void:
    state.runs.erase("try_" + id)
    if _trial and _trial.id==id:
        game.hud.dismiss_hint(_trial.trial_text)
        _trial = null
        _trial_due = true
        $Guide.cancel()


func _suggest_trial() -> bool:
    if not _trial_due or _trial or _mail > 0 or game.hud.insight.visible:return false
    if zone >= 0 and game.record.has("6:won"):
        _trial_due = false
        return false
    if zone >= 0 and dossier.registry.tracking:return false
    _trial_due = false
    for id in ["SYS_THERM","SYS_ECHO","SYS_REVERT","GFX_02"]:
        var flag: String = "try_" + id
        if not state.runs.has(flag):continue
        var entry: Resource = state.entry(id)
        var target := _trial_target(entry)
        if not is_instance_valid(target):
            if not entry.trial_elsewhere.is_empty():
                state.runs.erase(flag)
                game.hud.hint(entry.trial_elsewhere, 3.4)
                return true
            continue
        state.runs.erase(flag)
        _trial = entry
        game.hud.hint(trial_goal(),4.5,false,game.goal() if zone >= 0 else "")
        if not game.hud.preferences or not game.hud.preferences.values.motion:
            $Guide.fly(game.hero.global_position - Vector2(0,208), target.global_position + Vector2.UP * 100, false)
        _guide_due = false
        return true
    return false


func _catch_press(_key: int) -> void:
    if not can_process() or game.mode != game.Mode.FIELD or salvage.catch_left <= 0 or Input.is_action_pressed(&"inspect"):
        return
    if zone >= 0 and (game.film_paused or game.survey.active or game.reconstruction.active):
        return
    # A standalone high-five must not start a conversation behind the bird.
    # The merged pickup deliberately handles both actions with one press.
    if _merge_catch:
        handle(Bindings.shortcut(KEY_E))
    else:
        salvage.listen(Bindings.shortcut(KEY_E))
    salvage.listen(Bindings.shortcut(KEY_E, false))


func compare_city(pointer := false) -> bool:
    if not active or zone < 0 or state.resonance() != 3: return false
    var book: CanvasLayer
    if game.mode == game.Mode.BOOK and game.notebook.comparison_available():
        book = game.notebook
    elif game.mode != game.Mode.FIELD:
        return false
    $Proof.begin(game, pointer, book)
    return true


## Only the three number wheels own physical keypad digits. A controller
## may emulate a rebound key and must still perform its logical action.
func cipher_digit(event: InputEventKey) -> bool:
    return active and _redaction != null and _redaction.visible and _redaction.index == 2 \
            and _redaction.phase == _redaction.Phase.OBSERVE and not event.has_meta(Bindings.PAD_EVENT) \
            and Bindings.keypad_digit(Bindings.raw_key(event))


func handle(event: InputEvent) -> bool:
    if not active:
        return false
    if dossier.handle(event):
        return true
    var bench := workshop_open()
    var challenge := _games != null and _games.visible
    var relay := _press != null and _press.visible
    var counter := _redaction != null and _redaction.visible
    if Bindings.back_click(event) and (counter or relay or challenge or bench):
        event = Bindings.shortcut(KEY_ESCAPE)
    if event is InputEventMouseButton and event.pressed:
        if bench:
            _shop.pointer(event)
        elif challenge:
            _games.pointer(event)
    if counter or relay:
        if event is InputEventKey and event.pressed and not event.echo:
            var panel: Node = _press if relay else _redaction
            panel.key(Bindings.raw_key(event) if counter and cipher_digit(event) else Bindings.code(event))
        return true
    if event is InputEventKey and not event.is_echo():
        var button: int = Bindings.code(event)
        if button in [KEY_E, KEY_ENTER, KEY_KP_ENTER]:
            salvage.listen(event)
        if challenge:
            _games.handle_key(event)
            return true
        if bench:
            _shop.handle_key(event)
            return true
    if bench or challenge:
        return true
    if not event is InputEventKey or not event.pressed or event.echo:
        return false
    var code: int = Bindings.code(event)
    # The city accepts all three confirm keys. Route each through the same field
    # priorities before a nearby door, desk or speaker can consume the press.
    if game.mode == game.Mode.FIELD and code in [KEY_ENTER, KEY_KP_ENTER]:
        code = KEY_E
    if code == KEY_P and compare_city():
        return true
    if _mail > 0 and code != KEY_E:
        # X opens a collectible dialogue by the post office chest, bypassing
        # the usual inspect key and freezing the delivery clock mid-run.
        if code in [KEY_B, KEY_TAB, KEY_M, KEY_C, KEY_V, KEY_N, KEY_X, KEY_H]:
            game.hud.explain("배달을 마친 뒤 열 수 있다.")
            return true
        return false
    if zone == -1 and code == KEY_B and not game.book.found(3):
        # The alley can explain the lock in the field. In a bag or letter
        # keep the shortcut inert so the modal still owns the keyboard.
        return game.mode != game.Mode.FIELD
    # A letter is a modal view over the bag or book. Let that view own the
    # keys until it closes, including shortcuts to the album and casebook.
    if zone >= 0 and game.mode == game.Mode.BOOK and game.notebook.exhibit_open():
        return false
    if zone < 0 and game.mode == game.Mode.BAG and game.hud.exhibit_open():
        return false
    if code == KEY_B and game.mode in [game.Mode.FIELD,game.Mode.BAG if zone == -1 else game.Mode.BOOK]:
        open(true)
        return true
    # The notebook's next-lead card names N, so N opens the casebook from there too.
    if code == KEY_N and game.mode == (game.Mode.BAG if zone < 0 else game.Mode.BOOK) and dossier.registry.accessible():
        dossier.open()
        return true
    if zone >= 0 and game.mode == game.Mode.BOOK and code == KEY_C and state.has("ECO_CALL"):
        open()
        return true
    if game.mode != game.Mode.FIELD:
        return false
    if code == KEY_H and zone >= 0 and game.record.hides_addresses():
        state.runs.addresses = game.record.returned_count()
        game.hud.hint(game.goal(),4.5)
        return true
    if code == KEY_H and not state.has("ACH_TRAIN"):
        game.hud.explain("아직 사용할 수 없는 기능이다.")
        return true
    if code == KEY_N and dossier.registry.accessible():
        dossier.open(game.nearby_proof())
        return true
    if code == KEY_C and state.has("ECO_CALL"):
        open()
        return true
    if code in [KEY_E, KEY_ENTER, KEY_KP_ENTER] and _near_letter():
        _read_letter()
        return true
    if code in [KEY_E, KEY_ENTER, KEY_KP_ENTER]:
        if _at_box():
            _deliver()
            return true
        if _mail > 0:
            return true
        if near_offer():
            if _grace <= 0:
                use_desk()
            return true
        if salvage.near_shard() and not _story_priority():
            salvage.collect()
            return true
        var site := nearest()
        if site >= 0 and not _story_priority():
            collect(site)
            return true
        if salvage.catch_left > 0 and not _story_priority() and (game.world.nearby() if zone < 0 else game._nearest()) == null:
            return true
    if zone < 0:
        return false
    var spot: Node2D = game._nearest()
    if code == KEY_G and spot and spot.name == &"reverse" and state.relay_open() and game.record.level == 7:
        _relay()
        return true
    if code == KEY_V and spot and spot.name == &"NPC" and zone in range(1,6) and state.has("SYS_INTER"):
        _report()
        return true
    if code == KEY_V and state.has("ACH_FINAL") and not game.story.carrying_otto(game.record):
        game.replay_stamp()
        return true
    if code == KEY_H and state.has("ACH_TRAIN"):
        game.hud.hint(game.goal(),4.5)
        return true
    return false


func _report_error() -> void:
    state.runs.mistakes = int(state.runs.get("mistakes",0)) + 1
    game.save_now()


func _file_report() -> void:
    # The answer, clipping and reward belong to one checkpoint. Reading the
    # explanation or closing the window afterwards must not decide the payout.
    if _current < 0:
        return
    var errors := int(state.runs.get("mistakes", 0))
    state.keep_report(_current)
    _current = -1
    state.runs.question = -1
    state.runs.mistakes = 0
    _report_receipt = _earn("inspect", errors)
    _update()


func _report() -> void:
    if _current < 0:
        var history := str(state.runs.get("recent","")).split(",",false)
        var pool: Array[int]=state.report_pool(zone,game.record.level)
        if pool.is_empty():
            return
        _current = pool.pick_random()
        state.runs.recent = ",".join([str(_current)] + Array(history.slice(0,2)))
        state.runs.question = _current
        game.save_now()
    _report_receipt = ""
    game.lock_growth()
    games.start_report(state.CATALOG.reports[_current].split("|"), state.has("ACH_PRESS"),
            state.linked("SYS"), int(state.runs.get("mistakes", 0)))
    games.get_node("Report/Ring/Partner").visible = not game.story.carrying_otto(game.record)


func _relay() -> void:
    var wait := ceili(state.runs.get("oc_cd", 0))
    if wait > 0:
        game.hud.hint("편집기 냉각    ·    %d초" % wait)
    elif not state.runs.get("relay_seen", false):
        game._say(Editions.relay, _begin_relay)
    else:
        _begin_relay()


func _begin_relay() -> void:
    state.runs.relay_seen = true
    game.save_now()
    game.lock_growth()
    press.open_relay(state.linked("SYS"),state.has("UI_GUIDE"))


# The final stamp belongs to the notebook. Do not ambush the player on
# the street after the credits or when opening only the route map.
func check_album() -> void:
    if zone < 0 or game.record.level != 7 or game.mode != game.Mode.BOOK or _mail > 0:
        return
    if state.runs.get("album", 0) != state.Album.WAITING:
        return
    game.notebook.suspend()
    _stamp_book = true
    game._say(Editions.finish, _begin_album)


func _begin_album() -> void:
    game.lock_growth()
    press.open_album()


func _pressed(album: bool, success: bool, errors: int, cards: PackedInt32Array) -> void:
    if album:
        state.runs.album = state.Album.CENTER if success else state.Album.ANGLED
        game.save_now()
    elif success:
        var previous: int = state.current_chain()
        var summary: String = state.relay_reward(cards,errors)
        if summary.is_empty():
            return
        summary += _resonance_bonus(previous)
        press.receipt(summary)
        _update()


func _after_press(album: bool, success: bool, skipped: bool) -> void:
    if album and _stamp_book:
        _stamp_book = false
        if skipped:
            game.return_to_book()
        else:
            game._say(Editions.caught if success else Editions.miss, game.return_to_book)
    elif skipped:
        game._field("P   누르는 동안 검열 첫날과 비교" if album else "")
    elif album:
        game._say(Editions.caught if success else Editions.miss)
    elif success:
        game._say(Editions.win)
    else:
        game._field("연쇄 역전    ·    G   다시 도전")


func overclock() -> void:
    var wait := ceili(state.runs.get("oc_cd",0.0))
    if wait > 0:
        game.hud.hint("편집기 냉각    ·    %d초" % wait)
        return
    game.lock_growth()
    var stage: int = state.runs.get("stage",1) if state.rank() >= 11 else 1
    _report_receipt = ""
    games.start_overclock(stage,state.linked("SYS"))


func _file_overclock(errors: int) -> void:
    _report_receipt = _earn("overclock", errors)
    game.save_now()


func racing() -> bool:
    return _games != null and _games.visible and _games.get_node("Overclock").visible


func _finish(kind: String, won: bool, errors: int) -> void:
    game._field()
    if not won:
        game.save_now()
        game.hud.hint("도전 종료    ·    재도전 가능")
    elif kind == "inspect" or _report_receipt:
        if not _report_receipt.is_empty():
            $Visuals.reward()
            announce(_report_receipt)
            _report_receipt = ""
    else:
        _pay(kind,errors)


func _earn(kind: String, errors: int, special := false, rescue := false, passive := false) -> String:
    var previous: int = state.current_chain()
    var precise: bool = kind == "patrol" and game.hero.precision_pickup()
    var chapter: int = 1 if zone == -1 else game.record.level
    var message: String = state.reward(kind, errors, special, chapter, precise, rescue, passive, kind == "mail" and _rings == 3)
    return message + _resonance_bonus(previous)


func _pay(kind: String, errors := 0, special := false, rescue := false, passive := false) -> void:
    var wanted := ""
    if kind=="patrol" and zone>=0 and _mail<=0 and state.research.project:
        var page: Resource=dossier.registry.requested()
        if page:
            var tool: String=dossier.registry.unmet(page)
            if tool and state.stamps<state.entry(tool).cost:
                wanted=tool
    var message := _earn(kind, errors, special, rescue, passive)
    $Visuals.reward()
    var return_to_desk: bool=not wanted.is_empty() and state.reason(wanted).is_empty()
    if kind == "mail":
        game.hud.notice.hide()
        $Overlay/Receipt.open(game,special,_elapsed,message)
    else:
        announce(message,restore_prompt(wanted) if return_to_desk else "")
    _update()
    if return_to_desk and not state.has("ECO_CALL"):
        var bench:=game.points.get_node_or_null("Desk") as Node2D
        if bench: _point_to_purchase(bench.global_position-Vector2(0,92))
    elif wanted:
        var more:=supply_for(wanted)
        if more: _point_to_purchase(more.source())


func announce(message: String, next_goal := "") -> void:
    game.hud.hint(message, _receipt_seconds(message), false, next_goal)


func _receipt_seconds(message: String) -> float:
    # A pickup may also complete a job, unlock an achievement and raise the
    # version. Count displayed characters, excluding spacing between columns.
    var letters := tr(message).replace(" ", "").length()
    var rate := 18.0 if TranslationServer.get_locale().begins_with("en") else 10.0
    return clampf(letters / rate, 2.4, max_receipt_seconds)


func _resonance_bonus(previous: int) -> String:
    if previous < 3 and state.current_chain() == 3 and state.resonance() >= 2 and _reopen_rift():
        return "   ·   균열 재생"
    return ""


# 3단에 처음 닿은 순간만 가장 먼 소진 지점을 되살린다.
# 발밑 자동 흡입, 비상 균열, 이동하지 않는 반복 수입은 제외한다.
func _reopen_rift() -> bool:
    var used := int(area.mask) & _regular_mask()
    var best := -1
    var distance := 170.0
    for i in 4:
        if not used & (1 << i):
            continue
        var gap: float = game.hero.position.distance_to(routes.get_child(i).position)
        if gap > distance:
            best = i
            distance = gap
    if best < 0:
        return false
    _guide_to(routes.get_child(best).position - Vector2(0,84))
    area.mask = int(area.mask) & ~(1 << best)
    area.delay = 0.0
    area.away = false
    return true


func _regular_mask() -> int:
    return 3 + (4 if state.has("ECO_STAMP") else 0) + (8 if state.has("ECO_ARCHIVE") else 0)


func _rescue_needed() -> bool:
    var needed: String = game.next_feature()
    if needed.is_empty() or state.rank() < 2:
        return false
    var item: Resource = state.entry(needed)
    return state.stamps < item.cost or state.rank() < item.level


func refresh() -> void:
    if not active:
        return
    $Visuals.refresh()
    $Prototype.refresh()
    _refresh_sites()


func _refresh_sites() -> void:
    _refresh_letter()
    _current = int(state.runs.get("question",-1))
    var unlocked: bool = state.rank() >= 2 and (zone >= 0 or game.book.found(3))
    var street: Node2D = game.world if zone < 0 else game.street
    var floor_y: float = street.get_node("Street/Floor" if zone < 0 else "Street/Ground").position.y
    $Rifts.visible = unlocked
    var mask := _regular_mask()
    var gold: int = area.gold if state.linked("GFX") else 0
    emergency = unlocked and _rescue_needed() and (int(area.mask) & 3) == 3
    for i in 5:
        var site := $Rifts.get_child(i)
        var bit := 1 << i
        var marker := routes.get_node("Reserve") if i == 4 and area.get("reserve", false) else routes.get_child(i)
        site.place_on(marker, street, floor_y)
        site.visible = emergency if i == 4 else (mask & bit) != 0 and (int(area.mask) & bit) == 0
        site.tint((gold & bit) != 0, i == 4, state.has("UI_GUIDE"), state.pixels())
    salvage.refresh()
    $Postbox.visible = (zone == 1 and state.has("SYS_PRESS")) or (zone == 0 and _mail > 0)
    if $Postbox.visible:
        var route := int(state.runs.get("route",0))
        var stop: Vector2 = $Routes/Dispatch.position if zone == 1 else $Routes.get_node("Mail%d" % route).position
        if route == 1 and zone == 0 and not state.has("MOV_WIRE"):
            stop.y = 772
        $Postbox.position = stop - Vector2(0,103)


func sync_bridge_rifts() -> void:
    for site in _rifts:
        site.update_bridge()


## 표시만 보행 중에 접는다. 걸으면서 누른 조사 키와 복원된 자동 회수는 그대로 작동한다.
func studying() -> bool:
    return game.hero.is_on_floor() and absf(game.hero.velocity.x) < 1.0


func _refresh_letter() -> void:
    _case = state.pending_case()
    if not is_instance_valid(_letter):
        return
    var calm: bool = game.hud.preferences != null and game.hud.preferences.values.motion
    for i in Archive.files.size():
        if zone in Archive.files[i].zones:
            var spent: bool = state.has("ACH_COUNTER%d" % (i+1))
            _letter.mount(i == _case and state.case_ready(i), spent, state.people_restored() and not calm)
            return


func _near_letter() -> bool:
    return _mail <= 0 and is_instance_valid(_letter) and _letter.nearby(game.hero) and not _story_priority()


func _read_letter() -> void:
    if state.case_ready(_case):
        game._say(Archive.files[_case].opening, _open_case.bind(_case))


func _open_case(number: int) -> void:
    if not state.case_ready(number):
        game._field()
        return
    game.lock_growth()
    redaction.open(state,number)


func _file_case(number: int) -> void:
    # 보상 창에서 종료해도 재지급하지 않는다. 미처 읽지 못한 증언은 다음 진입에 보여 준다.
    state.runs.unread_case = number + 1
    _update()


func _resume_case(number: int, won: bool) -> void:
    if won:
        read_testimony(number)
    else:
        game._field()
        game.save_now()


func read_testimony(number: int) -> void:
    game._say(Archive.files[number].ending, _read_done)


func _read_done() -> void:
    state.runs.erase("unread_case")
    game.save_now()
    game._field(game.goal())


func _story_priority(automatic := false) -> bool:
    if zone >= 0 and (game.roofs.nearby(game.hero) or game.film_site()):
        return true
    var spot: Node2D = game.world.nearby() if zone == -1 else game._nearest()
    if not spot:
        return false
    var id := String(spot.name)
    if id == "Desk" or id == "Bench":
        return true
    # A late magnet can reach into the edge of a witness, clue or exit.
    # Keep the local action on E while letting passive collection continue.
    if not automatic and zone >= 0 and id != "chest" and not game._prompt(spot).is_empty():
        return true
    if not automatic and zone == -1 and game._prompt(spot.name).begins_with("E "):
        return true
    if zone >= 0 and id in ["heat","diary"] and (state.has("ECO_ARCHIVE") or not state.has("MOV_WIRE")):
        return false
    return absf(spot.global_position.x - game.hero.position.x) < 88


func nearest() -> int:
    if not $Rifts.visible:
        return -1
    var radius := 107.0 if state.rank() >= 5 else 82.0
    if state.has("ANI_01"):
        radius *= state.CATALOG.motion_reach
    radius+=salvage.extra_reach()
    var center: Vector2 = game.hero.position - Vector2(0,84)
    for i in _rifts.size():
        var site := _rifts[i]
        if site.visible and site.position.distance_squared_to(center) < radius * radius and site.reachable(game.hero.global_position):
            return i
    return -1


func _automatic(i: int) -> bool:
    if state.linked("MOV") and (game.hero._dash_time>0 or _wire_collect):
        return true
    if not state.linked("ECO"):
        return false
    var d: float=$Rifts.get_child(i).global_position.distance_to(game.hero.global_position-Vector2(0,84))
    return d<70+salvage.extra_reach()*.45


func collect(i: int, passive := false) -> void:
    var site := $Rifts.get_child(i)
    if not $Rifts.visible or not site.visible or not site.reachable(game.hero.global_position):
        return
    salvage.lift(site.source())
    if i == 4:
        # 두 좌표는 씬에 두고 다음 위치만 구역 기록에 남긴다.
        area.reserve = not area.get("reserve", false)
    else:
        area.mask = int(area.mask) | (1 << i)
        if (int(area.mask) & _regular_mask()) == _regular_mask():
            area.delay = 45.0
            area.away = false
    var bonus := false
    if state.research.proved("ticket") and i!=4:
        var linked: int = int(state.runs.get("freight",0)) if state.current_chain()>0 else 0
        state.runs.freight=(linked+1)%3
        bonus=state.runs.freight==0
    _pay("patrol", 0, bonus or ((int(area.gold) & (1 << i)) != 0 and state.linked("GFX")), i == 4, passive and i!=4 and not _wire_collect and game.hero._dash_time<=0)


func _at_box() -> bool:
    return $Postbox.visible and game.hero.position.distance_to($Postbox.position + Vector2(0,103)) < 106


func _deliver() -> void:
    if zone == 1:
        if state.runs.get("mail_cd",0.0) > 0:
            game.hud.hint("기송관 냉각    ·    %d초" % ceili(state.runs.mail_cd))
            return
        _mail = 25.0
        _elapsed = 0.0
        _rank_time = _express_limit()
        await game.travel(0)
        if not is_inside_tree():
            return
        # A first visit opens the district intro or a pending testimony. The mail clock
        # only runs in FIELD, so let that dialogue play instead of clearing it.
        if game.mode in [game.Mode.BUSY, game.Mode.FIELD]:
            game._field()
        game.hero.position.x = MAIL_START
        _start_rings()
        salvage.reset_distance_origin()
        game.get_node("Detective/Follow").reset_smoothing()
        # A first visit can hold the field clock during the opening dialogue.
        _show_route()
        $Overlay/Clock.show()
    else:
        _mail = 0
        $Overlay/Clock.hide()
        _remove_rings()
        state.runs["thanks_%d" % DESTINATIONS[_recipient]] = 1
        _pay("mail",0,_express_on_time())


const MAIL_START := 600.0
var _elapsed := 0.0


func _start_rings() -> void:
    _remove_rings()
    _recipient = int(state.runs.get("route",0))
    _path = $Routes.get_node("Mail%d" % _recipient)
    _rings = 0
    _last_pass = game.hero.global_position + runner_center
    # 와이어 복원 전에는 지상에서 점프로 닿는 고리를 쓴다.
    var spare := &"High" if _path.has_node("Low") and not state.has("MOV_WIRE") else &"Low"
    for ring in _path.get_children():
        ring.visible = ring.name != spare


func _remove_rings() -> void:
    if is_instance_valid(_path):
        for ring in _path.get_children():ring.hide()
    _path = null


func _through_rings() -> void:
    if not is_instance_valid(_path):return
    var here: Vector2 = game.hero.global_position + runner_center
    for ring: Node2D in _path.get_children():
        if not ring.visible:continue
        var near := Geometry2D.get_closest_point_to_segment(ring.global_position, _last_pass, here)
        if near.distance_to(ring.global_position) > ring_reach:continue
        ring.hide()
        _rings += 1
        # A ring stretches a live S rank. It never brings an expired one back.
        if _express_on_time():_rank_time += ring_seconds
        _cue(&"fit" if _rings < 3 else &"restore")
    _last_pass = here


func take_thanks(district: int) -> String:
    var i := DESTINATIONS.find(district)
    if i < 0 or not state.runs.erase("thanks_%d" % district):return ""
    return mail_reply[i]


## 뛰어야 닿는 시간. 위층 우체통은 와이어를 타는 만큼 더 준다.
func _express_limit() -> float:
    var target: Vector2 = $Routes.get_node("Mail%d" % int(state.runs.get("route", 0))).position
    var limit: float = absf(target.x - MAIL_START) / state.CATALOG.express_speed
    if target.y < 700.0:
        limit += state.CATALOG.express_climb
    return limit + (state.CATALOG.motion_mail_seconds if state.has("ANI_02") else 0.0)


func _express_on_time() -> bool:
    return _elapsed <= _rank_time or is_equal_approx(_elapsed,_rank_time)


func _show_route() -> void:
    var dx: float = $Postbox.position.x-game.hero.position.x
    var arrow := "왼쪽" if dx < 0 else "오른쪽"
    if $Postbox.position.y < game.hero.position.y-200:
        arrow += " 위"
    $Overlay/Clock.position.y = 104 if game.hud.notice.visible else 34
    var rank := tr("일반 완료 가능")
    if _express_on_time():
        rank = tr("S등급 %.1f초 남음") % (ceilf(maxf(0.0,_rank_time-_elapsed)*10.0-0.0001)/10.0)
    $Overlay/Clock/Route.text = tr("%s · %.1f초 · %s %d m · %s · 고리 %d/3") % [tr(mail_to[_recipient]),ceilf(_mail*10.0-0.0001)/10.0,tr(arrow),absi(roundi(dx/state.CATALOG.METRE)),rank,_rings]


## A player-selected part can lead back to a visible seam. Do not create
## emergency income, retarget a delivery or point at an inaccessible deck.
func supply_for(part: String) -> Node2D:
    if zone<0 or not active or not part or not $Rifts.visible or _mail>0:
        return null
    var item: Resource=state.entry(part)
    if not item or state.has(part) or state.stamps>=item.cost or state.rank()<item.level:
        return null
    var best: Node2D
    var nearest_x:=INF
    for site in _rifts:
        if not site.visible or not site.on_pavement():
            continue
        var gap:=absf(site.global_position.x-game.hero.global_position.x)
        if gap<nearest_x:
            best=site
            nearest_x=gap
    return best


func restore_prompt(part: String) -> String:
    var key := "C   " if state.has("ECO_CALL") else workbench_hint()+"    ·    "
    return key+tr("%s 복원 가능") % tr(state.entry(part).title)


func supply_hint(part: String, site: Node2D) -> String:
    var shortfall: int=state.entry(part).cost-state.stamps
    var heading: String=game._heading(site)
    var at:=nearest()
    if at>=0 and site==_rifts[at] and not _story_priority():
        heading="E   "
    return heading+tr("우표 %d장 부족   ·   가까운 균열 수거") % shortfall+"   ·   "+tr(state.entry(part).title)


func _point_to_purchase(destination: Vector2) -> void:
    _guide_due=false
    if state.has("UI_GUIDE") and not (game.hud.preferences and game.hud.preferences.values.motion):
        _guide_to(destination)


func _guide_to(target: Vector2, entering := false) -> void:
    if zone >= 0:
        $Guide.fly(game.hero.position - Vector2(0,208),target,entering)


func _entrance_guide() -> void:
    _guide_due = false
    if _mail > 0: return
    var pinned: Resource=dossier.registry.requested() if state.research.project else null
    if pinned and not game.record.recipient_at(zone) and not game.record.waiting_at_bench():
        var source:=supply_for(dossier.registry.unmet(pinned))
        if source:
            _point_to_purchase(source.source())
            return
    var targets: Array[Vector2] = []
    if game.record.recipient_at(zone) > 0:
        targets.append(game.points.get_node("NPC/Icon").global_position)
    elif zone == 0 and game.record.waiting_at_bench():
        targets.append(game.points.get_node("Seat").global_position - Vector2(0,78))
    for id in ["a","b"]:
        if not game.has(id) and game._needs(id).is_empty():
            targets.append(game.points.get_node(id).global_position - Vector2(0,78))
    if targets.is_empty() and _rescue_needed():
        for site in _rifts:
            if site.visible and site.modulate.a > 0.0:
                targets.append(site.source())
    var best := INF
    var dest := Vector2.ZERO
    for point in targets:
        var distance: float = point.distance_to(game.hero.position)
        if distance < best and distance > 100.0:
            best = distance
            dest = point
    if is_finite(best):
        _guide_to(dest,game.entry_lit())


func field_tick(delta: float) -> void:
    if not active:
        return
    if is_instance_valid(suspect) and not suspect.noticed and _mail<=0.0:
        suspect.observe(self)
    if _trial and zone<0 and absf(game.hero.global_position.x - game.world.get_node("Spots/Gate").global_position.x)<540.0:
        tried("GFX_02")
    if _trial_due and _grace <= 0 and not game.hud.notice.visible and not (zone < 0 and game.world.looking_from_sill):
        _suggest_trial()
    if zone>=0 and dossier.registry.tracking and _mail<=0:
        _guide_due=false
        dossier.registry.trace_field()
    elif _guide_due:
        _entrance_guide()
    state.tick(delta)
    _grace = maxf(0.0,_grace-delta)
    salvage.field_tick(delta)
    $Visuals.chain_tick(salvage.catch_left)
    _clock += delta
    if state.reopens(area,_regular_mask()):
        area = _new_area()
        state.archive[str(zone)] = area
        refresh()
    if _mail > 0:
        _mail = maxf(0.0,_mail-delta)
        _elapsed = 25.0-_mail
        _through_rings()
        _show_route()
        if _mail == 0:
            _remove_rings()
            $Overlay/Clock.hide()
            refresh()
            game.hud.hint("배달 시간 초과    ·    중앙역에서 재출발 가능")
    var owl: Node2D = game.world.get_node("Owl") if zone == -1 else game.owl
    var offer := near_offer()
    var nearest_x: float = $Salvage/Shard.position.x - game.hero.position.x if $Salvage/Shard.visible else INF
    var looking: bool = studying() and (zone >= 0 or not game.world.looking_from_sill)
    for site in _rifts:
        if site.visible and site.modulate.a > 0.0:
            var offset: float = site.position.x - game.hero.position.x
            if absf(offset) < absf(nearest_x):
                nearest_x = offset
    if is_instance_valid(_letter) and _letter.visible and absf(_letter.position.x - game.hero.position.x) < absf(nearest_x):
        nearest_x = _letter.position.x - game.hero.position.x
    if $Postbox.visible and absf($Postbox.position.x-game.hero.position.x) < absf(nearest_x):
        nearest_x = $Postbox.position.x-game.hero.position.x
    $Pulse.visible = looking and state.linked("UI") and is_finite(nearest_x) and fmod(_clock,3) < 1
    if $Pulse.visible:
        $Pulse.position = owl.position + Vector2(72*signf(nearest_x),0)
        $Pulse.scale.x = signf(nearest_x)
        $Pulse.modulate.a = sin(PI * fmod(_clock,3))
    var site_id := nearest()
    var auto_rift := site_id != -1 and _automatic(site_id)
    var shard_in_range: bool = salvage.near_shard()
    var auto_shard: bool = shard_in_range and (state.linked("ECO") or (state.linked("MOV") and (game.hero._dash_time > 0 or _wire_collect)))
    var merge_pickup := false
    if _at_box():
        if looking or _mail > 0:
            game.hud.nearby("E   특급 배달 출발" if zone == 1 else "E   유리 도장함 배달", $Postbox.get_global_transform_with_canvas().origin - Vector2(0,134))
    elif _mail > 0:
        game.hud.prompt.hide()
        if auto_rift and not _story_priority(true):
            collect(site_id,true)
    elif looking and _near_letter():
        var file: Resource = Archive.files[_case]
        var action := "E   %s   ·   %s" % [file.field_action, file.title]
        if state.has("MOV_WIRE") and game._hook():
            action += "     F   와이어"
        game.hud.nearby(action, _letter.anchor())
    elif offer:
        if _grace <= 0:
            game.hud.nearby("E   부엉이 작업대  ·  우표 %d장" % state.stamps, owl.get_global_transform_with_canvas().origin - Vector2(0,80))
    elif shard_in_range and not _story_priority(auto_shard):
        if auto_shard:
            salvage.collect()
        elif salvage.catch_left > 0:
            merge_pickup = true
        elif looking:
            game.hud.nearby("E   미세 파편", $Salvage/Shard.get_global_transform_with_canvas().origin - Vector2(0,146))
    elif site_id != -1 and not _story_priority(auto_rift):
        var site := $Rifts.get_child(site_id)
        if auto_rift:
            collect(site_id,true)
        elif salvage.catch_left > 0:
            merge_pickup = true
        elif looking:
            game.hud.nearby("E   긴급 균열" if site_id == 4 else "E   균열 수거",site.get_global_transform_with_canvas().origin - Vector2(0,146))
    if salvage.catch_left > 0:
        if merge_pickup:
            game.hud.prompt.hide()
        _merge_catch = merge_pickup
        $Visuals/Patch/Catch/Text.assign("E","수거 + 급송 ×2" if merge_pickup else "하이파이브 ×2")
    _wire_collect = false
