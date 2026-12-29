extends SceneTree
## Drive the shipping scene through the first case handoff, then use a completed
## save fixture to check travel, revisits and every optional reward without grinding.
const MAIN := preload("res://scenes/main.tscn")
const Record := preload("res://city/record.gd")
const Growth := preload("res://growth/state.gd")
var save := "user://city_revisit_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var app
var game
var capture := ""


func _initialize() -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture-dir=") and DisplayServer.get_name() != "headless":
            capture = arg.trim_prefix("--capture-dir=")
    run.call_deferred()


func expect(ok: bool, label: String) -> void:
    if not ok:
        printerr("FAIL revisit ", label)
        quit(1)


func wait_frames(n: int) -> void:
    for i in n:
        await physics_frame


func snap(label: String) -> void:
    if capture.is_empty():
        return
    await wait_frames(28)
    await RenderingServer.frame_post_draw
    var img := root.get_texture().get_image()
    img.save_png(capture.path_join(label + ".png"))
    img.resize(960,540,Image.INTERPOLATE_LANCZOS)
    img.save_jpg(capture.path_join(label + ".jpg"), 0.96)


func tap(code := KEY_E) -> void:
    for down in [true,false]:
        var event := InputEventKey.new()
        event.keycode = code
        event.physical_keycode = code
        event.pressed = down
        Input.parse_input_event(event)
        await wait_frames(2)


func clear_lines() -> void:
    for i in 24:
        if game.mode != game.Mode.TALK:
            break
        await tap()
    expect(game.mode == game.Mode.FIELD, "field control")


func spawn() -> void:
    app = MAIN.instantiate()
    app.get_node("Investigation").save_path = save
    root.add_child(app)
    await wait_frames(6)
    expect(app.mode == app.Mode.END, "continue prompt")
    await tap()
    await wait_frames(6)
    game = app.city
    expect(is_instance_valid(game), "city handoff")
    await clear_lines()


func unload() -> void:
    game.music.stop_all()
    app.queue_free()
    await wait_frames(6)
    var deadline := Time.get_ticks_msec() + 230
    while Time.get_ticks_msec() < deadline:
        OS.delay_msec(2)
        await process_frame


func approach(id: String, ground := false) -> void:
    var target: Vector2 = game.points.get_node(id).position
    if ground:
        target.y = 772
    game.hero.position = target - Vector2(95,0)
    game.hero.velocity = Vector2.ZERO
    await wait_frames(6)


func get_bonus(id: String, key := KEY_E) -> void:
    await approach(id)
    if id == "heat":
        await tap(KEY_Q)
    if id == "diary":
        await approach("Hook",true)
        await tap(KEY_F)
        await wait_frames(46)
    await tap(key)
    expect(game.has(id), "%d:%s" % [game.zone,id])
    var reply := ""
    if id == "diary":
        reply = game.chapter.diary_known
    elif id == "heat":
        reply = game.chapter.journal_known
    elif id == "delivery":
        reply = game.story.delivery_signal
    elif id == "chest" and game.zone == 0:
        reply = game.chapter.bonus_returned
    if reply:
        expect(reply in game.hud._lines, "late reply in the actual conversation "+id)
    await clear_lines()


