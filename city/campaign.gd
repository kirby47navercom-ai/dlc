extends "res://city/field.gd"

const BENCH := preload("res://art/slices/desk.tres")
const ORDER := [[], ["board","rail"], ["scale"], ["prism0","prism1","prism2","Vault"],
        ["type0","type1","type2"], ["switch0","switch1","switch2","switch3","Archive"],
        ["lens0","lens1","lens2","reverse"]]
@export_multiline var complete_lines := "부엉이|구석구석 다 털었네? 내 황금 렌즈 눈부시지?\n탐정|하나도 안 놓치는 게 탐정이거든. 이제 진짜 완벽하네."
var _after: Callable
var _choice := 0
var _credits: Tween


func _ready() -> void:
    $Book.closed.connect(_leave_book)
    $Book.sound.connect(music.cue)
    $Machines.finished.connect(_finish_machine)
    $Machines.sound.connect(music.cue)
    record.save_path = save_path
    if initial_growth:
        record.growth = initial_growth
    if not record.restore() and FileAccess.file_exists(save_path):
        var backup := save_path + ".invalid-" + str(Time.get_unix_time_from_system())
        if DirAccess.copy_absolute(save_path,backup) != OK:
            record.save_path = save_path + ".recovered"
    state = record.growth
    hero.stepped.connect(_foot.bind("Step"))
    hero.jumped.connect(_foot.bind("Jump"))
    if record.has("6:won") and not record.has("square"):
        travel(6)
    else:
        travel(record.zone)
        if record.level == 7 and state.runs.get("epilogue_pending",false):
            _say(story.repair, _roll)


func travel(index: int, via_lift := false) -> void:
    if index < 0 or index > mini(record.level, 6):
        hud.hint("이쪽 노선은 아직 닫혀 있어.   " + goal(), 4.2)
        return
    if index == 6 and not state.has("SYS_REVERT"):
        _field(_need("SYS_REVERT"))
        return
    _mode(Mode.BUSY)
    if street:
        $Block.remove_child(street)
        street.queue_free()
        music.cue(&"travel")
    zone = index
    record.zone = index
    chapter = story.get_child(index)
    street = districts[index].instantiate()
    $Block.add_child(street)
    points = street.get_node("Points")
    thermal = false
    echo_left = 0
    pixel = false
    angles = [0, 0, 0]
    _wire_used = false
    hero.wind = 0
    $Echo.hide()
    hero.velocity = Vector2.ZERO
    hero.position = street.get_node("Spawn").position
    if via_lift:
        hero.position = points.get_node("Lift").position - Vector2(112, 0)
    $Detective/Follow.reset_smoothing()
    $Detective/Follow.force_update_scroll()
    owl.position = hero.position + Vector2(-126, -182)
    points.get_node("a").caption = chapter.clue_names[0]
    points.get_node("b").caption = chapter.clue_names[1]
    growth.bind(state,zone)
    hero.arrive()
    apply_growth()
    if not (state.has("ACH_TRAIN") and state.settings.skip):
        _shine_in(Color(1,0.96,0.81,0.73))
    if record.has("6:won") and not record.has("square"):
        if index == 6:
            _ending()
        elif index == 1:
            _say(story.square, _leave_square)
    elif mark("visited") and (record.level == index or (index == 0 and record.level == 1)):
        _say(chapter.intro)
        hud.hint("제%d화     %s       /       %s" % [index + 1, chapter.title, chapter.region], 3.5)
    else:
        _field(chapter.region + "     ·     " + goal())
    record.save_game()


