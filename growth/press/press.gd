extends CanvasLayer
## 앨범과 연쇄 역전은 같은 도장 레일을 사용한다. 영속 보상은 마지막 결과 신호에서만 확정한다.
signal sound(id: StringName)
signal settled(album: bool, success: bool, errors: int, cards: PackedInt32Array)
signal closed(album: bool, success: bool, skipped: bool)
const Data = preload("res://growth/press/editions.tres")
const Paragraph := preload("res://interface/press/paragraph.gd")
enum Phase { CLOSED, PICK, FLY, BETWEEN, END }
@export_range(0.05,0.6) var enter_time := 0.27
@export_range(0.12,0.6) var beat_hold := 0.29
@export_range(0.05,0.4) var flip_time := 0.18
@onready var track := $Track
@onready var book := $Book
@onready var album := $Book/Edition
@onready var picks := $Book/Choice
@onready var run := $Book/Series
@onready var _home: Vector2 = $Book.position
var phase := Phase.CLOSED
var is_album := false
var cards := PackedInt32Array()
var errors := 0
var spares := 0
var side := 0
var offers := [0,1]
var _synergy := false
var _success := false
var _floor := 0
var _index := 0
var _delay := 0.0
var _live := true
var _move: Tween
var _paper := false
var _stamps: Tween
var _ink: Tween


func _ready() -> void:
    hide()
    set_process(false)
    $Turn.motion_changed.connect(_settle_motion)
    $Controls/Pick.activated.connect(key)
    $Controls/Go.pressed.connect(key.bind(KEY_E))
    $Exit.pressed.connect(key.bind(KEY_ESCAPE))
    for i in 2:
        picks.get_node("Side%d/Pick" % i).pressed.connect(_choose.bind(i))
    track.struck.connect(_strike)
    track.sound.connect(sound.emit)
    get_window().focus_exited.connect(_focus.bind(false))
    get_window().focus_entered.connect(_focus.bind(true))


func _focus(live: bool) -> void:
    _live = live


func _settle_motion() -> void:
    # Only decorative tweens. The rail's launch, input window and beat stay intact.
    if not $Turn.reduced:
        return
    for tween in [_move, _stamps, _ink]:
        if tween and tween.is_running():
            tween.custom_step(1.0)


func _open(souvenir: bool) -> void:
    is_album = souvenir
    _success = false
    _floor = 0
    errors = 0
    spares = 0
    cards.clear()
    show()
    set_process(true)
    album.visible = is_album
    picks.hide()
    run.hide()
    $Exit/Guide.caption = "넘기기" if is_album else "종료"
    $Exit.accessibility_name = $Exit/Guide.caption
    _move = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
    _move.tween_property(book,"position",_home,enter_time).from(_home+Vector2(0,82))
    _move.tween_property(book,"rotation",0.0,enter_time).from(-0.036)
    _move.tween_property(book,"modulate:a",1.0,enter_time*0.72).from(0.0)
    _move.tween_property($Dusk,"modulate:a",1.0,enter_time).from(0.0)
    _settle_motion()
    sound.emit(&"reveal")


func open_album() -> void:
    if phase != Phase.CLOSED: return
    _open(true)
    phase = Phase.FLY
    _index = 0
    album.get_node("Claim").hide()
    album.get_node("Press").hide()
    _stamps = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
    for i in 6:
        var slot := album.get_node("Stamp%d" % i)
        _stamps.tween_property(slot,"scale",Vector2.ONE,0.27).from(Vector2.ONE*0.7).set_delay(0.045*i)
        _stamps.tween_property(slot,"modulate:a",1.0,0.18).from(0.0).set_delay(0.045*i)
    _settle_motion()
    $Controls.hide()
    track.show()
    track.launch(Data.album_flight,Data.album_window,enter_time + 0.38)


func open_relay(synergy: bool, paper := false) -> void:
    if phase != Phase.CLOSED: return
    _paper = paper
    if _paper:
        $Turn.prime()
    _open(false)
    if _paper and not $Turn.reduced:
        _move.finished.connect($Turn.refresh)
    _synergy = synergy
    _draw()