func check_discovery_order() -> void:
    var logbook := Record.new()
    var story = game.story
    var post: Node = story.get_child(0)
    var foundry: Node = story.get_child(2)
    var garden: Node = story.get_child(3)
    for first in [1,2]:
        logbook.flags.clear()
        var second: int = 3-first
        expect(story.collectible(logbook,first,"echo")==story.get_child(first).echo,"only one digit")
        logbook.flags["%d:echo" % first]=true
        var pair: String=story.collectible(logbook,second,"echo")
        var other: Node=story.get_child(second)
        expect(pair.get_slice("\n",0)==other.echo.get_slice("\n",0),"preserve observation")
        expect(pair.get_slice("\n",1)==other.echo_pair and "2" in pair and "8" in pair,"both digits, either order")
    logbook.flags.clear()
    expect(story.collectible(logbook,0,"delivery")==story.delivery,"no early obituary")
    expect(story.collectible(logbook,0,"diary")==post.diary,"unknown sender")
    expect(story.collectible(logbook,2,"heat")==foundry.journal,"route not yet proved")
    logbook.flags["2:diary"]=true
    expect(post.diary_known in story.collectible(logbook,0,"diary"),"foundry diary before post")
    logbook.flags.clear()
    var evidence=logbook.growth.research
    var tower: Node = story.get_child(6)
    expect(story.collectible(logbook,6,"echo") == tower.echo_pending, "no reverse cue before experiment")
    expect(story.collectible(logbook,0,"echo") == post.echo, "unknown courier")
    logbook.flags["5:asked"] = true
    expect(post.echo_known in story.collectible(logbook,0,"echo"), "Toby admitted the signal")
    evidence.prove("reverse")
    expect(story.collectible(logbook,6,"echo") == tower.echo, "reverse cue after proof")
    var unread: String = story.collectible(logbook,2,"heat")
    expect("녹이" not in unread and "유리 온실" not in unread, "the slip and destination need separate proofs")
    evidence.prove("ticket")
    var partial: String = story.collectible(logbook,2,"heat")
    expect(foundry.journal_detail in partial and "유리 온실" not in partial, "read the two instructions before naming the route")
    evidence.prove("cart")
    evidence.prove("punch")
    expect(story.collectible(logbook,2,"heat")==foundry.journal_detail+"\n"+foundry.journal_known,"known destination")
    expect(story.delivery_signal in story.collectible(logbook,0,"delivery"),"revised hypothesis before printing")
    expect(story.collectible(logbook,2,"diary")==foundry.diary,"diary still a lead")
    evidence.prove("diary")
    expect(post.diary_known in story.collectible(logbook,0,"diary"),"sender proved without optional pages")
    var reread: String=story.collectible(logbook,2,"diary")
    expect(foundry.diary_known in reread and reread.get_slice("\n",2)==foundry.diary.get_slice("\n",2),"Nora still answers Otto")
    expect(story.collectible(logbook,3,"diary")==garden.diary,"before the choice")
    logbook.flags["5:won"]=true
    expect(garden.diary_known in story.collectible(logbook,3,"diary"),"after the choice")
    expect(story.collectible(logbook,0,"chest")==post.bonus,"before delivery")
    var press: Node = story.get_child(4)
    expect(story.collectible(logbook,4,"chest")==press.bonus, "no promise before the correction film")
    evidence.negatives.inherit({"paper":true})
    expect(story.collectible(logbook,4,"chest")==press.bonus_promised, "Leo remembers a promise already heard")
    logbook.level=6
    logbook.flags["6:won"]=true
    logbook.flags.square=true
    expect(not story.quiet_bench.is_empty() and not "부엉이|" in story.quiet_bench, "no reply at the bench")
    for tag in Record.RARE:
        var parts: PackedStringArray=tag.split(":")
        var line: String=story.collectible(logbook,int(parts[0]),parts[1])
        expect(not line.is_empty() and not "부엉이|" in line, "Nora can read the clue without Otto "+tag)
    var hothouse: String = story.collectible(logbook,3,"chest")
    expect("클라라@" in hothouse and "부엉이|" not in hothouse, "Clara still replies")
    logbook.level=7
    expect(story.delivery_closed in story.collectible(logbook,0,"delivery"), "delivery after ending")
    expect(story.safe_closed in story.collectible(logbook,0,"safe"), "safe after ending")
    expect(post.bonus_returned in story.collectible(logbook,0,"chest"), "Otto speaks again after repair")
    var notes: Resource = preload("res://reconstruction/crossings/sparks.tres")
    var shelf: String=notes.conversation(0,true)
    var floor_route: String=notes.conversation(1,true)
    expect("아이들" in shelf and "아이들" not in floor_route.get_slice("그레타@",0), "the floor alone never identifies the notes")
    expect("쪽지" in floor_route and notes.conversation(1,false)==notes.route_b, "Greta supplies the missing information once")
    logbook.free()


func ride_lift(destination: int) -> void:
    var gate: Sprite2D = game.points.get_node("Lift/Icon")
    var before: int = gate.frame
    await tap()
    expect(game.mode == game.Mode.BUSY and gate.frame >= before, "lift opens from its present pose")
    for i in 42:
        if game.zone == destination:
            break
        await physics_frame
    expect(game.zone == destination and game.hero.position.x > 5800, "lift to zone %d" % destination)
    await wait_frames(5)
    expect(game.points.get_node("Lift/Icon").frame > 0, "arrival gate still closing")