func _input(event: InputEvent) -> void:
    if mode == Mode.BUSY or event.is_echo() or growth.handle(event) or not event.is_pressed():
        return
    var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
    if not event is InputEventKey and not (mode == Mode.TALK and click):
        return
    var key: int = KEY_E if click else (event.physical_keycode if event.physical_keycode else event.keycode)
    var ok := key in [KEY_E, KEY_ENTER, KEY_KP_ENTER]
    match mode:
        Mode.TALK:
            if ok:
                music.cue(&"select")
                if not hud.advance():
                    var done := _after
                    _after = Callable()
                    if done.is_valid():
                        done.call()
                    else:
                        _field(goal())
        Mode.ASK:
            if key == KEY_ESCAPE:
                _field()
            elif key in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]:
                _choice = 1 - _choice
                _ask()
            elif ok:
                if _choice == 0:
                    mark("asked")
                    record.save_game()
                    _say(chapter.ask)
                else:
                    _say(chapter.after if record.level == 7 else chapter.talk)
        Mode.BOOK:
            $Book.handle_key(event)
        Mode.REPAIR:
            if key == KEY_C:
                growth.open()
            elif key == KEY_ESCAPE:
                _field()
            elif ok:
                _repair()
        Mode.MACHINE:
            $Machines.handle_key(event)
        Mode.CREDITS:
            if ok or key == KEY_ESCAPE:
                _finish_roll()
        Mode.FIELD:
            if key == KEY_TAB or (key == KEY_M and state.has("UI_MAP")):
                _mode(Mode.BOOK)
                $Book.open(key == KEY_M, story, record, goal())
            elif ok:
                _interact()
            elif key == KEY_Q and state.has("SYS_THERM"):
                thermal = not thermal
                thermal_remaining = 8.0
                echo_left = 0
                $Echo.hide()
                _visuals()
                music.cue(&"reveal")
                hud.hint("열감 투시    ·    열이 남은 물건을 찾아 봐." if thermal else "열감 렌즈를 내렸어.")
            elif key == KEY_R and state.has("SYS_ECHO"):
                thermal = false
                _replay()
                if zone in [1, 2] and not has("echo"):
                    _rare("echo", chapter.echo)
            elif key == KEY_F and state.has("MOV_WIRE"):
                _wire()
            elif key == KEY_X and state.has("SYS_REVERT"):
                var spot := _nearest()
                if spot and spot.name == &"chest":
                    _rare("chest", chapter.bonus)
                else:
                    hud.hint("붉은 도장이 찍힌 상자 곁에서 X를 눌러 봐.")
            elif key == KEY_ESCAPE:
                hud.hint(goal(), 4)


func _leave_book(destination: int) -> void:
    if destination >= 0:
        if not state.has("UI_MAP"):
            _field(_need("UI_MAP"))
        elif state.rank() < 13 and state.runs.get("train_cd",0) > 0:
            _field("다음 전차까지 %d초 남았어." % ceili(state.runs.train_cd))
        elif destination == 6 and not state.has("SYS_REVERT"):
            _field(_need("SYS_REVERT"))
        else:
            state.runs.train_cd = 4.0
            travel(destination)
    else:
        _field()


func _say(lines: String, next := Callable()) -> void:
    _mode(Mode.TALK)
    _after = next
    hud.say(lines, hero.position.y < 575)


func _ask() -> void:
    _mode(Mode.ASK)
    var question := "남은 얘기를 더 들어 볼까?"
    if zone == 1:
        question = "배달부가 가리키던 곳이 어디였죠?"
    var text: String = question if _choice == 0 else "아까 얘기를 한 번 더 들려주세요."
    hud.panel(chapter.region + "     /     심문", chapter.speaker, text,
            "A / D   질문 바꾸기       E   묻기       Esc   닫기", hud.FACES[chapter.speaker][0])


func _interact() -> void:
    var spot := _nearest()
    if not spot:
        hud.hint(goal(), 4)
        return
    var id := String(spot.name)
    if spot.destination >= 0:
        if (id == "Lift" or (id == "Drain" and zone == 0)) and record.level < 6:
            hud.hint("수로의 기억을 복구해야 이 지름길이 열려.")
        else:
            travel(spot.destination, id == "Lift")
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
            if not has("npc"):
                _reward("npc", chapter.talk)
            elif record.level == 7 and not has("after"):
                mark("after")
                record.save_game()
                _say(chapter.after)
            elif state.has("SYS_INTER"):
                _choice = 0
                _ask()
            else:
                hud.hint(_need("SYS_INTER"),4.0)
        "a", "b":
            _reward(id, chapter.clues[int(id == "b")])
        "Desk":
            _bench()
        "heat":
            _rare(id, chapter.journal)
        "diary":
            _rare(id, chapter.diary)
        "delivery":
            if record.has("1:asked"):
                _rare(id, story.delivery)
            else:
                hud.hint("역장한테 배달부가 남긴 걸 물어보자.")
        "safe":
            if record.has("1:echo") and record.has("2:echo"):
                _rare(id, story.safe)
            else:
                hud.hint("중앙역과 주조소에서 R로 잔상을 봐야 번호를 알겠어.")
        "chest":
            hud.hint("검열 도장으로 봉인됐어. X로 역전해 봐." if state.has("SYS_REVERT") else _need("SYS_REVERT"))
        "Seat":
            _say(story.bench if record.level == 7 else chapter.intro)
        "Sky":
            _say(chapter.after if has("won") else chapter.echo)
        _:
            _operate(id)


