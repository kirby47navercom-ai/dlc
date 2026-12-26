extends "res://tests/automation.gd"
## Godot --script res://tests/return_mail.gd -- --capture-dir=<directory>
## Test an early reading, the mandatory challenge and the same document after delivery.

const Mouse := preload("res://tests/pointer_input.gd")

var live := DisplayServer.get_name() != "headless"
var drawn := 0


func capture(label: String) -> void:
    if not live:
        return
    await RenderingServer.frame_post_draw
    var picture := root.get_texture().get_image()
    check(picture.get_size() == Vector2i(1600,900),"window size")
    if not evidence_dir.is_empty():
        check(picture.save_png(evidence_dir.path_join("post_"+label+".png")) == OK,"capture "+label)
    drawn += 1


func visit() -> void:
    spawn()
    await frames(18)
    var h = game.hud
    var post = h.exhibit
    check(not post.visible and h.talk.get_node("Speaker").text == "노라","street before letter")
    await tap()
    await frames(8)
    check(post.visible and post.is_processing(),"unfold")
    await capture("opening")
    await frames(23)
    var page = post.get_node("Print/Writ")
    check("노라 린덴" in page.get_node("Addressee").text and "8kg" in page.get_node("Request").text,"commission")
    check("10시 15분" in page.get_node("Appointment").text and "3번 운송구" in page.get_node("Appointment").text,"place and time")
    check(not post.is_processing() and not post.get_node("Letter/Imprint").visible,"unsigned letter")
    await capture("letter")
    await tap()
    check(post.visible and h.talk.get_node("Speaker").text == "오토","Otto responds")
    await tap()
    check(post.visible and "마름모" in h._spoken,"first mark")
    await tap()
    check(not post.visible,"clear sightline to capsule")
    await tap()
    await tap(KEY_TAB)
    await frames(31)
    check(post.visible and not h.card.visible,"archive before confiscation")
    await tap(KEY_ESCAPE)
    check(not post.visible and game.mode == Mode.FIELD,"return to street")
    game.queue_free()
    await frames(4)


func advance_city() -> void:
    for n in 30:
        if city.mode != city.Mode.TALK:
            return
        await tap()
    check(false,"dialogue stalled")


func recall(expected: int) -> void:
    var diary = city.notebook
    if expected == 3:
        await tap(KEY_TAB)
        check(city.mode == city.Mode.TALK, "the first notebook visit offers the album stamp")
        await advance_city()
        check(city.growth.press.visible and city.growth.press.is_album, "album stamp before the archive")
        await tap(KEY_ESCAPE)
        check(city.mode == city.Mode.BOOK and diary.visible, "return to the notebook after stamping")
    else:
        diary.open(false,city.story,city.record,city.goal())
    diary._turn(-diary._at)
    await frames(28)
    check(diary._at == 0 and city.story.conclusion(city.record) == expected,"state of first conclusion")
    var note = diary.get_node("Notes/Case/Theory")
    check(note.visible and note.get_node("Correction").visible == (expected > 0),"strike out the first hypothesis")
    var reader = diary.get_node("Notes/Record/Marginalia/Reading")
    var start: int = reader.frame
    await frames(12)
    check(reader.is_visible_in_tree() and reader.frame != start,"living notebook")
    await capture("deduction"+str(expected))
    diary._choose(0)
    diary._choose(1)
    check(diary.get_node("Notes/Case/Connection").text == city.story.findings[expected],"paired evidence")
    if expected == 3:
        var input := InputEventKey.new()
        input.pressed = true
        input.physical_keycode = KEY_F
        diary.handle_key(input)
        await frames(32)
        var letter = diary.get_node("Exhibit")
        check(letter.visible and letter.get_node("Letter/Imprint").visible,"delivered in archive")
        await capture("receipt")
        input.physical_keycode = KEY_RIGHT
        diary.handle_key(input)
        check(diary._at == 0,"modal letter owns input")
        input.physical_keycode = KEY_ESCAPE
        diary.handle_key(input)
        check(not letter.visible,"archive closes")
        input.physical_keycode = KEY_F
        diary.handle_key(input)
        await frames(32)
        var close: Control = letter.get_node("Ask/Close")
        var page := Rect2(Vector2.ZERO, letter.size)
        check(letter.visibility_layer == diary.get_node("Turn").visibility_layer
                and close.is_visible_in_tree() and page.encloses(close.get_global_rect())
                and close.get_global_rect().position.y > 0.5 * page.size.y,
                "letter close prompt stays beneath the receipt and outside the page prints")
        await Mouse.hit(close)
        check(not letter.visible and diary.visible and diary._at == 0,
                "clicking the receipt closes only the letter")
    diary._close()
    await frames(4)
    check(not diary.is_processing(),"no hidden film")


func next_district() -> void:
    for id in city.record.REWARDS:
        city.record.mark("%d:%s" % [city.record.level,id])
    city.state.research.inherit_until(city.record.level+1)
    check(city.record.repair(),"next district")


