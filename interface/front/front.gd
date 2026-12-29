extends CanvasLayer
signal closing

const Bindings := preload("res://interface/keys/bindings.gd")
const Paragraph := preload("res://interface/press/paragraph.gd")
const Pointer := preload("res://interface/keys/pointer.gd")
## This layer handles the desktop and menus. A paused child cannot consume a
## menu command. The running investigation still owns all gameplay and evidence.
const Journal := preload("res://case/journal.gd")
const Status := Journal.Status
const NOT_WAITING := -2
const WAIT_FOR_PRACTICE := -3
const DIRECTIONS := [&"left", &"right", &"up", &"crouch"]
enum Page { TITLE, PLAY, PAUSE, SAVE, LOAD, OPTIONS, GUIDE, NOTICES }

@export_group("종이와 잉크")
@export_range(0.05, 0.65, 0.01) var reveal_time := 0.22
@export_range(0.05, 0.65, 0.01) var transition_time := 0.24
@export_range(0.05, 0.35, 0.01, "suffix:s") var resume_time := 0.14
@export_range(0, 96, 1) var slide := 36.0
@export_range(0.4, 3.0, 0.1) var notice_time := 1.6
@export_range(0.1, 1.0, 0.05, "suffix:s") var save_notice_delay := 0.2
@export_group("확인창")
@export_range(0.15, 0.65, 0.01) var repeat_guard_seconds := 0.35
@export_range(4, 48, 1) var repeat_guard_radius := 20.0
@onready var prefs := $"../Preferences"
@onready var session := $"../Session"
@onready var rail := $Rail
@onready var items := $Rail/Items
@onready var folio := $Folio
@onready var saves := $Folio/Saves
@onready var options := $Folio/Options
@onready var controls := $Folio/Controls
@onready var notices := $Folio/Notices
@onready var dialog := $Dialog
@onready var story := $Locations
@onready var _rail_home: Vector2 = $Rail.position
@onready var _folio_home: Vector2 = $Folio.position
@onready var _dialog_home: Vector2 = $Dialog/Page.position
@onready var _loading_caption: String = $Transit/Card/Caption.text
@onready var _shade_tint: Color = $Shade.color

var directory := "user://"
var journal: RefCounted
var game: Node
var page := Page.TITLE:
    set(value):
        page = value
        # The loading guard owns input until the swap is complete. Shield
        # the new field, but let an open menu receive its first click.
        $Fade.mouse_filter = Control.MOUSE_FILTER_STOP if page == Page.PLAY else Control.MOUSE_FILTER_IGNORE
var _writing: Journal.Slot.Pending
var _quick: Journal.Slot.Pending
var _destination := -1
var _writing_notice_at := 0
var _after_write: Callable
var _refresh_after_write := false
var _action: Callable
var _before_dialog: Control
var _before_page: Control
var _motion: Tween
var _ink: Tween
var _prompt: Tween
var _prompt_ink: Tween
var _pad_answered := false
var _held_motion: Tween
var _held_button: BaseButton
var _held_slider: HSlider
var _notice: Tween
var _fade: Tween
var _closing := false
var _inspect_held := false
var _menu_directions := {}
var _window_keys: Dictionary[int, bool] = {}
var _last_notice := -60.0
var _held_position := Vector2.INF
var _last_click := Vector2.INF
var _opening_click := Vector2.INF
var _discard_release := false
var _click_guard := 0.0
var _click_frame := -1
var _changing := false
var _incoming: Node
var _retiring: Node
var _quit_after_load := false
var _requested := NOT_WAITING
var _waiting_records := {}
var _before_wait: Control
var _quiet := true
var _resume_on_cancel := false
var _protected := false
var _recheck := 0.0


func _ready() -> void:
    get_tree().auto_accept_quit = false
    get_window().close_requested.connect(_request_close)
    # Cancel the gesture before the OS or a controller emits its key-up.
    get_window().focus_exited.connect(_lost_focus)
    get_window().focus_entered.connect(_refresh_index, CONNECT_DEFERRED)
    journal = Journal.new(directory)
    journal.saved.connect(_auto_saved)
    journal.failed.connect(_save_failed)
    $Arrival.finished.connect(_ready_to_start)
    $Arrival.practice_ready.connect(_practice_ready)
    controls.practice_requested.connect(_practice)
    $Transit/Card/Cancel.pressed.connect(_cancel_start)
    options.configure(prefs)
    prefs.changed.connect(_preferences)
    prefs.write_failed.connect(_setting_failed)
    for button in find_children("*", "Button", true, false):
        if button.focus_mode != Control.FOCUS_NONE:
            button.gui_input.connect(_hover.bind(button))
            button.button_down.connect(_press_button.bind(button))
            button.focus_entered.connect(_focus_sound.bind(button))
            # A stationary pointer behind a new prompt must not paint a second ribbon.
            if button.theme_type_variation == &"Directory":
                button.focus_entered.connect(button.set_theme_type_variation.bind(&"Directory"))
                button.focus_exited.connect(button.set_theme_type_variation.bind(&"DirectoryIdle"))
                if not button.has_focus():
                    button.theme_type_variation = &"DirectoryIdle"
    $Rail/Items/Continue.pressed.connect(_continue_run)
    $Rail/Items/New.pressed.connect(_new_game)
    $Rail/Items/Save.pressed.connect(_show_page.bind(Page.SAVE))
    $Rail/Items/Load.pressed.connect(_show_page.bind(Page.LOAD))
    $Rail/Items/Manage.pressed.connect(_show_page.bind(Page.LOAD))
    $Rail/Items/Options.pressed.connect(_show_page.bind(Page.OPTIONS))
    $Rail/Items/Controls.pressed.connect(_show_page.bind(Page.GUIDE))
    $Rail/Notices.pressed.connect(_show_page.bind(Page.NOTICES))
    $Rail/Items/Return.pressed.connect(_ask_exit.bind(false))
    $Rail/Items/Quit.pressed.connect(_ask_exit.bind(true))
    Pointer.bind_action($Rail/Resume, _back)
    $Folio/Back.pressed.connect(_back)
    saves.picked.connect(_picked)
    saves.removal.connect(_remove)
    options.defaults_requested.connect(_ask_defaults)
    options.reset_keys_requested.connect(_ask_reset_keys)
    options.audition.connect(_sound.bind($Action))
    $Dialog/Page/Cancel.pressed.connect(_dismiss)
    $Dialog/Page/Accept.pressed.connect(_confirm)
    $Toast.hide()
    $Fade.hide()
    dialog.hide()
    _index()
    if prefs.slot.save_blocked or not prefs.slot.invalid_path.is_empty():
        _toast("설정 백업을 불러왔다." if prefs.slot.restored_from_backup else "설정 파일을 확인할 수 없다.")
    _quiet = false


func _preferences() -> void:
    $Postcard.moving(not prefs.values.motion)
    if prefs.values.motion:
        _end_reveal()
        _end_prompt()