func _turn(page: Control) -> void:
    if _paper and (picks.visible or run.visible):
        if _move and _move.is_running():
            _move.kill()
            $Turn.prime()
            book.position = _home
            book.rotation = 0.0
            book.modulate.a = 1.0
            $Dusk.modulate.a = 1.0
        $Turn.begin(1,false)
    picks.visible = page == picks
    run.visible = page == run


func _controls(line: String, button: String, picking := false) -> void:
    track.hide()
    $Controls.show()
    $Controls/Text.text = line
    $Controls/Pick.visible = picking
    $Controls/Text.position.x = 291.0 if picking else 38.0
    $Controls/Text.size.x = 484.0 if picking else 737.0
    $Controls/Go/Guide.caption = button
    $Controls/Go.accessibility_name = button


func _draw() -> void:
    phase = Phase.PICK
    _index = 0
    _turn(picks)
    picks.get_node("Stage").text = "연쇄 역전     /     인쇄 탑  %d층" % (_floor+1)
    var pool := range(Data.card_names.size())
    pool.shuffle()
    # 항상 두 종류. 직전과 똑같은 조합만 연달아 제시하지 않는다.
    if _floor and pool[0] in offers and pool[1] in offers:
        pool.push_front(pool.pop_back())
    offers = pool.slice(0,2)
    for i in 2:
        _offer(picks.get_node("Side%d" % i),offers[i])
    var chosen := PackedStringArray()
    for id in cards:
        chosen.append(Data.card_names[id])
    picks.get_node("Current").text = "선택한 활자는 세 층을 다 오를 때까지 유지된다." if chosen.is_empty() else "보유 활자      " + "    +    ".join(chosen)
    _select(0)
    _controls("%d번 반사한다. 실수 %d회면 종료된다." % [Data.counts[_floor],Data.miss_limit], "이 활자로 인쇄", true)


func _offer(card: Control, id: int) -> void:
    card.get_node("Icon").texture = Data.icons[id]
    card.get_node("Name").text = Data.card_names[id]
    card.get_node("Effect").text = Data.effect(id)
    var note: Label = card.get_node("Remark")
    note.text = Paragraph.balance(note,Data.short_line(Data.remarks[id]),0.0,true)


func _select(i: int) -> void:
    $Turn.refresh()
    side = i
    for j in 2:
        var card := picks.get_node("Side%d" % j)
        card.get_node("Accent").visible = i == j
        card.get_node("Pin").visible = i == j
        card.get_node("Frame").modulate = Color.WHITE if i == j else Color("e4d6bb")


func _choose(i: int) -> void:
    if phase != Phase.PICK: return
    if side != i:
        _select(i)
        sound.emit(&"select")
        return
    var id: int = offers[i]
    cards.append(id)
    if id == 0: spares += Data.spare
    _turn(run)
    run.get_node("Picked").text = Data.card_names[id]
    run.get_node("Perk").text = Data.effect(id)
    run.get_node("Stage").text = "연쇄 역전   /   %d층" % (_floor+1)
    for j in 4:
        var cell := run.get_node("Cell%d" % j)
        cell.visible = j < Data.counts[_floor]
        cell.get_node("Index").show()
        cell.get_node("Ink").hide()
        cell.get_node("State").text = "대기"
    var extra: Vector2i = Data.extra(cards)
    run.get_node("BonusBack/Bonus").text = "판정 시간  +%.2f초   ·   급행  %d개" % [Data.widen * cards.count(1),cards.count(2)] if extra == Vector2i.ZERO else "성공 보너스     우표 %d장  ·  %d XP" % [extra.x,extra.y]
    _scoreboard()
    $Controls.hide()
    track.show()
    sound.emit(&"restore")
    _throw_stamp(true)


func _scoreboard() -> void:
    $Turn.refresh()
    run.get_node("Errors").text = "실수    %d / %d       교정지    %d장" % [errors, Data.miss_limit, spares]
    run.get_node("Sequence").text = "도장   %d / %d     ·     %d층 중 %d층" % [_index, Data.counts[_floor], Data.counts.size(), _floor+1]


