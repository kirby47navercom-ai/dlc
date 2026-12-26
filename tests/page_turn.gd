extends "res://city/book/test_book.gd"
## Inspect both faces at the start, over the stitching and on landing.
## Add -- --capture-dir=<folder> to keep the rendered spreads.
const LEFT := Rect2i(274,112,313,466)
const RIGHT := Rect2i(1013,112,313,466)
const LIFT := Rect2i(663,5,274,33)
var path := ""
var drawn := 0
var machine := preload("res://growth/press/Press.tscn").instantiate()


func frames(count: int) -> void:
    for i in count:
        await process_frame


func sample(tag: String) -> Image:
    await process_frame
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    if image.get_width() != 1600:
        image.resize(1600,900,Image.INTERPOLATE_BILINEAR)
    if not path.is_empty() and not tag.begins_with("wide_"):
        check(image.save_png(path.path_join("leaf_" + tag + ".png")) == OK,"Write " + tag)
    drawn += int(not tag.begins_with("wide_"))
    return image


func difference(a: Image, b: Image, rect: Rect2i) -> float:
    var total := 0.0
    var count := 0
    for y in range(rect.position.y,rect.end.y,4):
        for x in range(rect.position.x,rect.end.x,4):
            var c := a.get_pixel(x,y) - b.get_pixel(x,y)
            total += absf(c.r) + absf(c.g) + absf(c.b)
            count += 1
    return total / (3.0 * count)


func rested(leaf: Node, tag: String) -> void:
    check(not leaf.visible and leaf.cache.get_child_count() == 0,tag + " no old page")
    check(leaf.cache.render_target_update_mode == SubViewport.UPDATE_DISABLED,tag + " idle viewport")
    for face in ["Leaf","Reverse","Under"]:
        check(leaf.get_node(face).material.get_shader_parameter("previous") == null,tag + " released " + face)


func moving(leaf: Node, dir: int, tag: String) -> void:
    check(leaf.visible and leaf.cache.get_child_count() == 0 and leaf._writer.get_child_count() == 0,tag + " no controls copied")
    check(leaf.cache.gui_disable_input and leaf._writer.gui_disable_input,tag + " inert paper")
    check(leaf.cache.render_target_update_mode == SubViewport.UPDATE_DISABLED,tag + " front is frozen")
    check(leaf._writer.render_target_update_mode != SubViewport.UPDATE_DISABLED,tag + " new page drawn")
    check((leaf.cache.canvas_cull_mask & leaf.visibility_layer) == 0,tag + " no feedback")
    check(leaf.get_node("Leaf").material.get_shader_parameter("direction") == dir,tag + " direction")
    check(leaf.get_node("Reverse").material.get_shader_parameter("verso") == true,tag + " back face")


func inspect_reversal(leaf: Node) -> void:
    var first: int = book._at
    var live := DisplayServer.get_name() != "headless"
    var actual: Image
    if live:
        # Record the *flat* second page independently of the two offscreen targets.
        press(KEY_RIGHT)
        leaf.cancel()
        actual = await sample("rapid_plain")
        press(KEY_LEFT)
        leaf.cancel()
        await frames(3)
    press(KEY_RIGHT)
    moving(leaf,1,"Forward")
    var frozen: Texture2D = leaf.get_node("Leaf").material.get_shader_parameter("previous")
    press(KEY_LEFT)
    press(KEY_RIGHT)
    check(frozen == leaf.get_node("Leaf").material.get_shader_parameter("previous"),"repeat within one frame retains the printed page")
    if live:
        leaf._animation.pause()
        leaf._bend(.36)
        var mid := await sample("rapid_curl")
        var ready: Image = leaf._writer.get_texture().get_image()
        check(difference(ready,actual,LEFT) < .009,"next case cached with no curl")
        check(difference(mid,ready,LEFT) > .02,"visible page and print are separate")
        check(leaf._writer.render_target_update_mode == SubViewport.UPDATE_DISABLED,"no recurring cache draw")
    press(KEY_LEFT)
    moving(leaf,-1,"Reverse before landing")
    check(first == book._at, "no skipped entry")
    if live:
        leaf._animation.pause()
        var start := await sample("rapid_reverse")
        check(frozen != leaf.get_node("Leaf").material.get_shader_parameter("previous"),"surfaces exchange once")
        for box in [LEFT,RIGHT]:
            check(difference(start,actual,box) < .009,"reverse starts on a clean spread")
    leaf.cancel()
    await frames(2)