func _hover(event: InputEvent, button: Button) -> void:
    # mouse_entered can precede the first motion or fire as a page slides
    # under a stationary pointer. Only follow a real, unpressed movement.
    if not event is InputEventMouseMotion or event.relative == Vector2.ZERO or event.button_mask:
        return
    if button.disabled or button.has_focus() or button.focus_mode == Control.FOCUS_NONE:
        return
    if page == Page.OPTIONS and options.bindings.target != KEY_NONE and not dialog.visible:
        return
    if _click_guard > 0.0 and _near_opening_click(button.get_global_transform_with_canvas() * event.position):
        return
    if button.is_visible_in_tree() and (not dialog.visible or dialog.is_ancestor_of(button)):
        button.grab_focus()


func _focus_sound(button: Button) -> void:
    if button.has_focus() and not _quiet and not _changing:
        _sound($Tick)


func _sound(player: AudioStreamPlayer) -> void:
    if game and not game.city and game.book.stage != game.Stage.NORMAL and game.book.growth.rank() < 2:
        return
    player.play()


func _process(delta: float) -> void:
    # A scanner may have held the autosave while the title opened.
    if _protected and page == Page.TITLE and not dialog.visible:
        _recheck += delta
        if _recheck >= 1.0:
            _recheck = 0.0
            _refresh_index()
    _click_guard = maxf(0.0, _click_guard - delta)
    if _quick and _quick.ready():
        _finish_quick()
    if _writing:
        if journal.finish_checkpoint(false):
            _finish_write()
        elif _writing_notice_at and Time.get_ticks_msec() >= _writing_notice_at:
            $Folio/Heading.text = "저장 중…"
            _writing_notice_at = 0
    if _requested != NOT_WAITING:
        var way: ColorRect = $Transit/Card/Way
        var route: ColorRect = $Transit/Card/Route
        var letter: TextureRect = $Transit/Card/Letter
        var end: float = $Arrival.PRACTICE_END if _requested == WAIT_FOR_PRACTICE else 1.0
        route.size.x = way.size.x * clampf($Arrival.fraction / end, 0, 1)
        letter.position.x = way.position.x + route.size.x - letter.size.x * 0.5
    if game and page == Page.PLAY and not get_tree().paused and not _closing:
        journal.seconds += delta


func select_confirmation(accept: bool) -> void:
    if dialog.visible:
        if accept and $Dialog/Page/Accept.visible:
            $Dialog/Page/Accept.grab_focus()
        else:
            $Dialog/Page/Cancel.grab_focus()


## Keep the choice and the button press in the order they reached this
## window. Replaying a pad button after a buffered key can reverse them.
func confirmation_input(code: int, from_pad := false) -> void:
    if _pad_answered or not dialog.visible:
        return
    var cancel := code == KEY_ESCAPE or (page == Page.PAUSE and code == KEY_F10)
    var activate := code in [KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_SPACE]
    if from_pad and (cancel or activate):
        # A buffered key in the same batch still belongs to the prompt.
        # Leave clicks, independent shortcuts and the next batch alone.
        _pad_answered = true
        set_deferred("_pad_answered", false)
    if cancel:
        _dismiss()
        return
    var focus := get_viewport().gui_get_focus_owner()
    if not focus or not dialog.is_ancestor_of(focus):
        select_confirmation(false)
    elif code in [KEY_W, KEY_UP, KEY_LEFT, KEY_A]:
        select_confirmation(false)
    elif code in [KEY_D, KEY_RIGHT, KEY_S, KEY_DOWN]:
        select_confirmation(true)
    elif code == KEY_TAB:
        select_confirmation(focus == $Dialog/Page/Cancel)
    elif activate and focus is Button and not focus.disabled:
        focus.pressed.emit()


func _lost_focus() -> void:
    # Moving focus off Accept also disarms a down-event. An up-event can
    # arrive after Alt+Tab, even on the same button that deletes a record.
    _release_button(true)
    select_confirmation(false)
    # A selection made before switching windows might now point at
    # another record. Keep a close request, drop other queued gestures.
    if _writing and _after_write != _close_after_write:
        _after_write = Callable()
    _held_position = Vector2.INF
    options.bindings.cancel()
    if page == Page.GUIDE and controls.practice.visible:
        controls.practice.release()
    _inspect_held = false
    for action in Bindings.ACTIONS.values():
        if Input.is_action_pressed(action):
            Input.action_release(action)
    if page == Page.PLAY and not _closing and not _changing and is_instance_valid(game):
        if prefs.values.focus_pause:
            pause_game()
        else:
            game.interrupt_input()
        game.resume_input(false)


func _refresh_index() -> void:
    if _writing:
        _refresh_after_write = true
        return
    if dialog.visible or _closing or _changing or _requested != NOT_WAITING:
        return
    if page in [Page.TITLE, Page.PAUSE]:
        _refresh_records()
    elif page in [Page.SAVE, Page.LOAD]:
        # Another window can replace or remove a record while the list is
        # open. Keep the selected slot if usable, or the Back button.
        var on_back: bool = $Folio/Back.has_focus()
        _refresh_load(saves.selected)
        if on_back and folio.visible:
            $Folio/Back.grab_focus()


func _refresh_records(entry: Dictionary = {}) -> bool:
    if entry.is_empty():
        # The pause page and its slot list see the same record in quick
        # succession. Reuse validation only when the files still match.
        entry = journal.inspect(Journal.AUTO, true)
    _protected = entry.status == Status.BLOCKED
    var access: int = journal.list_access(entry)
    var available := access == Journal.Access.LOAD
    var manage := access == Journal.Access.MANAGE
    var load_button: Button = $Rail/Items/Load
    var lost_focus: bool = (load_button.has_focus() and not available) or ($Rail/Items/Manage.has_focus() and not manage) or (
            not game and $Rail/Items/Continue.has_focus() and entry.state.is_empty())
    load_button.visible = not manage
    $Rail/Items/Manage.visible = manage
    load_button.disabled = not available
    load_button.focus_mode = Control.FOCUS_ALL if available else Control.FOCUS_NONE
    load_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if available else Control.CURSOR_ARROW
    $Rail/Items/Continue.visible = game != null or not entry.state.is_empty()
    if not game:
        if not $Arrival.done:
            $Arrival.warm_opening = entry.state.get("city", {}).is_empty()
        $Rail/Place.write("솔브릿지")
        if entry.status == Status.BLOCKED:
            $Rail/Place.write("자동 저장 기록 보호 중")
        elif entry.status == Status.DAMAGED:
            $Rail/Place.write("자동 저장 기록 손상")
        elif entry.status == Status.BACKUP:
            $Rail/Place.write("이전 백업으로 이어하기")
        elif not entry.state.is_empty():
            var info: Dictionary = journal.summary(entry)
            $Rail/Place.write("%d화   ·   %s" % [info.chapter, story.get_child(info.zone).region])
    if lost_focus and rail.visible:
        ($Rail/Items/Continue if $Rail/Items/Continue.visible else $Rail/Items/New).grab_focus()
    return available or manage


