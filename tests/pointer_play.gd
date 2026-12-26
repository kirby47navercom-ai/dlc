extends "res://tests/automation.gd"
## Pointer navigation in city UIs. Direct scene setup, real pointer events.
const Mouse := preload("res://tests/pointer_input.gd")
var checks := 0


func check(ok: bool, note: String) -> void:
    checks += 1
    super.check(ok, note)


func play() -> void:
    await station()
    city.state.earn(55,650)
    city.state.unlock_old(["UI_MAP","UI_BOARD","SYS_INTER","UI_RING","GFX_02","GFX_03"])
    city.travel(1)
    await frames(12)
    for i in 20:
        if city.mode == city.Mode.FIELD:
            break
        await tap()
    await testimony()
    await devices()
    await red_handle()
    await challenges()
    await reconstruction_pointer()
    await unload()
    Slot.clear(file + ".city")
    await late_controls()
    await unload()
    Slot.clear(file + ".city")
    await sweep(true)
    await drain_audio()
    print("Pointer play · %d checks, %d failures" % [checks, failures])
    quit(1 if failures else 0)


func testimony() -> void:
    city._ask()
    await frames(19)
    await tap(KEY_DOWN)
    check(city._choice == 1, "Down selects the lower question")
    await tap(KEY_UP)
    check(city._choice == 0, "Up selects the upper question")
    var body: RichTextLabel = city.hud.card.get_node("Body")
    var line := body.get_global_transform_with_canvas() * Vector2(140, body.get_line_offset(body.get_line_count()-1)+12)
    await Mouse.send(self, line)
    check(city.mode == city.Mode.TALK and city._choice == 1, "last line picks the lower question once")
    city._field()
    city._request_proof()
    await frames(20)
    await Mouse.hit(city.hud.ring.get_node("Slot2"))
    check(city._proof == 2 and city.hud.ring.visible, "select evidence without submitting")
    await Mouse.send(self, Vector2(1400,610), MOUSE_BUTTON_RIGHT)
    check(city.mode == city.Mode.ASK, "cancel proof returns to questions")
    await Mouse.send(self, Vector2(1400,610), MOUSE_BUTTON_RIGHT)
    check(city.mode == city.Mode.FIELD, "second back closes questions")
    city._field()
    await tap(KEY_TAB)
    await frames(19)
    var volume = city.get_node("Book")
    check(volume.visible, "open notebook")
    var page: int = volume._at
    await Mouse.send(self, Vector2(350,430), MOUSE_BUTTON_WHEEL_DOWN)
    check(volume._at != page, "wheel turns a notebook page")
    await Mouse.send(self, Vector2(1088,340), MOUSE_BUTTON_RIGHT)
    check(not volume.visible and city.mode == city.Mode.FIELD, "close notebook during a turn")