func run() -> void:
    var book := FileAccess.open(save, FileAccess.WRITE)
    book.store_string('{"version":1,"stage":6,"evidence":31,"solved":7,"x":4400}')
    book.close()
    await spawn()
    expect(game.zone == 1 and game.record.level == 1, "first station")
    check_discovery_order()
    await tap(KEY_M)
    expect(game.mode == game.Mode.FIELD, "map locked")
    await unload()
    var fixture := Record.new()
    fixture.save_path = save + ".city"
    fixture.level = 7
    for i in range(1,7):
        for event in ["npc","a","b","won","visited"]:
            fixture.flags["%d:%s" % [i,event]] = true
    fixture.flags.square = true
    fixture.growth = Growth.new()
    fixture.growth.migrate_city(7, fixture.flags, 0, 60, 700)
    expect(fixture.save_game(), "completed record accepts StringName flags")
    fixture.free()
    await spawn()
    expect(game.state.has("UI_MAP") and game.state.has("UI_BOARD"), "old map and notes")
    var balance: int = game.state.stamps
    var points: int = game.state.xp
    game.state.runs["errand%d" % game.zone] = 193  # 부탁은 끝난 뒤의 질문을 본다.
    await approach("NPC")
    await tap()
    await clear_lines()
    await tap()
    await tap()
    await clear_lines()
    expect(game.has("asked"), "delivery lead")
    for i in [1,2,3,4,0]:
        if i == 2:
            await tap(KEY_M)
            await tap(KEY_D)
            await snap("railmap")
            await tap()
            await wait_frames(6)
            await clear_lines()
            expect(game.zone == 2, "M travel")
        else:
            game.travel(i)
            await wait_frames(6)
            await clear_lines()
        if i in [1,2]:
            await tap(KEY_R)
            expect((game.chapter.echo_pair in game.hud._lines)==(i==2), "second echo returns to safe")
            await clear_lines()
            expect(game.has("echo"), "safe combination")
            await get_bonus("heat")
        if i < 4:
            await get_bonus("diary")
        await get_bonus("chest",KEY_X)
    await approach("Lift")
    await ride_lift(1)
    await ride_lift(6)
    game.travel(0)
    await wait_frames(5)
    await get_bonus("safe")
    await get_bonus("delivery")
    expect(game.record.count_rare() == 15 and game.record.stamps() == balance + 17, "15 collectibles and +17 stamps")
    expect(game.state.xp == points + 160 and not game.state.has("ACH_100"), "full collection before full restoration")
    await tap(KEY_TAB)
    await tap()
    await tap()
    expect(game.story.conclusion(game.record) == 3,"the ending revises the original theory")
    expect(game.get_node("Book/Notes/Case/Connection").text == game.story.findings[3], "post-office evidence after the ending")
    await snap("journal")
    await tap(KEY_TAB)
    # The old fixture predates the film branch. Earn any shortfall through repeatable patrols.
    var remaining := 0
    for item in game.state.upgrades:
        if not game.state.has(item.id):
            remaining += item.cost
    for i in 10:
        if game.state.stamps >= remaining:
            break
        game.state.reward("patrol")
    expect(game.state.stamps >= remaining, "old save can finish within ten patrols")
    for item in game.state.upgrades:
        if not game.state.has(item.id):
            expect(game.state.purchase(item.id), "last purchases " + item.id)
    game.apply_growth()
    expect(game.state.has("ACH_100"), "all upgrades and collectibles")
    game.record.save_game()
    await wait_frames(4)
    expect(game.mode == game.Mode.FIELD, "legacy stamp waits for the notebook")
    await tap(KEY_TAB)
    expect(game.mode == game.Mode.TALK, "final stamp story")
    for i in 12:
        if game.mode != game.Mode.TALK:
            break
        await tap()
    expect(game.growth.press.visible and game.growth.press.is_album, "legacy album")
    await tap(KEY_ESCAPE)
    expect(game.mode == game.Mode.BOOK and game.state.runs.album == Growth.Album.ANGLED, "skip still files stamp")
    await tap(KEY_ESCAPE)
    await approach("Seat")
    await tap()
    await snap("bench_ending")
    await clear_lines()
    await unload()
    await spawn()
    expect(game.record.count_rare() == 15 and game.record.level == 7, "complete reload")
    expect(game.state.runs.album == Growth.Album.ANGLED and not game.growth.press.visible, "skipped stamp kept after reload")
    expect(game.state.has("ACH_100") and game.get_node("Owl/Gold").visible, "golden lens")
    await unload()
    app = MAIN.instantiate()
    app.get_node("Investigation").save_path = save
    root.add_child(app)
    await wait_frames(6)
    await tap(KEY_R)
    await tap(KEY_R)
    expect(not FileAccess.file_exists(save) and not FileAccess.file_exists(save+".city"), "reset")
    app.queue_free()
    await wait_frames(6)
    var deadline := Time.get_ticks_msec() + 230
    while Time.get_ticks_msec() < deadline:
        OS.delay_msec(2)
        await process_frame
    print("PASS main handoff, train map, diary, all 15 collectibles, bench, restart")
    quit()