func _index(focus: Control = null, automatic: Dictionary = {}) -> void:
    _guard_transition()
    _changing = true
    var playing := is_instance_valid(game)
    page = Page.PAUSE if playing else Page.TITLE
    folio.hide()
    $Shade.visible = playing
    $Shade.color.a = 0.39
    $Postcard.visible = not playing
    $Rail/Lettering.visible = not playing
    $Rail/Place.visible = not playing
    $Rail/Stopped.visible = playing
    $Rail/Resume.visible = playing
    $Rail/Notices.visible = not playing
    $Rail/Items/New.visible = not playing
    $Rail/Items/Return.visible = playing
    $Rail/Items/Save.visible = playing
    $Rail/Items/Continue.text = "계속하기" if playing else "이어하기"
    rail.show()
    _refresh_records(automatic)
    if playing:
        var zone: int = game.city.zone if game.city else 0
        var chapter: int = mini(game.city.record.level + 1, 7) if game.city else 1
        var progress = game.city.state if game.city else game.book.growth
        $Rail/Stopped/Street.text = "%d화   ·   %s" % [chapter, story.get_child(zone).region]
        $Rail/Stopped/Progress.text = "게임 Lv. %d     복원  %d / %d" % [
            progress.rank(), progress.count_branch(""), progress.upgrades.size()]
        if not game.city and game.book.stage == game.Stage.NORMAL:
            $Rail/Stopped/Progress.text = "첫 의뢰   ·   3번 운송구"
        # 쉬었다 돌아와도 할 일을 바로 떠올리게 현재 목표를 함께 적는다.
        var aim: String = game.city.goal() if game.city else game._hint()
        if aim.begins_with("A   "): aim = "왼쪽   ·   " + aim.substr(4)
        elif aim.begins_with("D   "): aim = "오른쪽   ·   " + aim.substr(4)
        aim = tr(aim)
        $Rail/Stopped/Goal.text = Paragraph._layout($Rail/Stopped/Goal, " ".join(aim.split(" ", false)), 0.0, 19)
    else:
        if not $Postcard/Score.playing:
            $Postcard/Score.play()
        $Postcard.moving(not prefs.values.motion)
    if not focus or not focus.is_visible_in_tree() or focus.focus_mode == Control.FOCUS_NONE:
        focus = $Rail/Items/Continue if $Rail/Items/Continue.visible else $Rail/Items/New
    focus.grab_focus()
    _reveal(rail, _rail_home, Vector2.LEFT)
    _changing = false


func _show_page(next: Page) -> void:
    var automatic := {}
    if next == Page.LOAD:
        automatic = journal.inspect(Journal.AUTO, true)
        if not _refresh_records(automatic):
            return
    if next == Page.SAVE:
        var reason: String = game.save_reason()
        if not reason.is_empty():
            _tell("저장하기", reason)
            return
        saves.resume_at_gate = game.city != null and game.city.street_position(true).is_empty()
    _guard_transition()
    _changing = true
    _before_page = get_viewport().gui_get_focus_owner()
    page = next
    rail.hide()
    $Shade.show()
    $Shade.color.a = 0.68
    $Folio/Heading.text = {Page.SAVE:"저장하기", Page.LOAD:"기록 관리" if $Rail/Items/Manage.visible else "불러오기", Page.OPTIONS:"설정",
            Page.GUIDE:"조작 안내", Page.NOTICES:"라이선스"}[page]
    saves.visible = next in [Page.SAVE, Page.LOAD]
    options.visible = next == Page.OPTIONS
    controls.visible = next == Page.GUIDE
    notices.visible = next == Page.NOTICES
    folio.show()
    match page:
        Page.SAVE, Page.LOAD: saves.populate(journal, story, page == Page.SAVE, -1, automatic)
        Page.OPTIONS: options.open()
        Page.GUIDE: controls.switch(0)
        Page.NOTICES: notices.read(0)
    _reveal(folio, _folio_home, Vector2.DOWN)
    _changing = false


func _back() -> void:
    if _writing:
        # Back cancels the next click, never the write already on disk.
        # An explicit request to quit the game takes precedence over both.
        if _after_write != _close_after_write:
            _after_write = _back
        return
    if dialog.visible:
        _dismiss()
    elif page == Page.GUIDE and controls.practice.visible:
        controls.end_practice()
    elif page == Page.PAUSE:
        _unpause()
    elif page == Page.TITLE:
        _ask_exit(true)
    elif page != Page.PLAY:
        prefs.flush()
        _index(_before_page)


func pause_game(automatic: Dictionary = {}) -> void:
    if page != Page.PLAY or not game or _closing or _changing:
        return
    _hide_toast()
    _release_button(true)
    _held_position = Vector2.INF
    # A held comparison can already have paused the world. Give the pause
    # menu exclusive input before opening a failed-save confirmation.
    _inspect_held = Input.is_action_pressed(&"inspect")
    game.interrupt_input()
    get_tree().paused = true
    _index(null, automatic)


func _unpause() -> void:
    _guard_transition()
    _end_reveal()
    rail.hide()
    $Shade.hide()
    _hide_toast()
    page = Page.PLAY
    _release_directions(false)
    get_tree().paused = false
    game.resume_input(_inspect_held)


func _continue_run() -> void:
    if game:
        _unpause()
    else:
        _start(0)


func _new_game() -> void:
    var record: Dictionary = journal.inspect(Journal.AUTO, true)
    if record.status == Status.BLOCKED:
        _tell("기록 보호", "새 버전의 기록이거나 저장 폴더에 접근할 수 없다.\n자동 저장 기록을 보호하기 위해 시작을 멈췄다.")
    elif record.status == Status.EMPTY:
        _start(-1)
    else:
        _ask_record(Journal.AUTO, record, "새로 시작", "자동 저장만 바뀐다. 수동 저장과 빠른 저장은 유지된다.",
                "처음부터", _start.bind(-1))


func _wait_for(index: int) -> void:
    _guard_transition()
    _requested = index
    _before_wait = get_viewport().gui_get_focus_owner()
    $Transit/Card/Caption.text = "조작 연습" if index == WAIT_FOR_PRACTICE else _loading_caption
    $Transit.show()
    $Transit/Card/Cancel.grab_focus()


func _practice() -> void:
    if $Arrival.actor:
        controls.begin_practice($Arrival.actor)
    elif $Arrival.fraction < $Arrival.PRACTICE_END:
        _wait_for(WAIT_FOR_PRACTICE)
    else:
        _tell("게임을 열 수 없다", "게임 파일을 확인해야 한다.")


func _practice_ready() -> void:
    if _requested == WAIT_FOR_PRACTICE:
        _cancel_start()
        _practice()


func _cancel_start() -> void:
    _guard_transition()
    _requested = NOT_WAITING
    _waiting_records = {}
    $Transit.hide()
    if is_instance_valid(_before_wait) and _before_wait.is_visible_in_tree():
        _before_wait.grab_focus()


func _ready_to_start() -> void:
    if _requested != NOT_WAITING:
        var index := _requested
        var expected := _waiting_records
        _cancel_start()
        if _unchanged(expected):
            _start(index)
    # Cancelling or replacing a record during the read keeps the town.
    if game and game.city and not _changing:
        $Arrival.leave_opening()


