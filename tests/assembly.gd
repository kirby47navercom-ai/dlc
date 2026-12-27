extends "res://tests/automation.gd"
const Mouse := preload("res://tests/pointer_input.gd")
## A local console isolates input and save semantics. The campaign test reaches it through all six districts.
var panel
var mechanism


func connect_panel() -> void:
    panel=city.machines
    mechanism=panel.assembly
    panel.finished.disconnect(city._finish_machine)
    city._mode(city.Mode.MACHINE)


func lenses() -> void:
    panel.open_device("lens0")
    check(not mechanism.get_node("Chain").visible,"unread order")
    await tap(KEY_ESCAPE)
    city.state.research.inherit_until(7)
    for i in 3:
        panel.open_device("lens%d"%i)
        await frames(16)
        if i==1:
            await tap(KEY_D)
        await tap()
        check(not panel._busy and mechanism.get_node("Chain").visible,"retry")
        for j in 3:
            check(mechanism.locks[j].get_node("Item").visible==(j<i),"prior locks only")
        if i==2:
            await snap("assembly_retry")
        if i == 1:
            var socket: Control = panel.get_node("Console/Lens/Socket0")
            var item: Control = socket.get_node("Item")
            var from := Mouse.center(item)
            var to := Mouse.center(panel.get_node("Console/Lens/Projection"))
            await Mouse.drag(self, [from, from.lerp(to, 0.5), to])
            check(panel._cursor == 0 and panel._busy, "carry evidence from an unselected socket to the projector")
            var transferred: Control = panel.get_node("Console/Lens/Evidence")
            check(Mouse.center(transferred).distance_to(to) < 16.0, "projection starts where the hand let go")
        else:
            await tap(KEY_D if i==0 else KEY_A)
            await tap()
            check(Mouse.center(panel.get_node("Console/Lens/Evidence")).x > 750.0,
                    "a keyboard submission starts at its socket even after a pointer drop")
        await frames(8)
        if i==2:
            await snap("assembly_last")
        check(mechanism.locks[i].get_node("Item").visible,"catch")
        await frames(32)
        check(not panel.visible,"closed")
        city.record.mark("6:lens%d"%i)


func core() -> void:
    panel.backups=0
    panel.open_device("reverse")
    await frames(24)
    check(mechanism.fitting and not panel._golden and panel._sweep==0,"clock suspended")
    for sprite: Sprite2D in [mechanism.get_node("Seat/Rotor/Core"),mechanism.get_node("Seat/Projector")]:
        check(sprite.texture.get_width()*sprite.vframes==sprite.texture.get_height()*sprite.hframes,"square cells")
    await snap("assembly_core")
    await tap(KEY_A)
    await tap(KEY_KP_ENTER)
    await tap(KEY_X)
    check(mechanism.fitting and not panel._busy and not city.state.runs.has("fitted_axis"),"bad angle")
    await tap(KEY_ESCAPE)
    panel.backups=0
    panel.open_device("reverse")
    check(mechanism.fitting and mechanism.turn==2,"cancel without seating")
    await frames(16)
    var handle: Control = mechanism.get_node("Seat/Handle")
    var pivot := Mouse.center(handle)
    await Mouse.send(self, pivot + Vector2.LEFT * 108)
    check(mechanism.turn == 1, "left side of the core winds backwards")
    await Mouse.send(self, pivot + Vector2.RIGHT * 108)
    check(mechanism.turn == 2, "right side of the core winds forwards")
    var arc := PackedVector2Array()
    for i in 13:
        arc.append(pivot + Vector2.DOWN.rotated(i * PI / 12.0) * 116.0)
    await Mouse.drag(self, arc)
    check(mechanism.turn == 0 and not panel._busy, "half-turn lines up the core without inserting it")
    await tap(KEY_ESCAPE)
    panel.open_device("reverse")
    await frames(16)
    await tap(KEY_D)
    await tap(KEY_D)
    await frames(17)
    await snap("assembly_align")
    check(mechanism.turn==0 and mechanism.get_node("Seat/Contact").visible,"locator")
    await Mouse.hit(handle)
    await frames(10)
    await snap("assembly_seating")
    await frames(26)
    check(not mechanism.fitting and city.state.runs.has("fitted_axis"),"fitted")
    await tap(KEY_ESCAPE)
    await unload()
    await station()
    connect_panel()
    check(city.state.runs.has("fitted_axis") and city.record.has("6:lens2"),"persisted across reload")