func _throw_stamp(first: bool) -> void:
    phase = Phase.FLY
    var speed: float = Data.flights[_floor] * pow(Data.express, cards.count(2))
    var window: float = Data.windows[_floor] * (1.15 if _synergy else 1.0) + Data.widen * cards.count(1)
    var wait: float = Data.gaps[_floor]
    track.launch(speed,window,wait+flip_time if first else maxf(0,wait-beat_hold))


func _strike(caught: bool) -> void:
    if phase != Phase.FLY: return
    if is_album:
        _result(caught)
        return
    var protected := not caught and spares > 0
    if protected:
        spares -= 1
    elif not caught:
        errors += 1
    var cell := run.get_node("Cell%d" % _index)
    cell.get_node("Index").visible = not caught and not protected
    cell.get_node("Ink").visible = caught or protected
    cell.get_node("State").text = "반사" if caught else ("교정" if protected else "실수")
    track.get_node("Prompt").text = "반사 성공" if caught else ("교정지 한 장을 썼다." if protected else "도장을 놓쳤다.")
    _index += 1
    _scoreboard()
    sound.emit(&"success" if caught else (&"reveal" if protected else &"error"))
    if errors >= Data.miss_limit:
        _result(false)
    elif _floor == Data.counts.size()-1 and _index == Data.counts[_floor]:
        _result(true)
    else:
        phase = Phase.BETWEEN
        _delay = beat_hold if _index < Data.counts[_floor] else maxf(0.63,beat_hold)


func _process(delta: float) -> void:
    if not _live: return
    if phase == Phase.FLY:
        track.tick(delta)
    elif phase == Phase.BETWEEN:
        _delay -= delta
        if _delay <= 0:
            if _index >= Data.counts[_floor]:
                _floor += 1
                _draw()
            else:
                _throw_stamp(false)


func _result(success: bool) -> void:
    phase = Phase.END
    _success = success
    if is_album:
        var seal: TextureRect = album.get_node("Press")
        seal.rotation = -0.055 if success else 0.26
        seal.show()
        var print_label: Label = album.get_node("Claim")
        print_label.rotation = seal.rotation
        print_label.show()
        _ink = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
        for item in [seal,print_label]:
            _ink.tween_property(item, "scale", Vector2.ONE, 0.22).from(Vector2.ONE * 1.76)
            _ink.tween_property(item, "modulate:a", 1.0, 0.18).from(0.21)
        _settle_motion()
        _controls("현장에서 P를 누르는 동안 검열 첫날의 모습을 볼 수 있다.", "앨범 덮기")
        sound.emit(&"restore")
    elif success:
        _controls("세 층의 인쇄를 마쳤다.", "결과 확인")
    else:
        _controls("실수 %d회로 인쇄가 멎었다. 소모한 우표는 없다." % errors, "도전 종료")
    settled.emit(is_album,success,errors,cards.duplicate())


func receipt(line: String) -> void:
    var totals := line.rfind("우표 +")
    if totals > 0:
        var title := line.left(totals).strip_edges().trim_suffix("·").strip_edges()
        $Controls/Text.text = title + "\n" + line.substr(totals)
    else:
        $Controls/Text.text = line


func key(code: int) -> void:
    if phase == Phase.CLOSED: return
    if code == KEY_ESCAPE:
        if is_album and phase != Phase.END:
            _result(false)
        _close(true)
    elif phase == Phase.END:
        if code in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
            _close(false)
    elif phase == Phase.PICK:
        match code:
            KEY_A,KEY_D,KEY_LEFT,KEY_RIGHT:
                _select(1-side)
                sound.emit(&"select")
            KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
                _choose(side)
    elif code == KEY_X and phase == Phase.FLY:
        track.strike()


func _close(skipped: bool) -> void:
    $Turn.release()
    for tween in [_move,_stamps,_ink]:
        if tween: tween.kill()
    track.clear()
    phase = Phase.CLOSED
    hide()
    set_process(false)
    closed.emit(is_album,_success,skipped)
