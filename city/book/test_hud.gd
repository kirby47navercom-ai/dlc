extends SceneTree
## godot --headless --script res://city/book/test_hud.gd
## With a renderer, append -- --frames=<directory> to inspect entrances.

var hud := preload("res://interface/hud.tscn").instantiate()
var state := preload("res://growth/state.gd").new()
const LETTER := preload("res://art/slices/letter.tres")
var errors := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, message: String) -> void:
    if not ok:
        errors += 1
        push_error(message)


func capture(tag: String) -> void:
    if "capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
        await create_timer(0.56).timeout
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        image.resize(1152, 648, Image.INTERPOLATE_LANCZOS)
        image.save_jpg("user://hud_" + tag + ".jpg", 0.95)


func check_lines(source: Object) -> int:
    var total := 0
    var body: RichTextLabel = hud.talk.get_node("Body")
    for prop in source.get_property_list():
        if not (prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE):
            continue
        if prop.type == TYPE_OBJECT:
            # Reading a panel property would mount it just to look for text.
            continue
        var value = source.get(prop.name)
        var entries := PackedStringArray()
        if value is String:
            entries.append(value)
        elif value is PackedStringArray:
            entries = value
        for entry in entries:
            for line in entry.split("\n", false):
                if "|" not in line:
                    continue
                hud.say(line)
                total += 1
                var who := line.get_slice("|", 0).trim_prefix("!").get_slice("@", 0)
                check(hud._speaker == who and "@" not in hud.talk.get_node("Speaker").text, "Speaker tag leaked " + line)
                check(who in ["탐정", "부엉이"] or hud.FACES.has(who), "Unknown speaker " + who)
                check(body.get_content_height() <= body.size.y and body.get_line_count() <= 2, "Text outside letter " + line)
                check(("[u]" in body.text) == line.begins_with("!"), "Testimony tag " + line)
    return total


func review() -> bool:
    hud.clear()
    hud.chapter(7, "가짜 맑음의 끝", "중앙 의회 탑")
    check(hud.screen.get_node("Chapter").visible, "Chapter announcement")
    hud.clear()
    hud.hint("다음 목적지", 4, true)
    hud.nearby("E   단서 대조", Vector2(1588,92))
    check(not hud.notice.visible and hud.prompt.visible, "Only one direction at the destination")
    check(hud.prompt.get_rect().end.x <= 1580 and hud.prompt.position.y >= 110, "Right edge")
    hud.hold_progress(.5)
    check(hud.prompt.get_node("Hold").visible, "Hold E progress")
    hud.hint("우표 +1")
    hud.nearby("Space   차양 오르기", Vector2(-30,724))
    check(hud.prompt.position.x >= 20 and hud.notice.visible, "Rewards survive focus changes")
    hud.clear()
    hud.duration("잔상",2,3)
    check(hud.screen.get_node("Duration").visible, "Visible countdown")
    hud.duration("",0,1)
    check(not hud.screen.get_node("Duration").visible and not hud.prompt.get_node("Hold").visible, "No lingering overlays")
    var story := preload("res://city/story/Story.tscn").instantiate()
    var first := preload("res://case/dialogue.tscn").instantiate()
    var campaign := preload("res://city/campaign.tscn").instantiate()
    var total := check_lines(first) + check_lines(story) + check_lines(campaign)
    check(not campaign.has_node("Book") and not campaign.has_node("Machines") and not campaign.has_node("LastProof"),
            "reviewing dialogue should not open the city panels")
    # Scene previews and tools can ask for a panel before @onready runs.
    var sound := campaign.get_node("Soundscape")
    for panel in [campaign.notebook, campaign.machines]:
        check(panel != null and panel.sound.is_connected(sound.cue), "sound bound before entering the tree")
    check(campaign.notebook.notes_opened.is_connected(campaign.get_node("Growth").check_album),
            "opening the book is connected before entering the tree")
    var mirror := campaign.get_node_or_null("Machines/Terrace")
    check(mirror != null and mirror.turned.is_connected(campaign._preview_mirror),
            "mirror preview connected before entering the tree")
    for chapter in story.get_children():
        total += check_lines(chapter)
    for file in preload("res://growth/redaction/archive.tres").files:
        total += check_lines(file)
    check(total >= 306, "Incomplete dialogue coverage")
    print("Dialogue checks ", total)
    first.free()
    story.free()
    campaign.free()
    return true