func strike() -> void:
    panel.backups=0
    panel.open_device("reverse")
    check(not mechanism.fitting and panel.backups==1 and mechanism.owl.visible,"second copy")
    var balance: int=city.state.stamps
    await frames(13)
    await tap(KEY_X)
    await frames(3)
    check(mechanism.get_node("Spare").visible and panel.backups==0,"guard")
    await snap("assembly_guard")
    await tap(KEY_X)
    check(panel.visible and city.state.stamps==balance and city.record.has("6:lens0"),"no loss")
    var flap:=false
    for i in 265:
        var bird: bool=mechanism.owl.animation==&"answer"
        if bird and not panel._golden:
            flap=true
        if panel._golden:
            break
        await frames(1)
    check(flap and panel._golden and mechanism.get_node("Flare").visible,"wing before flash")
    await frames(11)
    await snap("assembly_gold")
    await tap(KEY_X)
    await frames(9)
    await snap("assembly_strike")
    for plate in [1, 2]:
        for i in 850:
            if not panel._busy and panel.plates.phase == plate and panel._golden:
                break
            await frames(1)
        check(panel._golden and panel.plates.phase == plate and not panel._busy, "new impression")
        check(not mechanism.locks[plate-1].get_node("Item").visible, "prior catch is open")
        await tap(KEY_X)
    for i in 350:
        if not panel.visible:
            break
        await frames(1)
    check(not panel.visible and not mechanism.visible,"reflected")
    panel.open_device("board")
    check(not mechanism.visible and panel.get_node("Console/Partner").visible,"no residual echo")
    await tap(KEY_ESCAPE)
    city.state.runs.erase("fitted_axis")
    city._practice=true
    panel.open_device("reverse")
    check(not mechanism.fitting,"practice bypass")
    await tap(KEY_ESCAPE)


func timing() -> void:
    city.state.runs.fitted_axis=1
    for linked in [false,true]:
        panel.assisted=linked
        var span:=.96*(1.15 if linked else 1.0)
        for direction in 2:
            var center: float=panel.sweep_duration*(.5+direction)
            var start:=center-span*.5
            var end:=center+span*.5
            panel.backups=0
            panel.open_device("reverse")
            panel.set_process(false)
            panel._sweep=start-.11
            panel._process(0.0)
            check(not panel._golden and mechanism.owl.animation==&"answer","incoming wing")
            panel._command(KEY_X)
            check(panel.backups==1 and not panel._busy,"early wing press saves backup")
            panel._process(.12)
            check(panel._golden and panel._busy and panel.backups==1,"buffered wing strike")
            panel._close(false)
            panel.backups=0
            panel.open_device("reverse")
            panel.set_process(false)
            panel._sweep=start+.01
            panel._process(0.0)
            check(panel._golden and not panel._busy,"no queued strike on reopen")
            panel._process(span-.02)
            check(panel._golden,"whole restored window")
            panel._sweep=end+.08
            panel._process(0.0)
            panel._command(KEY_X)
            check(panel._busy and panel.backups==1,"late wing strike")
            panel._close(false)
    panel.assisted=false
    panel.backups=0


func play() -> void:
    file="user://assembly_%d_%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
    await station()
    city.state.unlock_old(["UI_GUIDE","GFX_01","GFX_02","GFX_03","GFX_04","GFX_06"])
    city.apply_growth()
    city.growth.refresh()
    connect_panel()
    await lenses()
    await core()
    await strike()
    timing()
    await unload()
    Slot.clear(file+".city")
    await drain_audio()
    print("Assembly · three locks, reversible core, persistent axis, guard and counter · %d failures"%failures)
    quit(int(failures>0))