func released(leaf: Node, tag: String) -> void:
    rested(leaf,tag)
    check(leaf._writer.render_target_update_mode == SubViewport.UPDATE_DISABLED,tag + " stops drawing")


func small_surfaces(leaf: Node, tag: String) -> void:
    for target in [leaf.cache, leaf._writer]:
        check(target.size == Vector2i(2, 2) and target.render_target_update_mode == SubViewport.UPDATE_DISABLED,
                tag + " leaves no full-size print")


func inspect_turn(tag: String, code: Key, dir: int, tower := false) -> void:
    var leaf := (machine if tower else book).get_node("Turn")
    var rendered := DisplayServer.get_name() != "headless"
    var old: Image
    if rendered:
        old = await sample(tag + "_before")
    if tower:
        machine.key(code)
        check(machine.phase == machine.Phase.FLY and machine.track.flying,"Rail starts on selection")
        check(is_equal_approx(machine.track.wait,machine.Data.gaps[0] + machine.flip_time),"Initial beat")
    else:
        press(code)
    moving(leaf,dir,tag)
    if rendered:
        leaf._animation.pause()
        var start := await sample(tag + "_start")
        leaf._bend(.30)
        var bend := await sample(tag + "_curl")
        leaf._bend(.51)
        var mid := await sample(tag + "_spine")
        leaf._bend(.72)
        var verso := await sample(tag + "_reverse")
        leaf._bend(1.)
        var end := await sample(tag + "_end")
        leaf.cancel()
        var landed := await sample(tag + "_landed")
        var origin := LEFT if dir > 0 else RIGHT
        var target := RIGHT if dir > 0 else LEFT
        # The turning sheet is a 900p print, so its lettering softens briefly at other window sizes.
        var limit := .02 if tag.begins_with("wide_") else .009
        for rect in [LEFT,RIGHT]:
            check(difference(old,start,rect) < limit,tag + " recto matches original")
            check(difference(end,landed,rect) < limit,tag + " verso in reading order")
        check(difference(mid,old,origin) < maxf(limit,.012),tag + " resting page stays still")
        check(difference(mid,landed,target) < .012,tag + " next page revealed")
        check(difference(bend,old,target) > .02,tag + " front bends")
        check(difference(verso,landed,origin) > .02,tag + " back unfurls")
        check(difference(mid,old,LIFT) > .012,tag + " free corner rises")
        check(difference(mid,old,Rect2i(0,0,70,645)) < .001,tag + " fixed desk")
    else:
        # A fixed frame count can sample an unfinished turn on a 240 Hz run.
        await create_timer(maxf(leaf.index_time, leaf.normal) + 0.05).timeout
    rested(leaf,tag)