func _reward(id: String, lines: String) -> void:
    var before := [state.stamps,state.xp,state.rank()]
    var first := mark(id)
    if first:
        growth.refresh()
        apply_growth()
    record.save_game()
    if id == "won" and zone == 6:
        _ending()
    else:
        _say(lines)
    if first:
        music.cue(&"success")
        hud.hint(state.bonus_notice(before[0],before[1],before[2]),2.7)


func _rare(id: String, lines: String) -> void:
    var before := [state.stamps,state.xp,state.rank()]
    if not mark(id):
        return
    record.save_game()
    apply_growth()
    growth.refresh()
    music.cue(&"secret")
    if _full:
        lines += "\n" + complete_lines
    _say(lines)
    hud.hint("수집 %d / 15    " % record.count_rare() + state.bonus_notice(before[0],before[1],before[2]))


func _ready_for_case() -> bool:
    return has("npc") and has("a") and has("b") and (zone == 1 or has("asked"))


func _operate(id: String) -> void:
    if has("won") or not _ready_for_case():
        hud.hint(goal(), 4)
        return
    var missing := next_feature()
    if missing and (zone != 3 or id == "Vault") and zone in [1,2,3,4]:
        hud.hint(_need(missing),4.3)
        return
    if id == "scale" and not thermal:
        hud.hint("Q로 열감 렌즈를 켜고 뜨거운 추를 확인하자.")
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
        _visuals()
        hud.hint("도트    ·    삭제된 다리가 돌아왔어." if pixel else "선화    ·    현실 문이 열렸어.")
    elif id == "Archive" and _all("switch", 4) and not pixel:
        _reward("won", chapter.solved)
    elif id.begins_with("prism"):
        var j := id.right(1).to_int()
        if not has(id):
            angles[j] = (angles[j] + 1) % 4
            if angles[j] == j + 1:
                mark(id)
                record.save_game()
                music.cue(&"success")
                hud.hint("빛이 닿았어.   " + goal())
            else:
                music.cue(&"select")
            _visuals()
        else:
            hud.hint(goal())
    elif id == "Vault" and _all("prism", 3):
        _reward("won", chapter.solved)
    elif id == _next_device() and id not in ["Vault", "Archive"]:
        _mode(Mode.MACHINE)
        $Machines.assisted = state.linked("SYS")
        $Machines.shield = state.rank() >= 10
        $Machines.open_device(id)
    else:
        hud.hint(goal())


func _next_device() -> String:
    for id in ORDER[zone]:
        if not has(id):
            return id
    return ""


func _finish_machine(id: String, success: bool) -> void:
    if _practice:
        _practice = false
        _field("검열 도장을 되받아쳤어!" if success else goal())
        return
    if success:
        mark(id)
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
        return "%s   ·   게임 Lv. %d 필요    균열과 제보로 경험치를 모으자." % [target.title,target.level]
    var help := "균열을 모으자" if state.stamps < target.cost else "검수 작업대"
    return "%s   ·   %s    우표 %d장 필요 / 보유 %d장" % [help,target.title,target.cost,state.stamps]


func next_feature() -> String:
    var gates := [[], ["SYS_INTER"], ["MOV_DASH","SYS_THERM"], ["SYS_ECHO"], ["MOV_WIRE"], [], ["SYS_REVERT"], []]
    for id in gates[record.level]:
        if not state.has(id):
            return id
    if record.level == 6 and record.has("square") and not state.has("SYS_OWL"):
        return "SYS_OWL"
    return ""


func apply_growth() -> void:
    music.visit(zone if state.rank() >= 5 or state.has("ECO_TOWN") else -1,
        state.rank() >= 9 or state.has("ECO_TOWN"))
    _visuals()


func save_now() -> void:
    record.save_game()


func close_growth(previous: int) -> void:
    if previous < 7 and record.level == 7:
        _say(story.repair, _roll)
    else:
        _field(goal())


func replay_stamp() -> void:
    if not state.has("ACH_FINAL"):
        return
    _practice = true
    _mode(Mode.MACHINE)
    $Machines.assisted = state.linked("SYS")
    $Machines.shield = state.rank() >= 10
    $Machines.open_device("reverse")


