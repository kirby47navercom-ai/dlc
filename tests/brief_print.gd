extends "res://tests/automation.gd"
## This runs in a real case log, on either side of the color purchase.
## A proof may show a place before its permanent graphics have returned.
const Preferences:=preload("res://interface/front/preferences.gd")
var prefs:=Preferences.new()
var shots:=0
var sheet
var picture


func photo(tag: String) -> void:
    if evidence_dir.is_empty(): return
    await snap("contact_"+tag)
    shots+=1


func show_once(page: Resource, monochrome: bool, quiet: bool) -> void:
    sheet.page=page
    var original: Dictionary=city.state.owned.duplicate()
    var before:=Vector2i(city.state.xp,city.state.stamps)
    var details: int=city.state.pixels()
    sheet._show_review(true)
    check(picture.is_visible_in_tree() and picture._film!=null,page.id+" mounted")
    if not picture._film: return
    check(bool(picture.material.get_shader_parameter("color_back"))!=monochrome,page.id+" color purchase")
    check(bool(picture.material.get_shader_parameter("still_frame"))==quiet,page.id+" calm")
    var frame: SubViewport=picture._film
    var scene: Sprite2D=frame.get_node("District")
    var place: String=picture.alley if sheet.FILES.district(page.id)==0 else picture.station
    check(scene.texture.resource_path==place and Rect2(Vector2.ZERO,scene.texture.get_size()).grow(.5).encloses(scene.region_rect),page.id+" correct district and crop")
    check(frame.get_node("Object/Watch").visible==(page.id=="watch"),page.id+" no future watch hands")
    check(frame.get_node("Object/Evidence").texture==picture.prints.get(page.id,page.art),page.id+" single physical exhibit")
    await frames(30)
    await photo(page.id)
    check(picture.visible and picture.texture!=null,page.id+" photo stays for reading")
    if page.id=="hat":
        await frames(120)
        check(not picture.visible and not picture.is_processing() and not picture.texture and not picture._film,"restore plain card and release render target")
        await photo("dry")
    check(before==Vector2i(city.state.xp,city.state.stamps) and city.state.owned==original and city.state.pixels()==details,"a print never purchases a filter")
    sheet._show_review(false)
    check(not picture.visible and not picture._film and not picture.is_processing(),page.id+" no replay from journal")
    await frames(2)


func line_up(x: float) -> void:
    actor.global_position.x=x
    actor.velocity=Vector2.ZERO
    var camera: Camera2D=actor.get_node("Follow")
    camera.reset_smoothing()
    camera.force_update_scroll()
    await frames(20)


func return_here(scene: Node, area: int, id: String, tag: String) -> void:
    var layer=scene.get_node("PixelLayer/ClueFocus")
    var place: ColorRect=scene.get_node("Growth/Prototype/Place")
    var base: ShaderMaterial=scene.get_node("PixelLayer/Resolution").material
    var grain=float(base.get_shader_parameter("block_size"))
    var camera: Camera2D=actor.get_node("Follow")
    var original:=camera.zoom
    sheet=scene.growth.dossier
    sheet.open()
    sheet.page=sheet.FILES.page(id)
    sheet._show_review(true)
    await frames(3)
    sheet.key(KEY_ESCAPE)
    check(layer.visible and actor.can_move and layer._subject!=null,tag+" resolves on return without blocking movement")
    await frames(24)
    check(layer.visible and is_equal_approx(float(layer.material.get_shader_parameter("weight")),1.0),tag+" sharp window")
    check(place.is_visible_in_tree() and place.material.get_shader_parameter("vista")!=null,tag+" correct scenery behind the clue")
    await photo(tag)
    await frames(92)
    check(not layer.visible and not layer.is_processing() and not layer._subject and not place.visible and place.material.get_shader_parameter("vista")==null,tag+" no idle pass")
    check(camera.zoom==original and float(base.get_shader_parameter("block_size"))==grain,tag+" no camera or resolution change")
    await photo(tag+"_dry")
    layer.consider(scene,area,id)
    check(layer.visible,tag+" second check can start")
    sheet.open()
    await frames(3)
    check(not layer.visible,tag+" cancel on opening notebook")
    sheet.key(KEY_ESCAPE)
    await frames(3)