func run() -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture-dir="):
            path = arg.trim_prefix("--capture-dir=")
    root.add_child(book)
    var leaf := book.get_node("Turn")
    check(not book.has_node("Route") and not book.has_node("Notes"),"No unused sheets before opening")
    book.open(false,story,record,"")
    var page: Control = book.get_node("Notes/Case")
    var origin := page.position
    var first: int = book._at
    press(KEY_D)
    check(first != book._at,"Navigation available before restoration")
    released(leaf,"Locked")
    small_surfaces(leaf, "Locked book")
    check(not book.has_node("Exhibit"), "letter press stays unmounted until a letter is read")
    press(KEY_F2)
    released(leaf,"Locked ledger")
    press(KEY_F2)
    press(KEY_ESCAPE)
    for i in range(1,7):
        for key in record.REWARDS:
            record.mark("%d:%s" % [i,key])
        record.growth.research.inherit_until(i+1)
        record.repair()
    for tag in record.RARE:
        record.mark(tag)
    for item in record.growth.upgrades:
        record.growth.unlock_old([item.id])
    record.growth.completion()
    record.repair()
    book.open(false,story,record,story.bench.split("\n")[0].get_slice("|",1))
    await frames(68)
    check(leaf._writer.size == leaf.print_size and leaf.cache.size == Vector2i(2, 2),
            "only one surface before turning")
    await inspect_turn("case",KEY_D,1)
    if DisplayServer.get_name() != "headless":
        check(leaf.cache.size == leaf.print_size, "frozen side draws at full size")
    check(page.position == origin and book._at == 2,"Next case without translation")
    await inspect_turn("back",KEY_A,-1)
    check(page.position == origin and book._at == 1,"Previous case without translation")
    await inspect_turn("index",KEY_F2,1)
    check(book.get_node("Notes/Ledger").visible,"Open index")
    await inspect_turn("return",KEY_ESCAPE,-1)
    check(page.visible,"Dismiss index")
    if DisplayServer.get_name() != "headless":
        # Away from 1600 x 900 the root canvas renders at the window's own density.
        var before := root.size
        root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
        for size: Vector2i in [Vector2i(2560,1440), Vector2i(1280,720)]:
            root.size = size
            await frames(8)
            await inspect_turn("wide_case_%d" % size.x,KEY_D,1)
            await inspect_turn("wide_back_%d" % size.x,KEY_A,-1)
        root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
        root.size = before
        await frames(8)
    await inspect_reversal(leaf)
    click(page.get_node("Next"))
    moving(leaf,1,"Click")
    click(page.get_node("Prev"))
    moving(leaf,-1,"Click during turn")
    await create_timer(leaf.quick + 0.05).timeout
    rested(leaf,"Rapid finish")
    first = book._at
    press(KEY_D,true)
    check(book._at == first,"Ignore key repeat")
    for i in 24:
        press(KEY_RIGHT)
        moving(leaf,1,"Consecutive commands")
        check(book._at == (first + i + 1) % 7 and page.position == origin,"Immediate destination")
    press(KEY_F1)
    check(book.get_node("Notes/Insert").visible,"Lift insert")
    rested(leaf,"Insert")
    press(KEY_ESCAPE)
    press(KEY_LEFT)
    press(KEY_E)
    rested(leaf,"Clue selection")
    press(KEY_RIGHT)
    press(KEY_M)
    released(leaf,"Map")
    press(KEY_TAB)
    press(KEY_D)
    press(KEY_ESCAPE)
    released(leaf,"Close")
    check(not leaf.get_node("Rustle").playing,"No sound after dismissal")
    # Shorten just the test timer. A rapid reopen must cancel a scheduled release.
    var release: Timer = leaf.get_node("Release")
    check(not release.is_stopped(), "close schedules the release")
    release.start(0.05)
    book.open(false,story,record,"")
    await frames(12)
    check(release.is_stopped() and leaf._writer.size == leaf.print_size, "reopen keeps the latest page")
    press(KEY_ESCAPE)
    paused = true
    await create_timer(0.10).timeout
    paused = false
    small_surfaces(leaf, "Closed during pause")
    book.open(true,story,record,"")
    small_surfaces(leaf, "Map")
    press(KEY_TAB)
    await frames(55)
    check(release.is_stopped() and leaf._writer.size == leaf.print_size, "print available again")
    press(KEY_ESCAPE)
    root.add_child(machine)
    machine.open_relay(false,false)
    machine.key(KEY_E)
    released(machine.get_node("Turn"),"Tower before restoration")
    small_surfaces(machine.get_node("Turn"), "Locked tower")
    machine.key(KEY_ESCAPE)
    machine.open_relay(true,true)
    await frames(68)
    await inspect_turn("tower",KEY_E,1,true)
    machine.key(KEY_ESCAPE)
    machine.open_relay(true,true)
    machine.key(KEY_E)
    moving(machine.get_node("Turn"),1,"Pick early")
    machine.key(KEY_ESCAPE)
    released(machine.get_node("Turn"),"Tower close")
    machine.queue_free()
    book.queue_free()
    record.free()
    story.free()
    # The dummy audio mixer advances in real time even at a fixed test frame rate.
    var deadline := Time.get_ticks_msec() + 250
    while Time.get_ticks_msec() < deadline:
        OS.delay_msec(2)
        await process_frame
    print("Page turn: journal, index, tower, %d rendered frames, %d failures" % [drawn,failures])
    quit(1 if failures else 0)