func snapshot(step: String) -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--frames=") and DisplayServer.get_name() != "headless":
            await RenderingServer.frame_post_draw
            var image := root.get_texture().get_image()
            var folder := arg.trim_prefix("--frames=")
            image.resize(1152, 648, Image.INTERPOLATE_LANCZOS)
            check(image.save_jpg(folder.path_join("motion_" + step + ".jpg"), 0.96) == OK, "capture " + step)


func transitions() -> void:
    var arrow: Label = hud.talk.get_node("Arrow")
    var still := preload("res://growth/state.gd").new()
    hud.apply_growth(still)
    hud.say("탐정|...")
    check(hud.talk.position.y == 752 and hud.talk.modulate.a == 1 and not arrow.visible, "v0.1 remains static")
    state.unlock_old(["GFX_01", "GFX_02"])
    hud.apply_growth(state)
    hud.say("탐정|...\n탐정|...\n부엉이|...")
    var initial_x := arrow.position.x
    check(hud.talk.position.y > 696 and hud.talk.modulate.a < 1, "Letter starts below its baseline")
    await process_frame
    await snapshot("letter_start")
    await create_timer(0.26).timeout
    check(hud.talk.position.y == 696 and hud.talk.modulate.a == 1, "Letter lands once")
    check(arrow.position.x > initial_x and arrow.position.x <= initial_x + hud.motion.arrow_travel, "Arrow breath")
    hud.advance()
    check(hud.talk.get_node("Detective").rotation == 0, "Continued speech holds portrait still")
    hud.advance()
    check(hud.talk.modulate.a == 1 and hud.talk.get_node("Owl").visible, "Rapid input keeps the letter")
    await process_frame
    await snapshot("cut")
    hud.clear()
    check(hud.talk.get_node("Owl").scale == Vector2.ONE and hud.talk.get_node("Owl").rotation == 0, "Cutout reset")
    var anchor := Vector2(770, 500)
    var start: Vector2 = hud.card.position
    hud.panel("단서 가방", "붉은 송장", "...", "Tab   닫기", LETTER)
    check(hud.card.scale.x < 1 and hud.card.rotation < 0, "Card unfolds")
    await process_frame
    await snapshot("card_start")
    hud.clear()
    hud.panel("단서 가방", "붉은 송장", "...", "Tab   닫기", LETTER)
    check(hud.card.position.x > start.x and hud.card.modulate.a == 1, "Page turn keeps the backing")
    hud.clear()
    hud.select(1, "잘린 턱끈", anchor)
    hud.select(2, "붉은 송장", anchor)
    hud.select(3, "발자국", anchor)
    await create_timer(0.24).timeout
    check(is_equal_approx(hud.ring.get_node("Slot3").scale.x, 1.18), "Only latest item selected")
    check(is_equal_approx(hud.ring.get_node("Slot2").scale.x, 0.86), "Previous focus removed")
    hud.clear()
    var deadline := create_timer(0.25)
    while deadline.time_left > 0:
        # Field prompts and growth prompts can replace each other in one frame.
        hud.prompt.hide()
        hud.nearby("E   균열 수거", anchor)
        await process_frame
    check(hud.prompt.modulate.a == 1 and hud.prompt.scale == Vector2.ONE, "No repeated entrances")
    await snapshot("prompt")
    hud.clear()
    check(not hud.prompt.visible and not hud.card.visible and hud.card.position == start, "No ghosts")
    print("HUD transitions, fast input, selection and simultaneous field prompts")


func check_field_refresh() -> void:
    var talk: Panel = hud.talk
    var changes := [0]
    var count := func(): changes[0] += 1
    talk.theme_changed.connect(count)
    hud.apply_growth(null)
    hud.apply_growth(null)
    talk.theme_changed.disconnect(count)
    check(changes[0] == 0, "The same street art must not rebuild the dialogue theme")
    var page := preload("res://growth/state.gd").new()
    page.unlock_old(["UI_GUIDE"])
    hud.apply_growth(page)
    var frame := talk.get_theme_stylebox("panel")
    check(frame != hud.draft and talk.material == hud.graphite, "Decorations can return before color")
    page.unlock_old(["GFX_01"])
    hud.apply_growth(page)
    check(frame == talk.get_theme_stylebox("panel") and talk.material == null, "Paint changed with the same paper")
    hud.apply_growth(null)


