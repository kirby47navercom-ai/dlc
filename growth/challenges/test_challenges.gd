extends SceneTree
## godot --headless --script res://growth/challenges/test_challenges.gd
## Add -- capture with a renderer to inspect user://challenge_*.jpg.
class Runtime extends Node:
    var state := preload("res://growth/state.gd").new()


const STEP := 1.0 / 60.0
const QUESTIONS := preload("res://growth/catalog.tres")
var layer := preload("res://growth/challenges/Challenges.tscn").instantiate()
var report
var clock
var failures := 0
var outcomes: Array[String]
var screenshots := false


func _initialize() -> void:
    run.call_deferred()


func expect(ok: bool, label: String) -> void:
    if ok:
        return
    failures += 1
    if failures <= 12:
        push_error(label)


func key(code: Key, down := true) -> void:
    var event := InputEventKey.new()
    event.pressed = down
    event.keycode = code
    event.physical_keycode = code
    layer.handle_key(event)


func tap(code: Key) -> void:
    key(code)
    key(code, false)


func advance(frames: int) -> void:
    for f in frames:
        layer._physics_process(STEP)


func capture(label: String) -> void:
    if not screenshots:
        return
    if label in ["choose", "confirmed", "opening", "dot"]:
        await create_timer(0.23).timeout
    await RenderingServer.frame_post_draw
    var picture := root.get_texture().get_image()
    picture.resize(960, 540, Image.INTERPOLATE_LANCZOS)
    picture.save_jpg("user://challenge_" + label + ".jpg", 0.95)


func choose(index: int) -> void:
    key(KEY_E)
    advance(21)
    for i in 4:
        if report._cursor == index:
            return
        tap(KEY_D)
    expect(false, "Missing option")


func inspect_cases() -> void:
    expect(QUESTIONS.reports.size() == 18, "report count")
    for i in QUESTIONS.reports.size():
        var question: PackedStringArray = QUESTIONS.reports[i].split("|")
        layer.start_report(question, true, i % 2 == 0)
        var quote: Label = report.get_node("Letter/Quote")
        expect(quote.text.replace("\n", " ") == "“" + tr(question[0]) + "”", "verbatim quote " + str(i))
        expect(quote.get_line_count() <= 4, "quote fits witness letter " + str(i))
        expect((report._excluded >= 0) == (i % 2 == 0), "wrong hint synergy")
        tap(KEY_E)
        expect(report._errors == 0, "short press ignored")
        expect(not report.get_node("Footer/Duration").visible, "release clears hold meter")
        layer.start_report(question, true, i % 2 == 0)
        var wrong := 0
        while wrong == report._answer or wrong == report._excluded:
            wrong += 1
        choose(wrong)
        expect(report.get_node("Footer/Duration").visible and report.get_node("Ring/Pointer").visible,
            "held key activates selector")
        if i == 0:
            advance(6)
            var angle: float = report.get_node("Ring/Pointer").rotation
            expect(absf(angle_difference(angle, report._cursor * PI / 2.0)) < 0.001, "pointer finds selected card")
            await capture("choose")
        key(KEY_E, false)
        expect(report.get_node("Hint").text.replace("\n"," ") == tr(question[5]), "retry hint " + str(i))
        expect(report.get_node("Hint").get_line_count() <= 2, "hint fits postscript " + str(i))
        expect(report.get_node("Letter/Shield").text == "우표 차감 면제\n무오답 보너스 제외", "shield explains both reward conditions")
        if i == 0:
            await capture("retry")
        choose(report._answer)
        key(KEY_E, false)
        var why: Label = report.get_node("Explanation/Reason")
        expect(why.text.replace("\n"," ") == tr(question[6]), "verbatim explanation " + str(i))
        for note: Label in [quote, report.get_node("Hint"), why]:
            expect(note.get_line_count() == note.text.count("\n")+1, "whole words "+str(i)+" "+str(note.name))
            expect(note.get_line_height()*note.get_line_count() <= note.size.y, "paragraph height "+str(i))
        expect(report.get_node("Matched").visible and not report.get_node("Hint").visible, "chosen evidence takes the place of the hint")
        expect(report.get_node("Matched/Name").text == question[1], "the actual slip was pinned")
        expect(not report.has_node("Explanation/Proof"), "evidence title appears once")
        expect(not report.get_node("Footer/Turn").visible and not report.get_node("Ring").visible,
            "solved reports hide selection controls")
        if i == 5:
            await capture("confirmed")
        tap(KEY_E)
        expect(outcomes.pop_back() == "inspect/true/1", "raw error count")
    layer.start_report(QUESTIONS.reports[0].split("|"), false)
    choose((report._answer + 1) % 4)
    key(KEY_E, false)
    tap(KEY_ESCAPE)
    expect(outcomes.pop_back() == "inspect/false/1", "report cancel")