func _start(index: int) -> void:
    if _closing or _changing:
        return
    var ok := false
    if $Arrival.done and $Arrival.town:
        if index < 0:
            ok = $Arrival.can_enter() and journal.begin()
        else:
            ok = journal.resume(index, $Arrival.can_enter)
    if not $Arrival.done:
        _waiting_records = _watch_records(maxi(index, Journal.AUTO))
        _wait_for(index)
        return
    if not $Arrival.town or (not ok and $Arrival.opening_failed):
        _tell("게임을 열 수 없다", "게임 파일을 확인해야 한다.")
        return
    if not ok and index < 0:
        _tell("저장하지 못했다", "저장 폴더와 남은 공간을 확인한 뒤 다시 시도한다.")
        return
    if not ok:
        _tell("기록을 열 수 없다", "기록의 버전과 저장 폴더를 확인해야 한다.\n현재 진행은 그대로 유지한다.")
        return
    _guard_transition()
    _changing = true
    prefs.flush()
    _hide_toast()
    _end_reveal()
    # Only the committed record determines which street to enter, including
    # a backup or a legacy save migrated by resume().
    var main: PackedScene = $Arrival.scene if journal.current.city.is_empty() else $Arrival.town
    var replacing := game != null
    var staged := replacing or index >= 0
    if staged:
        # Continue can be just as heavy as loading over an existing run.
        # Keep the title or menu visible until the chosen street is ready.
        get_tree().paused = true
        if replacing or index > 0:
            _cover_load()
    if replacing:
        if page == Page.PLAY:
            page = Page.PAUSE
        $Shade.show()
        $Shade.color.a = 1.0
        await get_tree().process_frame
        var started := Time.get_ticks_usec()
        _release_game(false)
        # A low frame rate leaves room for both tasks if detaching was
        # cheap. Keep the separate frame for larger teardowns and fast draws.
        var slow_frames := (Engine.max_fps > 0 and Engine.max_fps <= 33) or get_process_delta_time() >= 0.03
        if not slow_frames or Time.get_ticks_usec() - started > 8500:
            await get_tree().process_frame
        _retiring.growth.queue_free()
    _incoming = main.instantiate()
    _incoming.bind_journal(journal, staged)
    if staged:
        await get_tree().process_frame
    game = _incoming
    _incoming = null
    _last_notice = journal.seconds
    game.entered_city.connect($Arrival.leave_opening, CONNECT_ONE_SHOT)
    session.add_child(game)
    var entering_street: bool = staged and game.city != null
    if entering_street:
        if _retiring:
            _retiring.hud.queue_free()
        await get_tree().process_frame
    if _retiring:
        _retiring.free()
        _retiring = null
    if entering_street:
        game.city.enter_street()
    $Postcard/Score.stop()
    $Postcard.hide()
    rail.hide()
    $Shade.hide()
    $Shade.color = _shade_tint
    folio.hide()
    page = Page.PLAY
    get_tree().paused = false
    _changing = false
    if _quit_after_load:
        _leave(true, true)
        return
    if staged:
        _release_directions(true)
        game.resume_input(false)
    _transition(staged)
    # Focus can leave the title while the loading card is still up.
    if prefs.auto_pause_needed():
        pause_game()
    if journal.recovered:
        _toast("이전 백업에서 복구했다.")


func _exit_tree() -> void:
    _finish_quick(false)
    if _writing:
        journal.finish_checkpoint()
    if _incoming:
        _incoming.free()
    if _retiring:
        _retiring.free()


func _release_game(resume := true) -> void:
    _finish_quick(false)
    if game:
        game.stop_audio()
        session.remove_child(game)
        if resume:
            game.queue_free()
        else:
            # Already off the tree and unable to write or receive input.
            # Drop the investigation pages first. Releasing every visited
            # panel together can stall a late-game reload. The remaining
            # layers retire alongside construction, with no extra waits.
            _retiring = game
            game.growth.dossier.queue_free()
        game = null
    if resume:
        get_tree().paused = false


func _slot_name(index: int) -> String:
    if index == Journal.AUTO:
        return "자동 저장"
    return "빠른 저장" if index == Journal.QUICK else "%02d번 기록" % index


func _save_part() -> Dictionary:
    if game.city:
        return game.city.record.snapshot(game.city.street_position(true))
    return game.book.snapshot(game.hero.position.x, game.hero.facing)


func _quick_save() -> void:
    var reason: String = game.save_reason()
    if not reason.is_empty():
        _toast(reason)
        return
    _quick = journal.queue_quick_save(_save_part(), game.city != null)
    if not _quick:
        _toast("빠른 저장에 실패했다. 기록과 저장 폴더를 확인한다.")


func _finish_quick(notify := true) -> bool:
    if not _quick:
        return true
    # Inspecting the list may already have joined the writer. Always use
    # the result of this specific key press, even if the player moved.
    var job := _quick
    journal.finish_quick()
    _quick = null
    if not notify:
        return job.committed
    if job.committed:
        if page == Page.PAUSE and $Rail/Items/Load.disabled:
            _refresh_records()
        if not _changing and not dialog.visible and page in [Page.PLAY, Page.PAUSE]:
            _saved_notice("빠른 저장 완료", job.snapshot.city)
        return true
    match journal.inspect(Journal.QUICK).status:
        Status.DAMAGED:
            _toast("손상된 빠른 저장 기록을 불러오기에서 먼저 지운다." if journal.can_load() else
                    "손상된 빠른 저장 기록을 기록 관리에서 먼저 지운다.")
        Status.BLOCKED:
            _toast("빠른 저장 기록이 보호되어 있다. 파일 버전과 저장 폴더를 확인한다.")
        _:
            _toast("빠른 저장에 실패했다. 기록과 저장 폴더를 확인한다.")
    return false


func _saved_notice(message: String, town: Dictionary) -> void:
    if not town.is_empty():
        var detail := tr("현재 위치를 저장했다.") if town.has("street") else tr("불러오면 구역 입구에서 시작한다.")
        message = tr(message) + "   ·   " + detail
    _toast(message)


func _quick_load() -> void:
    # An F9 delivered with F5 must never offer a previous, stale mark
    # as if the failed write had just succeeded.
    if not _finish_quick():
        return
    var record: Dictionary = journal.inspect(Journal.QUICK, true)
    if record.state.is_empty():
        match record.status:
            Status.BLOCKED:
                _toast("빠른 저장 기록이 보호되어 있다. 파일 버전과 저장 폴더를 확인한다.")
            Status.DAMAGED:
                _toast("빠른 저장 기록이 손상됐고 복구할 백업이 없다.")
            _:
                _toast("불러올 빠른 저장 기록이 없다.")
        return
    var automatic: Dictionary = journal.inspect(Journal.AUTO, true)
    if automatic.status == Status.BLOCKED:
        _toast("자동 저장 기록이 보호되어 있어 불러올 수 없다.")
        return
    if page == Page.PLAY:
        pause_game(automatic)
        _resume_on_cancel = true
    _ask_load(Journal.QUICK, record, automatic)


func _current_card(index: int) -> Dictionary:
    if page not in [Page.SAVE, Page.LOAD] or index < 0 or index >= saves.entries.size():
        return {}
    var shown: Dictionary = saves.entries[index]
    var record: Dictionary = journal.inspect(index, true)
    if record.status != shown.status or record.state != shown.state or record.revision != shown.revision:
        _record_changed()
        return {}
    return record if record.status != Status.BLOCKED else {}