func _bench() -> void:
    if zone == record.level and zone < 6 and record.can_repair():
        _mode(Mode.REPAIR)
        hud.panel("사건 기록     /     제%d화" % (zone+1),chapter.title,
            "해결 기록을 보내면 다음 구역으로 갈 수 있어.\n우표 %d장은 전부 게임 복원에 쓸 수 있어." % state.stamps,
            "E   무료 보고      C   기능 복원      Esc   취소",BENCH)
    else:
        growth.open()


func _repair() -> void:
    if not record.repair():
        _field(goal())
        return
    record.save_game()
    _visuals()
    music.cue(&"restore")
    _shine_in()
    _say(chapter.restored)
    hud.hint("새 노선 개방    ·    %s      E   작업대에서 자유 투자" % story.get_child(record.level).region)


func _ending() -> void:
    music.cue(&"finale")
    _shine_in(Color(0.086,0.13,0.19,0.95), 3.9)
    var dawn := create_tween()
    dawn.tween_property($Effects/Rays, "modulate:a", 2.3, 2.0)
    dawn.tween_property($Effects/Rays, "modulate:a", 0.89, 3.4)
    _say(chapter.solved + "\n" + story.finale, func(): travel(1))


func _leave_square() -> void:
    record.mark("square")
    travel(0)


func _roll() -> void:
    _mode(Mode.CREDITS)
    music.visit(7, true)
    $Credits.show()
    $Credits/Roll.position.y = 485
    _credits = create_tween()
    _credits.tween_property($Credits/Roll, "position:y", 0.0, 6.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
    _credits.tween_interval(6.0)
    _credits.tween_callback(_finish_roll)


func _finish_roll() -> void:
    state.runs.erase("epilogue_pending")
    record.save_game()
    _credits.kill()
    $Credits.hide()
    music.visit(0, true)
    _field("사건 종결    ·    아직 복원할 게 남았는지 작업대를 살펴볼까?")


func goal() -> String:
    if record.level == 7:
        return "의회 탑에서 오버클럭에 도전하자.   B   업적    Tab   수첩"
    if record.has("6:won"):
        return _need("SYS_OWL") if zone == 0 else "우체국 검수 작업대로 돌아가자."
    if record.level == 6 and not state.has("SYS_REVERT"):
        return _need("SYS_REVERT")
    if zone != record.level:
        var dest: String = story.get_child(record.level).region
        return ("M   노선도에서 " + dest + " 선택") if state.has("UI_MAP") else ("이정표를 따라 " + dest + " 방면으로 가자.")
    if has("won"):
        return "오른쪽 검수 작업대에서 사건 기록을 보내자."
    if not has("npc"):
        return "%s에게 말을 걸자.    E   조사      Tab   수첩" % chapter.speaker
    if not state.has("SYS_INTER"):
        return _need("SYS_INTER")
    if zone >= 2 and not has("asked"):
        return "%s에게 한 번 더 말을 걸어서 심문하자." % chapter.speaker
    if not has("a"):
        return ("Q로 열기를 비추고 " if zone in [3, 6] else "") + chapter.clue_names[0] + " 조사하기"
    if not has("b"):
        if zone == 4:
            return "첫 차양 끝에서 점프와 Shift로 옥상에 오른 뒤 R로 호외를 찾자."
        if zone == 6:
            return "R로 검열 명령서의 잔상을 찾자."
        return ("Q로 " if zone == 3 else "") + chapter.clue_names[1] + " 조사하기"
    if next_feature() != "":
        return _need(next_feature())
    var id := _next_device()
    if id.is_empty():
        return "E   조사하기"
    if id.begins_with("prism"):
        return "테라스의 거울을 왼쪽부터 45°, 90°, 135°로 돌리자."
    if id.begins_with("switch") or id == "Archive":
        return "다리는 도트로, 문은 선화로!    다음은 " + points.get_node(id).caption
    match id:
        "lens0": return "Q로 첫 렌즈의 검열 흔적을 찾아보자."
        "lens1": return "두 번째 렌즈 앞에서 R로 기록을 되돌리자."
        "lens2": return "세 번째 렌즈 아래에서 F로 고리를 잡자."
        "reverse": return "태양 편집기를 조사하고 금빛 순간에 X로 되받아쳐!"
        "Vault": return "테라스 오른쪽 아래, 열린 비밀 거래실을 조사하자."
    return points.get_node(id).caption + " 앞에서 E를 눌러 보자."