func inspect_banners() -> void:
    # Brief flashes can disappear between screenshots.
    var panel: Panel = clock.get_node("Target")
    var label: Label = panel.get_node("Goal")
    var area := label.get_rect()
    for line in ["반사 대기   ·   금빛일 때 X","추락   ·   E로 발판 전환","피격   ·   금빛일 때 X로 반사",
            "왼쪽 렌즈로 빛 운반","오른쪽 렌즈로 빛 운반","충전 완료   ·   Esc   도전 마치기","렌즈 충전  +1"]:
        clock._flash(line,Color.WHITE,0.0)
        var copy := tr(label.text)
        var size := label.get_theme_font_size("font_size")
        var width := label.get_theme_font("font").get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
        expect(label.get_rect() == area and area.end.x <= panel.size.x and size >= 21 and
                width <= area.size.x - 8, "Overclock banner " + copy)
    panel.hide()


func round_trip(stage: int) -> void:
    layer.start_overclock(stage, stage == 5)
    expect(clock._window > clock.gold_seconds[stage - 1] if stage == 5
            else is_equal_approx(clock._window, clock.gold_seconds[stage - 1]), "timing synergy")
    expect(clock.get_node("Modal").visible and not clock.get_node("Status").visible
        and not clock.get_node("Mode").visible and not clock.get_node("Target").visible,
        "briefing has no active controls")
    if stage == 5:
        await capture("opening")
    tap(KEY_KP_ENTER if stage == 1 else KEY_E)
    expect(clock.get_node("Status").visible and clock.get_node("Mode").visible
        and not clock.get_node("Modal").visible, "launch restores HUD")
    var moving: Key = KEY_NONE
    var target: int = 0
    var last_score := 0
    for f in 3600:
        if stage == 5:
            if f == 45:
                await capture("dot")
            if f == 176:
                await capture("line")
            if f == 115:
                await capture("parry")
        if clock._travel > 0 and clock._travel < clock._window * 0.75:
            var time_left: float = clock.get_node("Response/Remaining").value
            expect(clock.get_node("Response").visible and time_left > 0.0 and time_left < 0.751,
                "parry meter follows remaining window")
            tap(KEY_X)
            expect(not clock.get_node("Response").visible and clock.get_node("Pulse").visible,
                "reflection replaces prompt with burst")
            if stage == 5 and last_score == 0:
                await capture("reflected")
        var actor: CharacterBody2D = clock.get_node("Player")
        if moving != KEY_NONE and absf(actor.position.x - clock._pads[target].position.x) < 7:
            key(moving, false)
            moving = KEY_NONE
        if moving == KEY_NONE and clock._floor == target and target != clock._goal and clock._score < clock._needed:
            var direction := 1 if clock._goal > target else -1
            target += direction
            if not clock._exists(target):
                tap(KEY_E)
            moving = KEY_D if direction == 1 else KEY_A
            key(moving)
            tap(KEY_SPACE)
        advance(1)
        if clock._score > last_score:
            last_score = clock._score
            if stage == 5 and last_score == 1:
                await capture("delivered")
        if last_score == clock._needed:
            var final := [clock._time, clock._errors, clock._score, clock.get_node("Target/Goal").text]
            tap(KEY_X)
            tap(KEY_E)
            advance(240)
            expect(layer.visible and final == [clock._time, clock._errors, clock._score, clock.get_node("Target/Goal").text],
                    "score and instructions stay fixed until exit")
            tap(KEY_ESCAPE)
            break
        if not layer.visible:
            expect(false, "finished too soon")
            return
    expect(last_score == stage + 1, "lens delivery count on stage %d" % stage)
    expect(outcomes.pop_back() == "overclock/true/0", "perfect run on stage %d" % stage)