func _picked(index: int) -> void:
    if _writing:
        if index != _destination:
            _defer_until_saved(_picked.bind(index))
        return
    var record := _current_card(index)
    if record.is_empty():
        return
    # Loading or saving another slot replaces Auto too. A change since the
    # list was drawn matters even when the player chose an empty destination.
    if index != Journal.AUTO:
        if saves.entries[Journal.AUTO].status == Status.BLOCKED:
            _tell("저장하지 못했다", "기록의 버전과 저장 폴더를 확인해야 한다.\n현재 진행은 그대로 유지한다.")
            return
        if not _unchanged({Journal.AUTO:saves.entries[Journal.AUTO].revision}):
            return
    if page == Page.SAVE:
        if index < 1 or index > Journal.COUNT:
            return
        if record.status == Status.EMPTY:
            _save_as(index, _watch_records(index))
        else:
            _record_prompt(record, "%02d번 기록에 덮어쓰기" % index, "이 칸의 기록을 현재 진행으로 덮어쓴다.",
                    "덮어쓰기", _save_as.bind(index, _watch_records(index)))
    elif page == Page.LOAD:
        if record.state.is_empty():
            _refresh_load()
            return
        if index == 0 and not game:
            _start(0)
            return
        _ask_load(index, record, saves.entries[Journal.AUTO])


func _ask_load(index: int, record: Dictionary, automatic: Dictionary) -> void:
    var warning := "자동 저장 기록은 이 시점으로 바뀐다." if index > 0 else "마지막 저장 이후의 진행은 사라진다."
    _ask_record(index, record, _slot_name(index) + " 불러오기", warning, "불러오기", _start.bind(index), automatic)


func _shown_revision(index: int) -> Dictionary:
    if page in [Page.SAVE, Page.LOAD] and not saves.entries.is_empty():
        return saves.entries[index].revision
    return journal.revision(index)


func _watch_records(index: int) -> Dictionary:
    var expected := {index:_shown_revision(index)}
    if index != Journal.AUTO:
        expected[Journal.AUTO] = _shown_revision(Journal.AUTO)
    return expected


func _unchanged(expected: Dictionary) -> bool:
    for index: int in expected:
        if journal.revision(index) != expected[index]:
            _record_changed()
            return false
    return true


func _record_changed() -> void:
    _refresh_index()
    _tell("저장 기록 변경", "확인하던 저장 기록이 바뀌어 작업을 취소했다.\n현재 기록을 확인한 뒤 다시 선택한다.")


func _ask_record(index: int, record: Dictionary, title: String, warning: String, yes: String,
        action: Callable, automatic: Dictionary = {}) -> void:
    # Opening Pause can take long enough for a sync to replace either file.
    # Confirm the generations already read, never a newer pair at dialog time.
    var expected := {index:record.revision}
    if index != Journal.AUTO and not automatic.is_empty():
        expected[Journal.AUTO] = automatic.revision
    _record_prompt(record, title, warning, yes, func():
        if _unchanged(expected):
            action.call()
    )


func _record_prompt(record: Dictionary, title: String, warning: String, yes: String, action: Callable) -> void:
    var heading := tr(title)
    if record.status == Status.BACKUP:
        heading += "   " + tr("·   백업")
    var location := tr("손상된 기록")
    if not record.state.is_empty():
        var info: Dictionary = journal.summary(record)
        location = tr("%d화   %s") % [info.chapter, tr(story.get_child(info.zone).region)]
        location += "    ·    " + info.date
    _ask(heading, location + "\n" + tr(warning), yes, action)


func _save_as(index: int, expected: Dictionary) -> void:
    var reason: String = game.save_reason()
    if not reason.is_empty():
        _tell("저장하기", reason)
        return
    _guard_transition()
    _writing = journal.queue_manual_save(index, _save_part(), game.city != null, expected)
    if not _writing:
        _tell("저장하지 못했다", "저장 폴더와 남은 공간을 확인한 뒤 다시 시도한다.")
        return
    _destination = index
    _writing_notice_at = Time.get_ticks_msec() + roundi(save_notice_delay * 1000.0)
    saves.cards[index].grab_focus()


## Navigation stays live. If the next command depends on these files, keep
## one explicit activation until the result is known. A failure always wins.
func _defer_until_saved(action: Callable) -> void:
    if not _after_write.is_valid():
        _after_write = action


func _finish_write() -> void:
    var job := _writing
    var index := _destination
    var next := _after_write
    var refresh := _refresh_after_write
    _writing = null
    _destination = -1
    _after_write = Callable()
    _refresh_after_write = false
    if not _writing_notice_at:
        $Folio/Heading.text = "저장하기"
    if job.manual.changed and not job.committed:
        _record_changed()
        return
    if not job.committed:
        _refresh_index()
        _tell("저장하지 못했다", "저장 폴더와 남은 공간을 확인한 뒤 다시 시도한다.")
        return
    if not job.manual.written:
        _refresh_index()
        _tell("수동 저장 실패", "현재 진행은 자동 저장에 남았다.\n다른 칸을 선택하거나 잠시 후 다시 시도한다.")
        return
    if refresh:
        _refresh_index()
    else:
        saves.refresh_saved(index, job.manual.cards)
    _saved_notice(tr("%02d번에 저장했다.") % index, job.snapshot.city)
    if next.is_valid():
        next.call()


func _remove(index: int) -> void:
    if _writing:
        _defer_until_saved(_remove.bind(index))
        return
    var record := _current_card(index)
    if record.is_empty() or record.status == Status.EMPTY:
        return
    _ask_record(index, record, _slot_name(index) + " 지우기", "기록과 백업을 함께 지운다. 되돌릴 수 없다.",
            "지우기", _erase.bind(index))


func _refresh_load(index := -1) -> void:
    var automatic := {}
    if page == Page.LOAD:
        automatic = journal.inspect(Journal.AUTO, true)
        if not _refresh_records(automatic):
            _index(null, automatic)
            return
        $Folio/Heading.text = "기록 관리" if $Rail/Items/Manage.visible else "불러오기"
    saves.populate(journal, story, page == Page.SAVE, index, automatic)


func _erase(index: int) -> void:
    var removed: bool = journal.erase(index)
    _refresh_load(index)
    if removed:
        _toast(_slot_name(index) + " 삭제 완료")
    else:
        _tell("지울 수 없다", "기록이 보호되어 있거나 저장 폴더에 접근할 수 없다.")


func _ask_defaults() -> void:
    _ask("기본 설정으로", "조작키를 포함한 모든 설정을 처음 값으로 되돌린다.\n조사 기록은 그대로 남는다.",
            "되돌리기", prefs.reset_defaults)


func _ask_reset_keys() -> void:
    if options.bindings.editing_pad:
        _ask("패드 조작 초기화","패드 버튼만 기본값으로 되돌린다.\n키보드 설정과 조사 기록은 그대로 남는다.","되돌리기",prefs.reset_pad)
        return
    _ask("키 설정 초기화", "조작키만 처음 값으로 되돌린다.\n다른 설정과 조사 기록은 그대로 남는다.",
            "되돌리기", prefs.reset_keys)


