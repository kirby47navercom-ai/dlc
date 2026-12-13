extends "res://tests/automation.gd"
## Use an isolated profile and the same presses as on the field and map.
var pilot:=preload("res://tests/upper_input.gd").new()
var notebook
var map
var register


func destination(to: int) -> void:
    await tap(KEY_M)
    for i in 7:
        if map._at==to:
            break
        await tap(KEY_D if map._at<to else KEY_A)
    await frames(19)
    for child in ["Origin","Target","Limited","Remaining"]:
        var cap: Label=map.get_node("Route/"+child)
        var w:=cap.get_theme_font("font").get_string_size(cap.text,HORIZONTAL_ALIGNMENT_LEFT,-1,cap.get_theme_font_size("font_size")).x
        if cap.visible:
            check(w<=(311 if child in ["Origin","Target"] else 328),child+" text fits "+str(w))
    check(map._at==to and map.visible and map._map,"destination "+str(to))


func direct(to: int, shot := false) -> void:
    await destination(to)
    check(map.get_node("Route/Freight").visible and map.get_node("Route/Freight/Guide").light,"freight advertised")
    if shot:
        await snap("map_cart")
    var before: float=city.state.research.distance
    var posted: int=city.state.runs.get("posted",0)
    await tap(KEY_F)
    await frames(16)
    check(city.zone==to and city.mode==city.Mode.FIELD and city.hero.can_move,"freight to "+str(to))
    var platform=city.street.get_node("FreightArrival")
    check(city.hero.position.distance_to(platform.position)<4,"arrival "+str(to))
    check(is_equal_approx(city.state.research.distance,before) and city.state.runs.get("posted",0)==posted,"no posts by warp")


func select_record(id: String) -> void:
    await tap(KEY_N)
    await frames(12)
    check(notebook.visible,"N")
    for i in 7:
        if notebook.choice==city.state.research.TOPICS[notebook.ch].find(id):
            break
        await tap(KEY_S)
    await tap()
    await frames(6)


func track() -> void:
    city.state.research.prove("watch")
    city.state.research.prove("iron")
    await select_record("time")
    check(register.tracking=="time" and not notebook.visible,"walking directions")
    var page=register.FILES.page("time")
    check(register.target(page)==city.roofs.route("time"),"first marker")
    await destination(1)
    check(map.tracked==1,"tracked pin")
    await snap("map_selected")
    await tap(KEY_ESCAPE)
    await select_record("time")
    check(not register.tracking and not notebook.visible,"cancel")
    await select_record("time")
    await pilot.walk_to(3730)
    await frames(8)
    check(register.target(page)==city.roofs.get_node("Decks/ClockStep"),"first landing")
    await snap("map_start")
    await pilot.jump("ClockStep")
    check(register.target(page)==city.roofs.get_node("Decks/Clock"),"last landing")
    await pilot.jump("Clock")
    await pilot.pick("time")
    check(register.tracking.is_empty(),"paper collected")
    for district: PackedScene in city.districts:
        var street=district.instantiate()
        var high=street.get_node("Upper")
        for paper in high.get_node("Records").get_children():
            check(paper.waypoints.size()>=2,"continuous "+paper.id)
            for path in paper.waypoints:
                check(high.has_node(path),"marker "+path)
            var final=high.get_node(paper.waypoints[-1])
            check(final.position==paper.position,"right landing "+paper.id)
            # 안내문이 "도트 발판으로만"이라 하면 기록이 놓인 발판도 도트 발판이어야 한다.
            for kind in [["도트",1],["선화",2]]:
                if paper.description.contains(kind[0]+" 발판으로만"):
                    check(final.layer==kind[1],"landing layer "+paper.id)
        street.free()


func play() -> void:
    file="user://freight_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
    await station()
    map=city.get_node("Book")
    pilot.bind(self,city)
    notebook=city.growth.dossier
    register=notebook.registry
    city.state.unlock_old(["MOV_AGILE","UI_MAP","UI_GUIDE","GFX_01","GFX_02","GFX_03","ANI_01","ANI_02"])
    city.apply_growth()
    city.growth.refresh()
    check(city.street.get_node("Vista").visible,"tracking after street restoration")
    await track()
    city.record.save_failed.connect(func(): check(false,"active tram slot failed"))
    city.record.level=5
    for i in range(1,5):
        for tag in city.record.REWARDS:
            city.record.flags["%d:%s" % [i,tag]]=true
    city.record.flags["2:visited"]=true
    city.record.level=2
    city.state.research.prove("cool")
    city.state.research.prove("replace")
    city.state.unlock_old(["MOV_DASH"])
    await destination(1)
    await tap()
    await frames(8)
    check(city.zone==1 and city.goal().begins_with(register.FILES.files[1].region) and not "노선도" in city.goal(),"rooftop record ahead of the case street: "+city.goal())
    city.record.level=5
    await destination(2)
    await tap(KEY_F)
    check(map.visible and not map.get_node("Route/Freight").visible,"before cart")
    await tap(KEY_ESCAPE)
    city.state.research.prove("cart")
    await destination(3)
    await tap(KEY_F)
    check(map.visible and not map.get_node("Route/Freight").visible,"no bypass first arrival")
    await tap(KEY_ESCAPE)
    city.record.flags["3:visited"]=true
    city.state.runs.train_cd=4.0
    await direct(2,true)
    await direct(1)
    await direct(3)
    await direct(1)
    city.state.research.prove("draft")
    check(not city.record.seal_on_map(4),"no premature notch")
    city.state.research.prove("punch")
    await destination(4)
    for i in 7:
        check(map._pins[i].get_node("Point/Notch").visible==(i in [0,4]),"matching punches only "+str(i))
    await snap("map_punch")
    await tap(KEY_ESCAPE)
    city.record.flags["5:npc"]=true
    await destination(5)
    check(map._pins[5].get_node("Point/Notch").visible,"only after Toby")
    await snap("map_toby")
    await tap(KEY_ESCAPE)
    city.state.runs.train_cd=0.0
    await destination(3)
    await tap()
    check(city.zone==3 and actor.position.distance_to(city.street.get_node("Spawn").position)<4,"ordinary arrival unchanged")
    await unload()
    await drain_audio()
    print("Freight · four shortcuts, seven stops, fifteen trace routes · %d failures" % failures)
    quit(int(failures>0))