func devices() -> void:
    var panel = city.machines
    for id in ["board", "rail", "scale", "type0", "lens0", "reverse"]:
        city._mode(city.Mode.MACHINE)
        panel.open_device(id)
        await frames(22)
        var start: int = panel._cursor
        var dest: int = (start + 1) % 3
        match id:
            "board":
                await Mouse.send(self, Vector2(763,421), MOUSE_BUTTON_WHEEL_DOWN)
                check(panel._cursor == dest, "dial wheel")
                await Mouse.hit(panel.get_node("Console/Board/Earlier"))
                check(panel._cursor == start, "left arrow")
                await Mouse.hit(panel.get_node("Console/Board/Later"))
                check(panel._cursor == dest, "right arrow")
                var watch: Control = panel.get_node("Console/Board/Watch/Outer")
                await Mouse.send(self, Mouse.center(watch) + Vector2.LEFT * 46.0)
                check(panel._cursor == start, "the watch face also steps back")
                await Mouse.hit(panel.get_node("Console/Instructions").get_child(-1).get_node("Caption"))
                check(not panel.visible, "click exit caption")
            "type0":
                await Mouse.hit(panel.get_node("Console/Press/Right"))
                check(panel._cursor == dest, "press selector")
            "rail":
                await Mouse.hit(panel.get_node("Console/Rail/Stop%d" % dest))
                check(panel._cursor == dest, "track stop")
                var lever: Control = panel.get_node("Console/Rail/Handle")
                var grip := Mouse.center(lever)
                await Mouse.hit(lever)
                check(panel._cursor == 2, "pull lever once")
                await Mouse.drag(self, [grip, grip + Vector2.UP * 65, grip + Vector2.UP * 150])
                check(panel._cursor == 0, "pull the lever up two stops without a click on release")
                await Mouse.drag(self, [grip, grip + Vector2.DOWN * 300])
                check(panel._cursor == 2, "pulling beyond the last stop never wraps or submits")
                var middle := Mouse.center(panel.get_node("Console/Rail/Stop1"))
                await Mouse.send(self, middle + Vector2.LEFT * 220)
                check(panel._cursor == 1 and not panel._busy, "choose a line directly before locking")
            "scale":
                await Mouse.hit(panel._weights[dest])
                check(panel._cursor == dest, "weight")
                var arm: Control = panel._weights[dest]
                var home := arm.position
                var left := Mouse.center(panel.get_node("Console/Scale/LeftTray"))
                var right := Mouse.center(panel.get_node("Console/Scale/RightTray"))
                var pickup := Mouse.center(arm)
                await Mouse.drag(self, [pickup, pickup.lerp(right, 0.6), right])
                check(panel._row.name == &"scale" and arm.position == home and not panel.console.holding(),
                        "dropping over the other pan returns the weight without an answer")
                await Mouse.drag(self, [pickup, pickup.lerp(left, 0.6), left])
                check(panel._row.name == &"load" and not panel._busy and not panel.console.holding(),
                        "carry the 8 kg weight onto the left pan")
                await Mouse.hit(panel._loops[1])
                check(panel._cursor == 1, "the hook above a weight is also selectable")
                await Mouse.send(self, left)
                check(panel.feedback.text == panel._row.clue, "the previous pan stops accepting answers")
                await Mouse.send(self, right)
                check(panel.feedback.text == panel._row.doubt and not panel._busy,
                        "press the active pan to test the selected cargo")
            "lens0":
                await Mouse.hit(panel.get_node("Console/Lens/Socket%d" % dest))
                check(panel._cursor == dest, "lens socket")
                var item: Control = panel.get_node("Console/Lens/Socket%d/Item" % dest)
                var start_pos := item.position
                var outside := Vector2(1476,726)
                await Mouse.drag(self, [Mouse.center(item), outside])
                check(item.position == start_pos and not panel._busy and item.visible,
                        "dropping outside a projector keeps the lens available")
        if panel.visible:
            await Mouse.send(self, Vector2(215,420), MOUSE_BUTTON_RIGHT)
        check(not panel.visible, "back from " + id)
        await frames(15)


func red_handle() -> void:
    var panel = city.machines
    var outcomes: Array[bool] = []
    var finish := func(_id,done): outcomes.append(done)
    panel.finished.disconnect(city._finish_machine)
    panel.finished.connect(finish)
    for attempt in 3:
        city._mode(city.Mode.MACHINE)
        panel.open_device("type2")
        await frames(19)
        check(not panel.chase.visible and panel.chase.ink.visible_ratio==1., "no ink or lever carried over")
        await Mouse.hit(panel.get_node("Console/Press/Right"))
        await Mouse.hit(panel.get_node("Console/Instructions/Accept/Caption"))
        check(panel.chase.visible and not panel._busy, "letterpress ready")
        var handle: Control = panel.chase.get_node("Handle")
        var grip := Mouse.center(handle)
        if attempt==0:
            await Mouse.send(self,grip,MOUSE_BUTTON_RIGHT)
        else:
            if attempt==1:
                await Mouse.drag(self,[grip+Vector2.UP*48,grip+Vector2.DOWN*42])
            else:
                await Mouse.hit(handle)
            check(panel._busy,"pull or click the red handle")
            await Mouse.hit(handle)
            for i in 148:
                if not panel.visible:
                    break
                await frames(1)
        check(not panel.visible and outcomes.size()==attempt+1, "exactly one result for each impression")
    check(outcomes==[false,true,true],"cancel, drag, click")
    panel.finished.disconnect(finish)
    panel.finished.connect(city._finish_machine)
    city._field()


