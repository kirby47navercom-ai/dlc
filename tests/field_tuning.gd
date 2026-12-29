extends "res://tests/upper_routes.gd"
## Spend real stamps. A scouting trip must not consume an unvisited rift.


func photo(label: String) -> void:
    if not live:
        return
    await RenderingServer.frame_post_draw
    var dest := "user://"
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture-dir="):
            dest = arg.trim_prefix("--capture-dir=")
    check(root.get_texture().get_image().save_png(dest.path_join("tuned_" + label + ".png")) == OK,"capture")
    rendered += 1


func tune(id: String, steps: int) -> void:
    for i in steps:
        var old: int = game.state.stamps
        check(game.state.purchase(id) and game.state.stamps < old,"pay " + id)
    game.apply_growth()


func offers(language: int) -> void:
    game.hud.preferences.change("locale", language, false)
    game.hud.preferences.change("type_size", 2, false)
    game.growth.open()
    var shop = game.growth.shop
    await pause(32)
    for id in ["OC_AUTO","OC_GOLD","OC_WORLD","OC_SPEED","OC_YIELD"]:
        shop._jump_to(shop._locations[id])
        await pause(25)
        var field: Label = shop._choice.get_node("FieldUse")
        check(field.is_visible_in_tree() and field.text,"describe an actual new use")
        var title: Label = shop._choice.get_node("Name")
        var tag: Label = shop._choice.get_node("Tag")
        check(title.position.x+title.size.x+14 < tag.position.x,"title and note have separate margins")
        check(field.position.y+field.size.y+14 < shop._choice.get_node("Restore").position.y,"handle clears the note")
        await photo(id + str(language))
    await tap(KEY_ESCAPE)
    await pause(25)


func run() -> void:
    var prefs = preload("res://interface/front/preferences.gd").new()
    prefs.storage = file + ".settings"
    prefs.use_window = false
    root.add_child(prefs)
    begin_route(6)
    var state = game.state
    for upgrade in state.upgrades:
        state.unlock_old([upgrade.id])
    state.research.inherit_until(4)
    await enter(3)
    await offers(0)
    var field = game.growth
    var scout = field.get_node("Scout")
    var rift = field._rifts[2]
    await pilot.walk_to(rift.global_position.x - 630)
    field.area.mask = 0
    field.area.gold = 4
    field.refresh()
    tune("OC_GOLD",2)
    await tap(KEY_Q)
    check(game.thermal and not scout.visible,"tier two has no direction finder")
    await tap(KEY_Q)
    tune("OC_GOLD",1)
    tune("OC_AUTO",1)
    await tap(KEY_Q)
    await pause(35)
    check(scout.visible and scout.target==rift.source(), "exact golden seam")
    await photo("heat")
    await tap(KEY_Q)
    await pause(89)
    check(not scout.visible and field.area.mask == 0, "glint expires, no auto pickup")
    state.runs.sweep_walk = state.sweep_distance()
    state.runs.sweep_cd = 0
    await pilot.walk_to(rift.global_position.x - 190)
    check(field.salvage.catch_left>0,"walking winds Otto up")
    var before: int = state.stamps
    await tap(KEY_E)
    await pause(47)
    check(scout.perch.is_finite() and game.owl.global_position.y < hero.global_position.y - 185,"Otto goes up")
    check(state.stamps>before and not field.salvage.catch_left and field.area.mask==0,"pay only the normal high five")
    await photo("scout")
    await pause(76)
    check(not scout.visible,"Otto returns")
    field.area.mask = 4
    field.refresh()
    await tap(KEY_R)
    await pause(34)
    check(scout._treasure in ["3:diary","3:chest"] and scout.target!=rift.source(),"nearest remaining rare")
    await photo("echo")
    await enter(4)
    check(not scout.visible and not scout.target.is_finite() and not scout.perch.is_finite(),"leave no glint behind")
    game.record.mark("4:chest")
    field.area.gold = 0
    field.refresh()
    await tap(KEY_R)
    check(not scout.visible,"no made-up target")
    await offers(1)
    print("PASS Field tuning · %d captures" % rendered)
    await finish_route()