func walk_back() -> void:
    prefs.change("soft_light",0,false)
    var layer=city.get_node("PixelLayer/ClueFocus")
    city.apply_growth()
    await line_up(city.points.get_node("a").global_position.x+310)
    for id in layer.station:
        var parent: Node=city.roofs if id in ["time","pause"] else city.points
        check(parent.has_node(layer.station[id]),"station point "+id)
    await return_here(city,1,"watch","station")
    layer.consider(city,1,"hat")
    check(not layer.visible,"no alley through a station window")
    layer.consider(city,4,"watch")
    check(not layer.visible,"wrong district")
    for setting in ["motion","soft_light"]:
        prefs.change(setting,1,false)
        layer.consider(city,1,"watch")
        check(not layer.visible,"no second effect with "+setting)
        prefs.change(setting,0,false)
    city.state.unlock_old(["GFX_03"])
    layer.consider(city,1,"watch")
    check(not layer.visible,"full detail already available")


func first_street() -> void:
    spawn()
    await frames(15)
    await finish_lines()
    await go(930,false)
    await tap(KEY_SPACE)
    await go(alley_x("Capsule")-30)
    await frames(36)
    await tap()
    await frames(66)
    await finish_lines()
    check(book.collect(book.Clue.PLATE) and book.collect(book.Clue.STRAP),"open notebook by finding the plate and strap")
    game.apply_growth()
    await line_up(alley_x("Hat")+295)
    var layer=game.get_node("PixelLayer/ClueFocus")
    for id in layer.alley:
        check(game.world.has_node(layer.alley[id]),"alley point "+id)
    layer.consider(game,-1,"hat")
    check(not layer.visible,"undiscovered hat")
    book.growth.research.prove("hat")
    await return_here(game,-1,"hat","alley")
    check(not layer.material.get_shader_parameter("painted"),"alley keeps its missing color")
    await line_up(alley_x("Hat")+1850)
    layer.consider(game,-1,"hat")
    check(not layer.visible,"no pan to an off-screen hat")
    game.queue_free()
    await frames(5)
    Slot.clear(file)


func play() -> void:
    prefs.storage=file+".settings"
    prefs.use_window=false
    root.add_child(prefs)
    await station()
    var state=city.state
    sheet=city.growth.dossier
    sheet.open()
    picture=sheet.spread.review.get_node("Card/ProofPrint")
    for name in ["GFX_01","GFX_02","GFX_03"]: state.owned.erase(name)
    state.research.inherit_until(3)
    var seen:=0
    for chapter in 2:
        for page in sheet.FILES.files[chapter].pages:
            if page.id=="ink": state.unlock_old(["GFX_01"])
            if chapter==1: state.unlock_old(["GFX_02"])
            var calm: bool=page.id=="watch"
            prefs.change("motion",int(calm),false)
            await show_once(page,not state.has("GFX_01"),calm)
            seen+=1
    check(seen==12,"all alley and station proofs")
    sheet.page=sheet.FILES.page("lead")
    sheet._show_review(true)
    check(not picture.visible and not picture._film,"no view from another chapter")
    sheet.page=sheet.FILES.page("hat")
    state.unlock_old(["GFX_03"])
    sheet._show_review(true)
    check(not picture.visible and not picture._film,"let purchased reflections take over")
    state.owned.erase("GFX_03")
    prefs.change("soft_light",1,false)
    sheet._show_review(true)
    check(picture._still,"soft light uses a still")
    await frames(1)
    sheet.key(KEY_ESCAPE)
    check(not sheet.visible and city.hero.can_move and not picture.is_processing() and not picture._film,"instant escape restores control")
    state.research.facts.erase("hat")
    picture.expose(sheet.page,state,true,false)
    check(not picture._film,"unproved clue stays covered")
    await walk_back()
    await unload()
    Slot.clear(file+".city")
    await first_street()
    await drain_audio()
    prefs.free()
    print("Proof prints · %d plates, %d images, %d failures"%[seen,shots,failures])
    quit(int(failures>0))