func challenges() -> void:
    city._field()
    for shortcut in [KEY_C,KEY_Q,KEY_R,KEY_X]:
        var needed: String = city.RESTORED_KEYS[shortcut]
        if not city.state.has(needed):
            await tap(shortcut)
            check(city.hud.notice.visible and city.hud.get_node("Screen/Notice/Line").text == city._need(needed),
                    "explain missing " + needed)
    city.lock_growth()
    var games = city.growth.games
    games.start_report(city.state.CATALOG.reports[0].split("|"), false)
    await frames(21)
    var report = games.get_node("Report")
    key(KEY_SPACE,true)
    await frames(25)
    check(report._state == report.State.CHOOSE, "hold Space to compare")
    await tap(KEY_E)
    check(report._state == report.State.CHOOSE, "releasing another key does not submit")
    games.cancel_hold()
    key(KEY_SPACE,false)
    await frames(3)
    check(report._state == report.State.READ and report._errors == 0, "cancel before release")
    await Mouse.hit(report.get_node("Footer/Keys"))
    check(report._state == report.State.CHOOSE, "report prompt opens choice")
    await Mouse.hit(report._plates[report._answer])
    check(report._cursor == report._answer and report._state == report.State.CHOOSE, "pick, no auto-refute")
    await Mouse.hit(report.get_node("Footer/Keys"))
    check(report._state == report.State.SOLVED, "separate click to refute")
    await frames(26)
    await Mouse.hit(report.get_node("Footer/Keys"))
    check(not report.visible, "click to finish the explanation")
    await frames(20)
    city._field()
    city.lock_growth()
    games.start_overclock(0)
    await frames(21)
    var run = games.get_node("Overclock")
    await Mouse.hit(run.get_node("Modal/Play"))
    check(run._running and not run.get_node("Modal").visible, "click Play")
    await frames(24)
    var pixel: bool = run._pixel
    await Mouse.hit(run.get_node("Mode"))
    check(run._pixel != pixel, "click mode toggles once")
    var seal: Control = run.get_node("Bolt/Seal")
    for i in 80:
        if seal.is_visible_in_tree():
            break
        await frames(1)
    check(seal.is_visible_in_tree() and seal.mouse_filter == Control.MOUSE_FILTER_IGNORE,
            "incoming stamp does not block other controls before the cue")
    for target in [run.get_node("Response/Button"), seal]:
        for i in 260:
            if run.get_node("Response").visible:
                break
            await frames(1)
        check(run.get_node("Response").visible and run._travel > 0, "gold cue")
        await Mouse.hit(target)
        check(run._returning and run._charged and run._travel == 0 and run._errors == 0,
                "reflect from " + str(target.name))
        check(not run.get_node("Response").visible and seal.mouse_filter == Control.MOUSE_FILTER_IGNORE,
                "one reflection per cue")
    await Mouse.send(self, Vector2(245,425), MOUSE_BUTTON_RIGHT)
    check(not run.visible, "right click cancels challenge")
    await frames(15)


