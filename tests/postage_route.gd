extends "res://tests/field_tuning.gd"
## One stamp short with the rooftop record already safely in the book.
const Mouse := preload("res://tests/pointer_input.gd")


func supply(lang: int) -> void:
    begin_route(1)
    var state=game.state
    state.unlock_old(["MOV_BASE","MOV_AGILE","UI_RING","UI_GUIDE","SYS_INTER","SYS_PRESS","GFX_01","GFX_02"])
    var proof=state.research
    proof.inherit_until(1)
    for id in ["watch","iron","rails"]: proof.prove(id)
    proof.records["time"]=true
    state.stamps=state.entry("UI_MAP").cost-1
    await enter(1)
    var field=game.growth
    var book=field.dossier
    var ink=field.get_node("Guide")
    var wallet: int=state.stamps
    var seam:=field.supply_for("UI_MAP") as Node2D
    check(seam and seam.visible and seam.on_pavement(),"choose an available ground seam")
    var stash:=state.research.snapshot() as Dictionary
    book.open("time")
    await pause(31)
    var sub: Label=book.spread.index.get_node("Sub")
    check(sub.text==sub.tr("확보한 물증  %02d")%3,"show that the clock record is in hand")
    await photo("fare_book"+str(lang))
    await tap(KEY_E)
    await pause(14)
    check(game.mode==game.Mode.FIELD and proof.project=="time" and not field.workshop_open(),"point instead of sending to an empty desk")
    check(state.stamps==wallet and stash.records==proof.snapshot().records,"no charge or lost item")
    check(ink.visible!=bool(lang),"follow the motion preference")
    check(game.hud.notice.visible,"existing notice describes the shortage")
    await photo("fare_street"+str(lang))
    await pilot.walk_to(seam.global_position.x)
    await pause(9)
    check(field.nearest()>=0 and field._rifts[field.nearest()]==seam,"reachable on foot")
    await tap(KEY_E)
    await pause(11)
    check(not state.reason("UI_MAP") and not field.supply_for("UI_MAP"),"can afford it")
    check(game.hud._return_tip==field.restore_prompt("UI_MAP"),"the receipt leads back to this part")
    check(ink.visible!=bool(lang),"the desk is the next destination")
    for n in 460:
        if not game.hud._return_tip: break
        await physics_frame
    await pause(12)
    check(game.hud.notice.visible and game.hud.get_node("Screen/Notice/Line").text==field.restore_prompt("UI_MAP"),"show after reading the receipt")
    await photo("fare_paid"+str(lang))
    check(not state.has("UI_MAP") and not proof.proved("time"),"no automatic purchase or deduction")
    await pilot.walk_to(game.points.get_node("Desk").global_position.x)
    await tap(KEY_E)
    await pause(34)
    var shop=field.shop
    check(shop.visible and shop._groups[shop._branch][shop._row].id=="UI_MAP","retained choice")
    if lang:
        await Mouse.hit(shop._choice.get_node("Restore"))
    else:
        await tap(KEY_E)
    await pause(180)
    check(state.has("UI_MAP") and shop._page_id=="time","fund and return to the record")
    await tap(KEY_E)
    await pause(26)
    check(book.visible and book.choice==2 and book.registry.can_open(book.FILES.page("time")),"no second climb")
    await tap(KEY_ESCAPE)
    await pause(9)
    game.music.stop_all()
    game.queue_free()
    await process_frame
    await process_frame


func run() -> void:
    var prefs=preload("res://interface/front/preferences.gd").new()
    prefs.storage=file+".prefs"
    prefs.use_window=false
    root.add_child(prefs)
    for lang in 2:
        prefs.change("type_size",2,false)
        prefs.change("locale",lang,false)
        prefs.change("motion",bool(lang),false)
        file+=str(lang)
        await supply(lang)
    prefs.queue_free()
    print("PASS Fare · two returns, %d captures" % rendered)
    var end:=Time.get_ticks_msec()+260
    while Time.get_ticks_msec()<end:
        OS.delay_msec(2)
        await process_frame
    quit()