func run() -> void:
    var host := Runtime.new()
    root.add_child(host)
    host.add_child(layer)
    report = layer.get_node("Report")
    clock = layer.get_node("Overclock")
    screenshots = "capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
    layer.finished.connect(func(id: String, success: bool, errors: int):
        outcomes.append("%s/%s/%d" % [id, success, errors]))
    var letter: Panel = report.get_node("Letter")
    var ring: Control = report.get_node("Ring")
    var card: Panel = clock.get_node("Modal/Card")
    var origin := letter.position
    var card_origin := card.position
    layer.start_report(QUESTIONS.reports[0].split("|"), false)
    expect(letter.position == origin and ring.scale == Vector2.ONE, "unrestored report is still")
    layer.start_overclock(1)
    expect(card.position == card_origin and card.modulate.a == 1.0, "unrestored course is still")
    expect(clock._actor.clip.frame == 0 and not clock._actor.clip.is_playing(), "course respects confiscated film")
    host.state.unlock_old(["MOV_BASE", "UI_GUIDE", "GFX_03", "GFX_06"])
    layer.start_report(QUESTIONS.reports[0].split("|"), false)
    expect(letter.position.y > origin.y and ring.scale.x < 1.0, "report rises and ring unfolds")
    layer.start_overclock(1)
    expect(letter.position == origin and ring.scale == Vector2.ONE, "interrupt restores report")
    expect(card.position.y > card_origin.y, "course card rises")
    tap(KEY_E)
    expect(clock._running and card.position == card_origin, "start during entry")
    expect(is_equal_approx(clock._time, clock.duration), "no briefing time lost")
    tap(KEY_ESCAPE)
    expect(outcomes.pop_back() == "overclock/false/0" and not layer.visible, "cancel before first tick")
    # Confirm that a visible challenge also advances through normal engine ticks.
    layer.start_report(QUESTIONS.reports[0].split("|"), false)
    key(KEY_E)
    for i in 23:
        await physics_frame
    expect(report._state == report.State.CHOOSE, "live physics hold")
    await create_timer(0.20).timeout
    expect(letter.position == origin and ring.scale == Vector2.ONE and ring.modulate.a == 1.0,
        "report reaches authored layout")
    tap(KEY_ESCAPE)
    key(KEY_E, false)
    expect(outcomes.pop_back() == "inspect/false/0" and not layer.visible, "cancel held report")
    # Step the clock at the fixed physics rate, independent of GPU capture speed.
    layer.set_physics_process(false)
    await inspect_cases()
    inspect_banners()
    var previous := TranslationServer.get_locale()
    var english := preload("res://interface/language/lexicon.gd").new()
    english.configure(true)
    TranslationServer.add_translation(english)
    TranslationServer.set_locale("en")
    var was_capturing := screenshots
    screenshots = false
    await inspect_cases()
    inspect_banners()
    screenshots = was_capturing
    TranslationServer.set_locale(previous)
    TranslationServer.remove_translation(english)
    layer.start_report(QUESTIONS.reports[0].split("|"), false)
    tap(KEY_E)
    expect(report._state == report.State.CHOOSE and report._errors == 0, "a short press opens the ring without filing")
    for i in 4:
        if report._cursor == report._answer:
            break
        tap(KEY_D)
    tap(KEY_E)
    expect(report._state == report.State.SOLVED, "the next press files the chosen clue")
    tap(KEY_E)
    expect(outcomes.pop_back() == "inspect/true/0", "report solved without holding")
    for stage in range(1, 6):
        await round_trip(stage)
    layer.start_overclock(1)
    tap(KEY_E)
    clock._score = clock._needed
    tap(KEY_ESCAPE)
    expect(outcomes.pop_back() == "overclock/true/0", "leaving after the last lens keeps the win")
    layer.start_overclock(1)
    tap(KEY_E)
    key(KEY_D)
    advance(75)
    tap(KEY_ESCAPE)
    expect(outcomes.pop_back() == "overclock/false/1", "fall and cancel")
    layer.start_overclock(5)
    tap(KEY_E)
    advance(3600)
    expect(clock._errors > 1 and outcomes.pop_back() == "overclock/false/%d" % clock._errors, "inaction")
    print("Challenge tests: 18 reports, 5 courses and a timeout, %d failures" % failures)
    layer.queue_free()
    await process_frame
    quit(1 if failures else 0)