func canal() -> void:
    await station()
    city.state.earn(240,1560)
    for item in city.state.upgrades:
        if not city.state.has(item.id) and item.id != "SYS_OWL":
            check(city.state.purchase(item.id),"fixture purchase "+item.id)
    city.state.prior_film = false
    city.apply_growth()
    await recall(0)
    for i in 4:
        next_district()
    await city.travel(5)
    await advance_city()
    await recall(1)
    actor.position = city.points.get_node("NPC").position - Vector2(125,0)
    actor.get_node("Follow").reset_smoothing()
    await frames(30)
    await tap()
    await advance_city()
    check(city.has("npc") and not city.has("asked"),"unverified alibi")
    var balance := Vector2i(city.state.stamps,city.state.xp)
    await tap()
    await frames(22)
    await capture("interview")
    await tap()
    var h = city.hud
    var post = h.exhibit
    check(city.mode == city.Mode.PROOF and h.ring.visible and post.visible,"choose the evidence")
    await frames(33)
    await capture("challenge")
    await tap(KEY_ESCAPE)
    check(city.mode == city.Mode.ASK and not post.visible and not h.insight.visible,"cancel proof")
    await tap()
    for i in [0,3,2]:
        if i != 0:
            await tap(KEY_LEFT)
        await tap()
        check(not h.insight.visible and h.talk.visible and not city.has("asked"),"wrong item %d" % i)
        await tap()
        check(city.mode == city.Mode.PROOF and city._proof == i,"retry on same evidence")
    await tap(KEY_LEFT)
    check(city._proof == 1,"select strap")
    await tap()
    check(h.insight.visible and not h.talk.visible and not post.visible,"only the center strip")
    await frames(38)
    await capture("answer")
    await tap()
    check(not h.insight.visible and post.visible and h._line_number == 1,"skip keeps first line and proof")
    await frames(41)
    await capture("align")
    await frames(51)
    var pin = post.get_node("Letter/Pin")
    check(pin.visible and pin.position == Vector2(236,-141) and post.get_node("Letter/Backlight").visible,"holes line up")
    await capture("match")
    await advance_city()
    check(city.has("asked") and city.mode == city.Mode.FIELD and not post.visible,"witness verified")
    check(Vector2i(city.state.stamps,city.state.xp) == balance,"no penalty or farming")
    await recall(2)
    var original: Dictionary = city.record.flags.duplicate()
    for i in 2:
        await tap()
        check(city.mode == city.Mode.ASK and city.recall_ask in h._body and city.recall_first in h._body,"label past testimony")
        if i == 1:
            await tap(KEY_D)
        await tap()
        var source: String = city.chapter.ask if i == 0 else city.chapter.talk
        check(city.mode == city.Mode.TALK and h._spoken == source.get_slice("\n",0).get_slice("|",1),"replay selected exchange")
        check(not h.insight.visible and not post.visible,"no second answer animation")
        await advance_city()
    check(original == city.record.flags and balance == Vector2i(city.state.stamps,city.state.xp),"replay is read-only")
    await unload()
    await station()
    check(city.has("asked") and city.zone == 5 and city.story.conclusion(city.record) == 2,"reload verified account")


func friends() -> void:
    next_district()
    city.record.mark("square")
    city.state.research.inherit_until(7)
    for id in city.record.REWARDS:
        city.record.mark("6:"+id)
    await city.travel(0)
    city._field()
    actor.position = city.points.get_node("Desk").position
    actor.get_node("Follow").reset_smoothing()
    await frames(10)
    await tap()
    check(city.state.can_fix_owl,"at the repair desk")
    await ResearchInput.read_offer(city.growth.shop)
    await tap()
    await frames(52)
    check(city.state.has("SYS_OWL") and city.record.level == 7,"restore Otto at the desk")
    if city.mode == city.Mode.WORKSHOP:
        await tap(KEY_ESCAPE)
    await preload("res://tests/last_proof_input.gd").run(self,city)
    var h = city.hud
    check(city.mode == city.Mode.TALK and h._scene == &"repair","repair conversation begins")
    for n in 6:
        await tap()
    await frames(22)
    var film = h.cinema.film
    check(h.cinema.visible and film.frame == film.listening and not film.is_processing(),"wait for response")
    await capture("listen")
    await tap()
    await frames(65)
    check(film.frame >= 24 and film.frame < 48 and not h.talk.get_node("Owl").visible,"close up without double portrait")
    await capture("duet")
    await frames(126)
    check(film.frame == 71 and not film.is_processing(),"last frame holds")
    await capture("together")
    await tap()
    await frames(55)
    check(not h.cinema.visible and h.exhibit.get_node("Letter/Imprint").visible,"stamp the same field")
    await capture("seal")
    await advance_city()
    check(not h.exhibit.visible and (not is_instance_valid(film) or not film.is_processing()), "scene clears")
    if city.mode == city.Mode.CREDITS:
        await tap(KEY_ESCAPE)
    check(city.mode == city.Mode.FIELD and city.state.runs.album == Growth.Album.WAITING,
            "back on the street before the stamp")
    await recall(3)
    await check_released_film(h.cinema)
    await unload()


func check_released_film(screen: Node) -> void:
    var delay: float = screen.get_node("Release").wait_time
    paused = true
    await create_timer(delay + 0.1).timeout
    check(not screen.film and not screen._queued, "release the reunion even on pause")
    paused = false
    # Cancel on the first line, before anything has claimed the request.
    screen.line(&"bench", 1, city.state)
    check(screen._queued and not screen.film, "warm only as the conversation begins")
    screen.cancel()
    for attempt in 4:
        await create_timer(delay + 0.1).timeout
        if not screen._queued:
            break
    check(not screen._queued and not screen.film and not screen.visible, "release a skipped film")


func play() -> void:
    file = "user://mail_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
    await visit()
    await canal()
    await friends()
    await drain_audio()
    print("Returned mail, 4 conclusions, 3 wrong answers, ",drawn," rendered frames, ",failures," failures")
    quit(int(failures > 0))
