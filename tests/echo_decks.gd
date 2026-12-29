extends "res://tests/upper_routes.gd"
## No teleports. Compare the same jump before and after recovering the echo.
var images := 0


func photo(label: String) -> void:
    if not live:
        return
    await RenderingServer.frame_post_draw
    var destination := "user://"
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture-dir="):
            destination = arg.trim_prefix("--capture-dir=")
    check(root.get_texture().get_image().save_png(destination.path_join("echo_"+label+".png"))==OK, "capture")
    images += 1


func run() -> void:
    begin_route(5)
    var state = game.state
    state.unlock_old(["MOV_BASE","MOV_AGILE","MOV_DASH","MOV_WIRE","GFX_01","GFX_02","GFX_03",
        "GFX_04","GFX_05","GFX_06","GFX_07","ANI_01","ANI_02","ANI_03","ANI_04","ANI_05","ANI_06"])
    state.research.inherit_until(5)
    state.research.prove("bridge")
    check(not state.echo_decks(),"a bridge alone doesn't grant the echo")
    state.unlock_old(["SYS_ECHO"])
    state.research.facts.erase("loop")
    check(not state.echo_decks(),"a tool alone doesn't grant the echo")
    state.research.prove("loop")
    check(state.echo_decks(),"combine a tool and two deductions")
    await enter(5)
    await pilot.walk_to(5300)
    var lower: StaticBody2D = game.street.get_node("Paths/Control2")
    await pilot.leap_to(lower)
    await pilot.jump("Slip")
    await pause(8)
    var old = game.roofs.get_node("Decks/Slip")
    var next = game.roofs.get_node("Decks/Shaft")
    var far_deck = game.roofs.get_node("Decks/Log")
    check(old.available and not next.available and far_deck.available, "before switch")
    await tap(KEY_T)
    await pause(14)
    check(hero.is_on_floor() and old.available and next.available and not far_deck.available, "preserve only the launch ledge")
    check(old.echo_left > 1.5 and game.roofs.echo_deck == old and not old.get_node("Surface").disabled, "physical echo")
    await photo("full")
    await tap(KEY_T)
    await pause(6)
    check(not game.roofs.echo_deck and old.available and old.echo_left == 0 and not next.available, "return restores solid platform")
    await tap(KEY_T)
    await pause(40)
    game.growth.dossier.open()
    var time: float = old.echo_left
    await pause(140)
    check(is_equal_approx(time,old.echo_left), "time stands still with casebook open")
    await tap(KEY_ESCAPE)
    game.apply_growth()
    await pause(27)
    check(hero.is_on_floor() and old.echo_left < 1, "no extension from visual refresh")
    await photo("fading")
    await pause(100)
    check(not old.available and old.get_node("Surface").disabled and not game.roofs.echo_deck, "echo expires")
    check(hero.is_on_floor() and absf(hero.position.y - lower.position.y) < 3, "safe drop to control deck")
    await pilot.jump("Slip")
    await tap(KEY_T)
    await pause(10)
    await pilot.jump("Shaft", true)
    check(hero.is_on_floor() and next.available, "launch from echo to new ledge")
    await pause(6)
    await tap(KEY_T)
    check(next.echo_left > 0 and game.roofs.echo_deck == next, "other layer can hold a launch too")
    await photo("reverse")
    await enter(4)
    check(not game.roofs.echo_deck, "no support travels between districts")
    print("PASS Echo ledge · %d captures" % images)
    await finish_route()