func _ask_exit(quit: bool) -> void:
    var label := "게임 종료" if quit else "메인 메뉴로"
    var body := "게임을 종료한다."
    if game:
        body = "현재 진행을 자동으로 저장한다."
        if not game.save_reason().is_empty():
            body += "\n대화나 장치 조작은 중간부터 이어지지 않는다."
    _ask(label, body, "종료" if quit else "메인 메뉴로", _leave.bind(quit))


func _close_after_write() -> void:
    _leave(true, true)


func _request_close() -> void:
    if _closing:
        return
    if _writing:
        # The paused snapshot already includes this exact instant. Only
        # close when both copies succeeded, without rotating it again.
        _after_write = _close_after_write
        return
    if _changing:
        # The autosave was already committed. The outgoing game must never
        # checkpoint its old progress into the newly selected journal.
        _quit_after_load = true
        return
    if _requested != NOT_WAITING:
        _cancel_start()
    if dialog.visible:
        _dismiss()
    _leave(true)


func _leave(quit: bool, without_save := false) -> void:
    if _closing:
        return
    if game and not without_save and not game.checkpoint():
        if page == Page.PLAY:
            pause_game()
        _ask("저장하지 못했다", "마지막 기록 이후 진행이 사라진다.\n취소하면 게임으로 돌아갈 수 있다.",
                "저장 없이 종료" if quit else "저장 없이 이동", _leave.bind(quit, true))
        return
    prefs.flush()
    # Report a failed F5 while the game is still open. Asking again leaves.
    if not without_save and not _finish_quick():
        return
    _hide_toast()
    _release_game()
    if not quit:
        _index()
        _transition()
        return
    _closing = true
    closing.emit()
    $Postcard/Score.stop()
    $Action.stop()
    $Tick.stop()
    var deadline := Time.get_ticks_msec() + 110
    await $Arrival.shutdown()
    while Time.get_ticks_msec() < deadline:
        await get_tree().process_frame
    get_tree().quit()


func _tell(heading: String, body: String) -> void:
    _ask(heading, body, "", Callable())


func _ask(heading: String, body: String, yes: String, action: Callable) -> void:
    _guard_transition()
    options.bindings.cancel()
    _before_dialog = get_viewport().gui_get_focus_owner()
    _action = action
    _hide_toast()
    $Dialog/Page/Title.text = heading
    $Dialog/Page/Body.text = body
    $Dialog/Page/Accept.visible = action.is_valid()
    $Dialog/Page/Accept.text = yes
    $Dialog/Page/Cancel.text = "취소" if action.is_valid() else "확인"
    $Dialog/Page/Cancel.position.x = 113.0 if action.is_valid() else 276.0
    dialog.show()
    $Dialog/Page/Cancel.grab_focus()
    _end_prompt()
    if not prefs.values.motion:
        _prompt = _slide_in($Dialog/Page, _dialog_home, Vector2.DOWN)
        _prompt_ink = _fade_in($Dialog/Page, 0.1, 0.8)


func _end_prompt() -> void:
    if _prompt:
        _prompt.kill()
    if _prompt_ink:
        _prompt_ink.kill()
    $Dialog/Page.position = _dialog_home
    $Dialog/Page.modulate.a = 1.0


func _dismiss(refresh := true) -> void:
    _guard_transition()
    _action = Callable()
    dialog.hide()
    _end_prompt()
    if is_instance_valid(_before_dialog) and _before_dialog.is_visible_in_tree():
        _before_dialog.grab_focus()
    if _resume_on_cancel:
        _resume_on_cancel = false
        _unpause()
    elif refresh:
        _refresh_index()


func _confirm() -> void:
    var action := _action
    _resume_on_cancel = false
    # A confirmed action checks the live revisions itself. Refreshing the
    # outgoing menu here would open and decode the same files yet again.
    _dismiss(false)
    if action.is_valid():
        action.call()


func _setting_failed() -> void:
    _toast("설정을 저장할 수 없다.")


func _save_failed() -> void:
    if page == Page.PLAY or _changing:
        _toast("자동 저장에 실패했다. 저장 폴더와 남은 공간을 확인한다.")


func _auto_saved() -> void:
    if _changing or page != Page.PLAY or not game or journal.seconds - _last_notice < 20:
        return
    _last_notice = journal.seconds
    _toast("자동 저장")


func _hide_toast() -> void:
    if _notice:
        _notice.kill()
    $Toast.hide()


func _toast(line: String) -> void:
    _hide_toast()
    $Toast/Text.text = line
    var width := maxf(242.0, $Toast/Text.get_minimum_size().x + 119.0)
    $Toast.size.x = width
    $Toast.position.x = 1558.0 - width
    $Toast/Text.size.x = width - 117
    $Toast.show()
    $Toast.modulate.a = 1.0
    _notice = create_tween()
    # 저장 실패처럼 할 일이 적힌 알림은 읽을 만큼 띄운다.
    var rate := 18.0 if TranslationServer.get_locale().begins_with("en") else 10.0
    _notice.tween_interval(maxf(notice_time, tr(line).replace(" ", "").length() / rate))
    _notice.tween_property($Toast, "modulate:a", 0.0, 0.16)
    _notice.tween_callback($Toast.hide)


func _end_reveal() -> void:
    if _motion:
        _motion.kill()
    if _ink:
        _ink.kill()
    rail.position = _rail_home
    folio.position = _folio_home
    rail.modulate.a = 1.0
    folio.modulate.a = 1.0


func _reveal(panel: Control, home: Vector2, way: Vector2) -> void:
    _end_reveal()
    if prefs.values.motion:
        return
    _motion = _slide_in(panel, home, way)
    _ink = _fade_in(panel, 0.3, 0.75)


func _slide_in(panel: Control, home: Vector2, way: Vector2) -> Tween:
    var move := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    move.tween_property(panel,"position",home,reveal_time).from(home + way * slide)
    return move


func _fade_in(panel: Control, from: float, duration: float) -> Tween:
    var ink := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    ink.tween_property(panel,"modulate:a",1.0,reveal_time * duration).from(from)
    return ink


func _cover_load() -> void:
    # Carry the question's dimming through the existing preparation frames.
    # Otherwise the paper underneath flashes white before the new street.
    if _fade:
        _fade.kill()
    $Fade.modulate.a = $Dialog/Shade.color.a
    $Fade.show()
    if not prefs.values.motion:
        _fade = create_tween()
        _fade.tween_property($Fade, "modulate:a", 0.95, resume_time * 0.5)


func _transition(resuming := false) -> void:
    if _fade:
        _fade.kill()
    if prefs.values.motion:
        $Fade.hide()
        return
    var initial: float = $Fade.modulate.a if resuming and $Fade.visible else 0.95
    $Fade.show()
    _fade = create_tween()
    if resuming:
        _fade.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
    _fade.tween_property($Fade,"modulate:a",0.0,resume_time if resuming else transition_time).from(initial)
    _fade.tween_callback($Fade.hide)