func reconstruction_pointer() -> void:
    var d = city.reconstruction
    var journal = city.state.research.negatives
    var entry: String = journal.PAGES[0]
    check(journal.choose(0, 0), "start field measurements")
    d.begin(entry, city._field)
    await frames(18)
    d._open()
    await frames(18)
    var row: Control = d.bag.get_node("Choices/Pick2")
    var subject := Mouse.center(row.get_node("Subject"))
    var minus := row.get_global_transform_with_canvas() * Vector2(18, row.size.y * 0.5)
    var plus := row.get_global_transform_with_canvas() * Vector2(row.size.x - 18, row.size.y * 0.5)
    await Mouse.send(self, subject)
    check(d.model.cursor == 1 and d.model.weight() == 0, "a label selects a tray without shifting any weight")
    await Mouse.send(self, plus)
    check(d.model.cursor == 1 and d.model.weight() == 4, "right chevron moves the selected weight")
    await Mouse.send(self, minus)
    check(d.model.weight() == 0, "left chevron restores the selected weight")
    await Mouse.send(self, subject, MOUSE_BUTTON_WHEEL_UP)
    check(d.model.cursor == 1 and d.model.weight() == 4, "wheel changes the pointed measurement")
    await Mouse.hit(d.bag.get_node("Commands/Reset"))
    check(d.model.weight() == 0, "reset clears the test bench")
    await Mouse.hit(d.bag.get_node("Commands/Reset"))
    check(d.model.weight() == 4 and d.model.cursor == 1, "undo reset recalls the readings and row")
    await Mouse.send(self, subject, MOUSE_BUTTON_RIGHT)
    check(d.part == d.Part.WALK, "right click over a reading returns to the site without adjusting")
    if d.part != d.Part.WALK:
        await tap(KEY_ESCAPE)
    await frames(14)
    d._open()
    await frames(18)
    check(d.model.weight() == 4, "reopening the device keeps the same weight")
    await tap(KEY_ESCAPE)
    await frames(15)
    for step in 3:
        check(journal.step(0,step), "test fixture for the final review")
    d._argue()
    await frames(28)
    var debate = d.debate
    for choice in [1,0,1]:
        debate.cursor = debate.choices().find(choice)
        d.key(KEY_E)
    await frames(18)
    check(debate.question == 3, "ready to review")
    await Mouse.hit(row)
    check(debate.question == 1 and debate.checks == 0 and debate.picks == [1,0,1],
            "a line in the final review opens that decision instead of submitting the case")
    await tap(KEY_ESCAPE)
    await frames(23)


func late_controls() -> void:
    await station()
    for item in city.state.upgrades:
        if item.id != "SYS_OWL":
            city.state.unlock_old([item.id])
    city.state.research.inherit_until(7)
    city.mark("npc")
    city.mark("a")
    city.apply_growth()
    city.growth.refresh()
    city.record.flags["1:echo"] = true
    await frames(27)
    var survey = city.survey
    await tap(KEY_L)
    await frames(19)
    check(survey.active and survey.opened.size() == 5 and survey.side == 0, "all survey channels")
    var bar = survey.bar.get_node("Line")
    var old_x: float = survey.pan.x
    await Mouse.hit(bar.get_node("Pan/Caps/Second"))
    await frames(12)
    check(survey.pan.x > old_x, "camera pans right")
    await Mouse.hit(bar.get_node("Next"))
    check(survey.side == 1 and not survey._held, "channel click is not also a reading")
    await Mouse.hit(bar.get_node("Exit"))
    check(not survey.active, "close survey")
    await frames(24)
    await tap(KEY_R)
    await frames(12)
    var commands = city.hud.get_node("Screen/Duration/Scrub/Commands")
    check(commands.is_visible_in_tree(), "scrubber visible")
    await Mouse.hit(commands.get_node("Pause"))
    check(city.film_paused, "pause film")
    var stopped: float = city.echo_left
    await Mouse.hit(commands.get_node("Turn/Caps/First"))
    check(city.film_paused and city.echo_left > stopped, "scrub one step back")
    await Mouse.send(self,Vector2(1304,355), MOUSE_BUTTON_RIGHT)
    check(not city.film_paused, "right-click exits the scrubber")
    var dossier = city.growth.dossier
    dossier.open()
    await frames(22)
    await tap(KEY_SPACE)
    check(dossier.visible and dossier.view == dossier.View.REVIEW, "Space opens case review")
    await tap(KEY_N)
    await frames(20)
    city._field()
    check(not city.has_node("Credits"), "return card is not built when entering a street")
    city._roll()
    await frames(55)
    check(city.mode == city.Mode.CREDITS, "ending")
    await Mouse.hit(city.get_node("Credits/Roll/Leaf/Hint/Action"))
    check(city.mode == city.Mode.FIELD, "return to town")
    await frames(2)
    check(not city.has_node("Credits"), "release the return card after the last click")
