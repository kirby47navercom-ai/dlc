extends SceneTree
## godot --headless --script res://city/book/test_hud.gd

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


func run() -> void:
    root.add_child(hud)
    hud.apply_growth(null)
    hud.say("탐정|사건 기록은 이게 다야?")
    check(hud.get_node("Screen/Talk/Detective").visible, "Prologue portrait")
    hud.apply_growth(state)
    hud.say("탐정|어쩐지. 뛰지도 못하고 가방도 안 열리더라.\n부엉이|걷기는 되지?")
    hud.hint("기송관 우체국   /   1화")
    hud.nearby("E   조사", Vector2(800, 630))
    check(not hud.get_node("Screen/Talk/Detective").visible, "Hide portrait")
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
    await capture("lens")
    hud.clear()
    hud.select(1, "잘린 턱끈", Vector2(680, 750))
    check(hud.ring.visible and hud.ring.scale.x < 1, "Radial entry animation")
    await create_timer(0.32).timeout
    hud.select(2, "붉은 송장", Vector2(680, 750))
    check(hud.ring.scale.is_equal_approx(Vector2.ONE), "Ring input cannot restart animation")
    state.badge("ACH_READ")
    state.unlock_old(["UI_GUIDE", "SYS_INTER", "GFX_03"])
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
    if not errors:
        print("PASS growth HUD, lens, clue highlight, ring, interview, lie detector")
    quit(errors)