func _guard_transition() -> void:
    # A keyboard command may complete an action while its mouse button is
    # still down. The eventual release must not run it a second time.
    if _held_button or _held_slider:
        _release_button(true)
    var from_mouse := _click_frame == Engine.get_process_frames()
    _opening_click = _last_click if from_mouse else Vector2.INF
    _click_guard = repeat_guard_seconds if from_mouse else 0.0


func _near_opening_click(point: Vector2) -> bool:
    return point.distance_squared_to(_opening_click) <= repeat_guard_radius * repeat_guard_radius


# A moving sheet can slide its edge out from under a stationary press.
# Keep its hit rectangles still until release. The ink continues to appear.
func _press_button(button: Button) -> void:
    if _held_position == Vector2.INF:
        return
    _held_button = button
    var movement := _prompt if dialog.visible else _motion
    if movement and movement.is_running():
        movement.pause()
        _held_motion = movement


func _release_button(cancel := false) -> void:
    if _held_motion and _held_motion.is_valid():
        _held_motion.play()
    _held_motion = null
    var button := _held_button
    _held_button = null
    _held_slider = null
    if not cancel or not is_instance_valid(button):
        return
    if button.focus_mode == Control.FOCUS_NONE:
        # Focusless field controls need to abandon their native press without
        # changing the current toggle selection.
        if not button.disabled:
            button.disabled = true
            button.disabled = false
        return
    if not button.has_focus():
        return
    # Losing focus disarms the native press without consuming the release.
    button.release_focus()
    if dialog.visible:
        $Dialog/Page/Cancel.grab_focus()
    elif button.is_visible_in_tree() and not button.disabled:
        button.grab_focus()


func _repeat_click(event: InputEventMouseButton) -> bool:
    # A release can arrive at a new position without a final motion event.
    # Check the actual release point, even when the engine still shows hover.
    var outside := is_instance_valid(_held_button) and not Pointer.contains(_held_button, event.position)
    if not event.pressed and not outside and not event.position.is_equal_approx(_held_position):
        var returned := is_instance_valid(_held_button) and not Pointer.contains(_held_button, _held_position)
        var slid := is_instance_valid(_held_slider) and _held_slider.editable and _held_slider.is_visible_in_tree()
        if returned or slid:
            _held_position = event.position
            Pointer.finish_drag(get_viewport(), event)
            return true
    _release_button(event.pressed or outside)
    # A page can replace a button with another target under the cursor.
    # Protect both directions (Save -> empty slot, Cancel -> Delete). A
    # deliberate press elsewhere, or the first pair back in play, ends it.
    if event.pressed:
        _held_position = event.position
        _discard_release = (_click_guard > 0.0 or event.double_click) and _near_opening_click(event.position)
        if page == Page.PLAY or not _discard_release:
            _opening_click = Vector2.INF
            _click_guard = 0.0
        else:
            _click_guard = repeat_guard_seconds
        if _discard_release:
            return true
        var hit := get_viewport().gui_get_hovered_control()
        if hit is HSlider and hit.editable and Pointer.contains(hit, event.position):
            _held_slider = hit
        elif page == Page.PLAY:
            _held_button = Pointer.button_at_press(hit, event.position)
    else:
        _held_position = Vector2.INF
        if _discard_release:
            _discard_release = false
            return true
    # Illustrated prompts act on press. Native buttons act on release.
    _last_click = event.position
    _click_frame = Engine.get_process_frames()
    return false


func _release_directions(new_session: bool) -> void:
    # Keep an uninterrupted walk across a pause, never across a load.
    for action: StringName in DIRECTIONS:
        if (new_session or _menu_directions.has(action)) and Input.is_action_pressed(action):
            _menu_directions[action] = true
            Input.action_release(action)


func navigating_page() -> bool:
    if page != Page.PLAY:
        return page != Page.GUIDE or not controls.practice.visible
    if not game or not game.hero:
        return true
    # Overclock is walked with both held axes inside the workshop page.
    if game.growth.racing():
        return false
    # INQUIRY alternates between walking and working at an instrument. The
    # glass needs both stick axes, including while Nora is standing still.
    return not game.hero.can_move and not (game.city and (game.city.survey.active or game.city.changing_district()))


func _menu_motion(event: InputEventKey) -> bool:
    var reading: bool = page == Page.PLAY and game != null and game.hero != null and not game.hero.can_move
    if page == Page.PLAY and not reading and _menu_directions.is_empty():
        return false
    for action: StringName in DIRECTIONS:
        if not event.is_action(action):
            continue
        # Leave a new horizontal press in the live input map during a trip.
        # A release before arrival cancels it without queuing a step.
        var walking: bool = reading and action in [&"left", &"right"] and game.city and game.city.changing_district()
        if reading and event.pressed and not walking:
            # The open page consumes the event itself. Its held physics
            # action must not make the detective step off a ledge on close.
            _menu_directions[action] = true
            if not (game.city and game.city.survey.active):
                Input.action_release(action)
        elif not event.echo:
            if page != Page.PLAY and event.pressed:
                _menu_directions[action] = true
            else:
                _menu_directions.erase(action)
        elif page == Page.PLAY and _menu_directions.has(action):
            # Windows key repeat can press a released action again.
            Input.action_release(action)
            return true
        break
    return false


func _window_shortcut(event: InputEventKey) -> bool:
    var raw := event.physical_keycode if event.physical_keycode else event.keycode
    if raw not in [KEY_TAB, KEY_F4] or event.has_meta(Bindings.PAD_EVENT):
        return false
    if not event.pressed:
        return _window_keys.erase(raw)
    # Windows may release Alt first, or lose the release while focus changes.
    # Discard repeats, but always accept a new deliberate unmodified press.
    if not event.echo:
        _window_keys.erase(raw)
    if event.alt_pressed:
        _window_keys[raw] = true
    if not _window_keys.has(raw):
        return false
    var action: StringName = Bindings.ACTIONS.get(Bindings.code(event), &"")
    if action and Input.is_action_pressed(action):
        if game and game.hero:
            game.hero.consume_motion_press(action)
        Input.action_release(action)
    return true