func run() -> void:
    root.add_child(hud)
    hud.apply_growth(null)
    check_field_refresh()
    hud.say("탐정|사건 기록은 이게 다야?")
    check(hud.get_node("Screen/Talk/Detective").visible, "Prologue portrait")
    hud.apply_growth(state)
    hud.say("탐정|어쩐지. 뛰지도 못하고 가방도 안 열리더라.\n부엉이|걷기는 되지?")
    hud.hint("기송관 우체국   /   1화")
    hud.nearby("E   조사", Vector2(800, 630))
    check(not hud.get_node("Screen/Talk/Detective").visible, "Hide portrait")
    check(not hud.has_node("Screen/Card") and not hud.has_node("Screen/Ring"), "no unopened evidence panels in the field")
    for box in [hud.talk, hud.card, hud.notice, hud.prompt]:
        check(box.get_theme_stylebox("panel") == hud.draft, "Simple frame")
    await capture("plain")
    hud.advance()
    check(not hud.get_node("Screen/Talk/Owl").visible, "Hide partner")
    hud.panel("우체국", "이어하기", "마지막 기록이 남아 있어요.", "E   시작", LETTER)
    check(not hud.card.get_node("Item").visible, "Early panels have no illustration")
    state.unlock_old(["UI_LENS", "UI_RING"])
    hud.apply_growth(state)
    var summary := "중앙 의회 지구  /  기밀 화물  /  8kg\n붉은 검열인이 찍힌 운송장이야."
    hud.panel("단서 가방", "붉은 송장", summary, "A / D   넘기기      B   업적      Tab   닫기", LETTER)
    var body := hud.card.get_node("Body") as RichTextLabel
    check(hud.card.get_node("Item").material == hud.lens and body.text == summary, "Evidence lens")
    check(not hud.has_node("Screen/Ring"), "lens alone does not construct the evidence ring")
    await capture("lens")
    hud.clear()
    hud.select(1, "잘린 턱끈", Vector2(680, 750))
    check(hud.ring.visible and hud.ring.scale.is_equal_approx(Vector2.ONE),
            "the ring works before menu motion is restored")
    hud.clear()
    state.unlock_old(["UI_GUIDE"])
    hud.apply_growth(state)
    hud.select(1, "잘린 턱끈", Vector2(680, 750))
    check(hud.ring.visible and hud.ring.scale.x < 1, "Radial entry animation")
    check(hud.card.get_index() < hud.ring.get_index() and hud.ring.get_index() < hud.get_node("Screen/Matched").get_index(),
            "the active evidence and pinned match are drawn above the card")
    await create_timer(0.32).timeout
    hud.select(2, "붉은 송장", Vector2(680, 750))
    check(hud.ring.scale.is_equal_approx(Vector2.ONE), "Ring input cannot restart animation")
    state.badge("ACH_READ")
    state.unlock_old(["SYS_INTER", "GFX_03"])
    hud.apply_growth(state)
    hud.panel("단서 가방", "붉은 송장", summary, "A / D   넘기기      B   업적      Tab   닫기", LETTER)
    check("[b]8kg[/b]" in body.text, "Highlighted evidence")
    await capture("read")
    hud.panel("중앙역 / 심문", "마르코", "열차가 역을 지나갔던 시간을 물어보자.", "E   묻기", hud.FACES["마르코"][0])
    check(hud.card.get_node("Item").position.x < 44, "Interrogation cut-in")
    await capture("interview")
    hud.say("!토비|혼자 팔아먹으려고 훔쳤어요. 신문사랑은 상관없어요.")
    check("[u]" not in hud.talk.get_node("Body").text, "Unpurchased lie detector")
    state.unlock_old(["UI_BOARD"])
    hud.apply_growth(state)
    check("[u]" in hud.talk.get_node("Body").text, "Lie detector")
    await capture("lie")
    await transitions()
    check(review(), "HUD review ran to completion")
    if not errors:
        print("PASS growth HUD, lens, clue highlight, ring, interview, lie detector")
    quit(errors)
