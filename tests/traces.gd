extends "res://tests/automation.gd"
## Check every street twice: tools alone do not reveal deductions. The field changes only after proof.
var signs := 0
var observed := {}
var town


func arrive(index: int) -> void:
    city.record.flags["%d:visited" % index]=true
    city.travel(index)
    await frames(30)
    check(city.mode==city.Mode.FIELD,"arrival "+str(index))


func place(at: Vector2, label: String, delay := 4) -> void:
    actor.position=at
    actor.velocity=Vector2.ZERO
    actor.arrive()
    actor.get_node("Follow").reset_smoothing()
    await frames(delay)
    if label:
        await snap("trace_"+label)


func assertions() -> void:
    for signpost in city._traces:
        check(city.street.is_ancestor_of(signpost),"old port detached")
        var known: bool=town.research.proved(signpost.law)
        var expected: bool=known and not (signpost.before_opening and city._all("prism",3))
        check(signpost.visible==expected,"%d %s proof %s" % [city.zone,signpost.law,str(known)])
        if known:
            observed[signpost.law]=true


func restore(id: String) -> void:
    town.research.prove(id)
    city.growth.proven(id)
    await frames(32)
    await assertions()


func play() -> void:
    file="user://traces_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
    await station()
    town=city.state
    town.xp=1980
    city.record.save_failed.connect(func(): check(false,"profile should survive a revisit"))
    city.record.level=6
    for i in range(1,6):
        for tag in city.record.REWARDS:
            city.record.flags["%d:%s" % [i,tag]]=true
    for upgrade in town.upgrades:
        if upgrade.id!="SYS_OWL":
            town.unlock_old([upgrade.id])
    city.apply_growth()
    for i in 7:
        await arrive(i)
        signs+=city._traces.size()
        await assertions()
    await arrive(1)
    await place(Vector2(3250,772),"before")
    await restore("iron")
    await snap("trace_brakes")
    await arrive(2)
    await restore("mold")
    await place(Vector2(2730,772),"mold")
    await arrive(3)
    await place(Vector2(6070,772),"vault")
    await restore("key")
    await snap("trace_key")
    await restore("wall")
    await snap("trace_wall")
    for i in 3:
        city.mark("prism"+str(i))
    city.apply_growth()
    await assertions()
    await frames(24)
    await snap("trace_open")
    await restore("cups")
    await place(Vector2(2360,-492),"tea",12)
    await arrive(4)
    await restore("edit")
    await place(Vector2(4900,380),"press")
    await arrive(5)
    await place(Vector2(2560,772),"single")
    await restore("boots")
    await snap("trace_both")
    await restore("diary")
    await place(Vector2(6870,402),"gear")
    await arrive(6)
    await place(Vector2(5050,765),"projection",46)
    await restore("sun")
    await frames(82)
    var vista=city.growth.get_node("Visuals").vista
    check(vista.get_shader_parameter("weather")>.65,"wind behind the projector")
    await snap("trace_cloud")
    await arrive(5)
    check(vista.get_shader_parameter("weather")==0.0,"no weather underground")
    await arrive(0)
    await assertions()
    check(observed.size()==8 and signs>=35,"street coverage")
    await unload()
    await drain_audio()
    print("Traces · ",signs," marks, eight visual rules and moving cloud bank · ",failures," failures")
    quit(int(failures>0))