func _input(event: InputEvent) -> void:
    # Clicks originating on a letterbox margin cannot skip, turn or pause.
    # A release outside must still reach a held button's normal cleanup.
    if event is InputEventMouseButton and event.pressed and not get_viewport().get_visible_rect().has_point(event.position):
        get_viewport().set_input_as_handled()
        return
    # A wheel step or a mapped key can replace the selection behind the
    # same Restore button. The original mouse release no longer applies.
    if page == Page.PLAY and (_held_button or _held_slider) and event.is_pressed() and not event.is_echo():
        if Pointer.wheel(event) or Bindings.back_click(event) or (event is InputEventKey
                and Bindings.code(event) not in [KEY_NONE, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]):
            _release_button(true)
            _held_position = Vector2.INF
    if event is InputEventKey and (_window_shortcut(event) or _menu_motion(event)):
        get_viewport().set_input_as_handled()
        return
    if _closing or _changing:
        get_viewport().set_input_as_handled()
        return
    if event is InputEventMouseMotion:
        if _held_button or _held_slider:
            if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
                _held_position = event.position
            elif event.relative == Vector2.ZERO and event.position.is_equal_approx(_held_position):
                # An unpressed, stationary hover refresh is not a drag cancellation.
                get_viewport().set_input_as_handled()
            else:
                # Forward unheld movement to the slider's own rollback guard.
                if _held_button:
                    get_viewport().set_input_as_handled()
                _release_button(true)
                _held_position = Vector2.INF
        return
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and _repeat_click(event):
        get_viewport().set_input_as_handled()
        return
    if _requested != NOT_WAITING:
        if event is InputEventKey:
            if event.is_action_pressed(&"ui_cancel"):
                _cancel_start()
            get_viewport().set_input_as_handled()
        elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
            _cancel_start()
            get_viewport().set_input_as_handled()
        return
    if page == Page.OPTIONS and not dialog.visible and options.bindings.target != KEY_NONE:
        if event is InputEventKey:
            get_viewport().set_input_as_handled()
            options.bindings.capture(event)
            return
        if event is InputEventMouseButton and event.pressed and options.cancel_capture_from_pointer(event):
            get_viewport().set_input_as_handled()
            return
    if not event.is_pressed():
        if event.is_action_released(&"inspect"):
            _inspect_held = false
        if event is InputEventKey and page == Page.GUIDE and controls.practice.visible:
            controls.practice.handle(Bindings.code(event), false)
        return
    if event is InputEventMouseButton:
        if page != Page.PLAY and event.button_index == MOUSE_BUTTON_RIGHT:
            get_viewport().set_input_as_handled()
            _back()
        elif page != Page.PLAY and Pointer.wheel(event):
            _scroll(event)
        elif page == Page.PLAY and event.button_index == MOUSE_BUTTON_RIGHT and not get_tree().paused and game.pause_on_escape():
            get_viewport().set_input_as_handled()
            pause_game()
        return
    if not event is InputEventKey:
        return
    var code: int = Bindings.code(event)
    if code == KEY_F11 or (event.alt_pressed and code in [KEY_ENTER, KEY_KP_ENTER]):
        if not event.echo:
            prefs.toggle_fullscreen()
        get_viewport().set_input_as_handled()
        return
    if code in [KEY_F5, KEY_F9] and not dialog.visible and page in [Page.PLAY, Page.PAUSE, Page.TITLE]:
        if page == Page.PLAY and game and game.growth and game.growth.cipher_digit(event):
            return
        get_viewport().set_input_as_handled()
        if not event.echo and not _changing and not event.alt_pressed and not event.ctrl_pressed:
            if code == KEY_F9:
                _quick_load()
            elif page in [Page.PLAY, Page.PAUSE]:
                _quick_save()
        return
    if _pad_answered:
        get_viewport().set_input_as_handled()
        return
    if page == Page.PLAY:
        if not event.echo and (code == KEY_F10 or
                (code == KEY_ESCAPE and not get_tree().paused and game.pause_on_escape())):
            get_viewport().set_input_as_handled()
            pause_game()
        return
    var move := code in [KEY_W, KEY_UP, KEY_S, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]
    if not move and code not in [KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_SPACE, KEY_ESCAPE,
            KEY_F10, KEY_TAB, KEY_DELETE, KEY_HOME, KEY_END, KEY_PAGEDOWN, KEY_PAGEUP]:
        return
    get_viewport().set_input_as_handled()
    if event.echo and not move and code not in [KEY_PAGEUP, KEY_PAGEDOWN]:
        return
    if dialog.visible:
        if not event.echo:
            confirmation_input(code)
        return
    if code == KEY_ESCAPE or (page == Page.PAUSE and code == KEY_F10):
        _back()
        return
    var focus := get_viewport().gui_get_focus_owner()
    var previous: bool = code == KEY_TAB and event.shift_pressed and Bindings.raw_key(event) != KEY_SHIFT
    if page == Page.OPTIONS:
        if previous:
            options.switch(options.page - 1)
            return
        if options.handle(code, focus, event.echo):
            return
    elif page == Page.GUIDE:
        if controls.practice.visible:
            if code in [KEY_TAB, KEY_PAGEUP, KEY_PAGEDOWN]:
                controls.practice.turn(-1 if previous or code == KEY_PAGEUP else 1)
            elif not event.echo:
                controls.practice.handle(code, true)
            return
        if previous:
            controls.switch(controls.page - 1)
            return
        if controls.handle(code):
            return
    elif page == Page.NOTICES and notices.handle(code):
        return
    elif page in [Page.SAVE,Page.LOAD]:
        if code in [KEY_HOME, KEY_END, KEY_PAGEUP, KEY_PAGEDOWN]:
            saves.scroll(1 if code in [KEY_HOME, KEY_PAGEUP] else -1, true)
            return
        if code == KEY_DELETE:
            if focus in saves.cards or focus == saves.get_node("Delete"):
                saves.remove_selected()
            return
        if move and saves.move_card(code, focus):
            return
    if not focus:
        if rail.visible:
            ($Rail/Items/Continue if $Rail/Items/Continue.visible else $Rail/Items/New).grab_focus()
        else:
            $Folio/Back.grab_focus()
        return
    if code in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE]:
        if focus is Button and not focus.disabled:
            focus.pressed.emit()
        return
    if move or code == KEY_TAB:
        _navigate(code, focus, previous)


func _scroll(event: InputEventMouseButton) -> void:
    var step := Pointer.wheel(event)
    if dialog.visible:
        get_viewport().set_input_as_handled()
        return
    match page:
        Page.SAVE, Page.LOAD:
            saves.scroll(step)
        Page.GUIDE:
            controls.scroll(step)
        Page.OPTIONS:
            if options.get_node("Tabs").get_global_rect().has_point(event.position):
                options.switch(options.page + step)
            elif options.bindings.visible:
                options.bindings.turn(step)
            elif not options.scroll_volume(event, step):
                return
        Page.TITLE, Page.PAUSE:
            if not rail.get_global_rect().has_point(event.position):
                return
            _navigate(KEY_DOWN if step > 0 else KEY_UP, get_viewport().gui_get_focus_owner())
        _:
            return
    get_viewport().set_input_as_handled()


func _navigate(code: int, focus: Control, previous := false) -> void:
    var next: Control
    if code == KEY_TAB:
        next = focus.find_prev_valid_focus() if previous else focus.find_next_valid_focus()
    elif code in [KEY_W, KEY_S, KEY_UP, KEY_DOWN] and rail.visible:
        var rows: Array = items.get_children().filter(func(button: Button) -> bool:
            return button.visible and not button.disabled)
        if $Rail/Notices.visible:
            rows.append($Rail/Notices)
        var step := 1 if code in [KEY_S,KEY_DOWN] else -1
        next = rows[posmod(rows.find(focus) + step, rows.size())]
    else:
        var side := SIDE_LEFT
        if code in [KEY_W,KEY_UP]:
            side = SIDE_TOP
        elif code in [KEY_S,KEY_DOWN]:
            side = SIDE_BOTTOM
        elif code in [KEY_D,KEY_RIGHT]:
            side = SIDE_RIGHT
        next = focus.find_valid_focus_neighbor(side)
    if next and next.is_visible_in_tree():
        next.grab_focus()
