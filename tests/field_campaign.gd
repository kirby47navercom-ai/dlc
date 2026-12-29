extends "res://tests/campaign_resume.gd"
## Alternate path. No free unlocks, warps or edited saves. Pick up street
## rifts at the Post Office, invest in heat early, and spend on optional tuning.
## godot --headless --fixed-fps 60 --script res://tests/field_campaign.gd
class Witness:
    extends "res://tests/evidence_input.gd"

    func solve_device(lab) -> void:
        var id: String=lab.page.id
        if id not in ["rails","cool","draft"]:
            await super.solve_device(lab)
            return
        expect(data.imprints(id)==3,"both field impressions before "+id)
        trials+=1
        var moves: String={"rails":"AFF","cool":"AAFDFFDDF","draft":"DF"}[id]
        for letter in moves:
            await key(letter.unicode_at(0) as Key)
        expect(lab.solved(),"apply the field observation "+id+" "+str(lab.study.parts))
        await key()

    func purchase(id: String) -> void:
        if not id.begins_with("OC_"):
            await super.purchase(id)
            return
        var shop=game.growth.shop
        var prior: int=state.stamps
        var level: int=state.tune(id)
        var cost: int=state.entry(id).cost
        expect(prior>=cost and not state.reason(id),id+" "+state.reason(id))
        for i in 8:
            if shop._branch==shop.TUNING_TAB: break
            await key(KEY_D)
        for i in 7:
            if shop._groups[shop._branch][shop._row].id==id: break
            await key(KEY_S)
        await read_offer(shop)
        await key()
        await host.frames(53)
        expect(state.tune(id)==level+1 and state.stamps==prior-cost,"buy "+id)
        print("Tune ",id," +",state.tune(id)," · stamps ",state.stamps)


func _initialize() -> void:
    investigate=Witness.new()
    super._initialize()


func inspect_heat(id: String) -> void:
    var x: float=city.impressions.global_position.x
    await pilot.walk_to(x-180)
    if not city.thermal: await tap(KEY_Q)
    await frames(25)
    check(city.state.research.imprints(id)==1,"left print "+id)
    await pilot.walk_to(x+180)
    await frames(24)
    await tap(KEY_Q)
    check(city.state.research.imprints(id)==3,"right print "+id)


func solve(id: String) -> void:
    await super.solve(id)
    if id=="rail": await inspect_heat("rails")


func exit_at(id: String, zone: int) -> void:
    await super.exit_at(id,zone)
    if zone==0 and not city.state.has("SYS_THERM"):
        var before: int=city.state.stamps
        await gather_rifts()
        check(city.state.stamps>before,"invest earnings from the post office")


func buy_list(parts: Array) -> void:
    var path: Array=parts.duplicate()
    if "MOV_AGILE" in path:
        path.append("SYS_THERM")
    elif "ANI_05" in path:
        path.append("OC_AUTO")
    elif "SYS_REVERT" in path:
        path.append_array(["OC_YIELD","OC_SPEED"])
    await super.buy_list(path)
    if "ECO_STAMP" in path:
        await inspect_heat("cool")
    if "ANI_05" in path:
        await pilot.walk_to(city.impressions.global_position.x-170)
        await tap(KEY_R)
        await frames(54)
        await tap(KEY_R)
        await frames(14)
        check(city.film_paused and city.state.research.imprints("draft")==1,"pause on dispatch")
        for i in 10:
            if city.state.research.imprints("draft")==3: break
            await tap(KEY_D)
        check(city.state.research.imprints("draft")==3,"advance to plate")
        await tap(KEY_Q)
        if city.thermal: await tap(KEY_Q)


func districts() -> void:
    await super.districts()
    check(city.state.research.exposures==63,"all six impressions survived")
    for id in ["OC_AUTO","OC_YIELD","OC_SPEED"]:
        check(city.state.field_skill(id),"carry "+id)
    print("PASS early heat, six prints, three tuned abilities and eleven mid-story resumes")
