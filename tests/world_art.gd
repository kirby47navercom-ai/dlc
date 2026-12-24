extends SceneTree
## --headless --fixed-fps 60 --script res://tests/world_art.gd
## Inspect the shipped scenes and marker positions, with isolated test saves.
const Stage = preload("res://case/investigation.gd").Stage
var file := "user://world_art_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var failed := false


func _initialize() -> void:
    run.call_deferred()


func check(valid: bool, label: String) -> void:
    if not valid:
        failed = true
        push_error(label)


func supported(street: Node2D, marker: Vector2) -> bool:
    if is_equal_approx(marker.y, street.get_node("Street/Ground").position.y):
        return true
    for platform in street.get_node("Paths").get_children():
        var shape: CollisionShape2D = platform.get_node("Surface")
        if not shape.one_way_collision:
            continue
        var relative := marker - shape.global_position
        var half: Vector2 = shape.shape.size * 0.5
        if absf(relative.x) <= half.x and absf(relative.y + half.y) < 1.0:
            return true
    return false


func layout(city) -> void:
    var street: Node2D = city.street
    var ring := street.get_node_or_null("Points/Hook") as Node2D
    if ring:
        var cable: Line2D = street.get_node("Paths/HookLanding/Structure/Suspension")
        check(cable.to_global(cable.points[1]) == ring.get_node("Icon").global_position,
                "wire pulley detached in " + street.name)
    for fixture in street.get_node("Decor").get_children():
        if fixture.has_node("Exhaust"):
            check(fixture.get_node("Exhaust").emitting, "missing steam")
        if fixture.material is ShaderMaterial and fixture.material.shader == preload("res://city/streets/foliage.gdshader"):
            check(fixture.material.get_shader_parameter("breeze"), "missing wind")
        if fixture.has_node("Light"):
            check(fixture.get_node("Light").is_visible_in_tree(), "unlit " + str(fixture.get_path()))
        if fixture.has_node("Contact"):
            var foot: Vector2 = fixture.get_node("Contact").global_position
            if fixture.is_in_group(&"street_clockwork") and street.has_node("Decor/PrintLine"):
                var bed: Sprite2D = street.get_node("Decor/PrintLine/Bed")
                var surface := bed.global_transform * bed.get_rect()
                check(surface.has_point(foot) and foot.y - surface.position.y < 10.0,
                        "press off its bed " + str(fixture.get_path()))
            else:
                check(foot.y > 716.0 and foot.y < 765.0, "floating prop " + str(fixture.get_path()))
    if street.has_node("Decor/PrintLine"):
        for i in 3:
            var roller: Sprite2D = street.get_node("Decor/press%d" % (11 + i))
            var seal: Node2D = street.get_node("Points/type%d/Icon" % i)
            check(absf(roller.global_position.x - seal.global_position.x) < 20, "wrong inspection hatch")
            var parts := ["Drive", "Impression" if i == 2 else "Newsprint"]
            if i == 1:
                parts.append("Impression")
            for part in parts:
                var web: Sprite2D = street.get_node("Decor/PrintLine/" + part)
                var span := web.global_transform * web.get_rect()
                check(span.intersects(roller.global_transform * roller.get_rect()),
                        "detached " + part + " at " + str(roller.name))
    for point in city.points.get_children():
        var route := point.get_node_or_null("Icon/Route") as Node2D
        if route:
            var sign: Label = route.get_node("West" if point.name == &"West" else "East")
            check(route.is_visible_in_tree() and sign.text == point.caption.trim_suffix(" 방면"),
                    "incorrect route " + str(point.get_path()))
        if point.has_node("Ray"):
            var ray: Line2D = point.get_node("Ray")
            check(ray.points[0].is_zero_approx() and ray.position.y < -100, "detached prism beam")
    for marker in city.growth.routes.get_children():
        check(supported(street, marker.position), "unreachable rift " + str(marker.get_path()))
        if marker.position.y < 760:
            for point in city.points.get_children():
                if point.name != &"Hook" and point.position.y == marker.position.y:
                    check(absf(point.position.x - marker.position.x) > 90,
                            "rift overlaps " + str(point.get_path()))


## Check connections between art and investigation markers, not fixed world offsets.
func post_line(world) -> void:
    var mouth: Node2D = world.get_node("PneumaticTube/Mouth")
    var housing: Sprite2D = world.get_node("PneumaticTube/Fittings/Manifold")
    var tube: Sprite2D = world.tube
    var toward := mouth.global_position - tube.global_position
    check(tube.get_rect().has_point(tube.to_local(mouth.global_position))
        and toward.normalized().dot(Vector2.RIGHT.rotated(tube.rotation - world.tube_rest.rotation)) > 0.95,
        "the capsule has slipped out of the mouth")
    check(world.hat.global_position.distance_to(mouth.global_position) > tube.get_rect().size.x * tube.scale.x,
        "the hat must stand clear of the pipe")
    var magnet: Sprite2D = world.get_node("PneumaticTube/InductionArm/Magnet")
    var between: Vector2 = world.hat.global_position - magnet.global_position
    var canopy: Sprite2D = world.get_node("PneumaticTube/Fittings/Bay")
    var corner: Line2D = world.get_node("PneumaticTube/Fittings/Gutter")
    var under := canopy.to_local(world.hat.global_position)
    check(absf(between.x) < 8 and between.y > 80 and between.y < 185
            and canopy.is_pixel_opaque(canopy.to_local(magnet.global_position))
            and not canopy.is_pixel_opaque(under), "cap floats under a solid beam in an open bay")
    var valve: Sprite2D = world.get_node("PneumaticTube/Fittings/Outfall")
    check(canopy.is_pixel_opaque(canopy.to_local(valve.global_position))
            and not valve.get_rect().has_point(valve.to_local(magnet.global_position)),
            "only the capsule sits in the wall tube")
    var wire: Line2D = world.get_node("PneumaticTube/InductionArm/Lead")
    for bend in corner.points:
        check(wire.points.has(wire.to_local(corner.to_global(bend))), "hanging loop must be part of the hidden wire")
    check(magnet.get_rect().has_point(magnet.to_local(wire.to_global(wire.points[0])))
            and valve.get_rect().has_point(valve.to_local(wire.to_global(wire.points[-1]))),
            "copper wire does not reach the magnet or valve")
    check(housing.get_rect().has_point(housing.to_local(world.pressure.global_position)), "lever off the manifold")


func street_fixtures(city, resting_places: Dictionary) -> void:
    var points: Node2D = city.points
    var decor: Node2D = city.street.get_node("Decor")
    var crowd: Node2D = city.growth.get_node("Visuals/Crowd")
    check(crowd.z_index > points.z_index and city.hero.z_index > crowd.z_index,
        "a pedestrian would pass between a bench and its contents")
    var witness := points.get_node("NPC") as Node2D
    var feet: Vector2 = witness.get_node("Shade").position
    check(absf(feet.x) < witness.reach and feet.y <= -70.0 and feet.y >= -105.0,
        "witness must be in reach on the rear pavement " + city.street.name)
    check(witness.reach - absf(feet.x) >= 90.0, "no prompt beside the witness " + city.street.name)
    check(is_equal_approx(witness.get_node("Glint").position.x, feet.x),
        "interview marker off the witness " + city.street.name)
    if points.has_node("chest"):
        var anchor: Sprite2D = decor.get_node("SortingCase/Drawers")
        var seal: Sprite2D = points.get_node("chest/Seal")
        var panel: Sprite2D = points.get_node("chest/Icon")
        check(anchor.get_rect().has_point(anchor.to_local(panel.global_position))
            and panel.get_rect().has_point(panel.to_local(seal.global_position)),
            "drawer does not contain the letter " + city.street.name)
        check(points.get_node("chest/Shade").self_modulate.a == 0.0, "shadow left on the street")
    if city.zone == 0:
        check(not decor.get_node("PostalLine/InductionArm/Current").visible, "magnet live on return")
        for key: String in resting_places:
            var piece: Sprite2D = points.get_node(key + "/Icon")
            check(piece.global_position.distance_to(resting_places[key]) <= 6.0, "post revisit " + key)
    if city.zone == 3:
        for pair in [["a","Plaster"],["b","PottingBed"]]:
            var piece: Sprite2D = points.get_node(pair[0]+"/Icon")
            var support: Sprite2D = decor.get_node(pair[1])
            check(support.get_rect().has_point(support.to_local(piece.global_position)), "off " + pair[1])
    if city.zone == 5:
        var channel: Sprite2D = decor.get_node("SideChannel")
        var bag: Sprite2D = points.get_node("a/Icon")
        check(channel.get_rect().has_point(channel.to_local(bag.global_position)), "bag outside the channel")


func replay_line(city) -> void:
    var hero: Node2D = city.hero
    var origin := hero.global_position
    var echo: Sprite2D = city.get_node("Echo")
    for key in (["b","lens1"] if city.zone == 6 else ["b"]):
        var point := city.points.get_node(key) as Node2D
        var start: Node2D = point.get_node("ReplayFrom")
        var end: Node2D = point.get_node("ReplayTo")
        for side in [-1,1]:
            hero.global_position = point.global_position + Vector2(side * (point.reach - 1.0),0)
            city._replay()
            check(echo.global_position == start.global_position and city.to_global(city._echo_end) == end.global_position,
                "replay changed with player side " + key)
        if city.zone == 4:
            var mouth: Sprite2D = city.street.get_node("Decor/CopyPipe")
            check(mouth.get_rect().has_point(mouth.to_local(end.global_position))
                and end.global_position.y < start.global_position.y and not start.visible, "press capsule misses tube")
        else:
            check(start.global_position.x > hero.global_position.x + 120 and end.global_position.x > start.global_position.x
                and is_zero_approx(echo.rotation), "recording covers the investigator " + key)
    hero.global_position = origin
    city.echo_left = 0.0
    echo.hide()
    city._visuals()


func check_bridge(city) -> void:
    var start: Vector2 = city.hero.global_position
    for index in [2,3]:
        var site = city.growth.get_node("Rifts").get_child(index)
        var mark: Marker2D = city.growth.routes.get_child(index)
        var seam: Node2D = site.get_node("Crack")
        var bridge: Node2D = city.street.get_node(mark.get_meta("bridge"))
        check(bridge.global_position == mark.global_position and seam.global_position.y > bridge.global_position.y
            and seam.global_position.y < bridge.global_position.y + 20.0, "crack off the deck")
        city.hero.global_position = Vector2(mark.global_position.x, city.street.get_node("Street/Ground").global_position.y)
        for active in [true, false]:
            city.pixel = active
            city._visuals()
            check(site.modulate.a == float(active), "missing bridge left a floating crack")
            check(not site.reachable(city.hero.global_position), "remote magnet through the floor")
            check(site.reachable(mark.global_position) == active, "same support for drawing and collecting")
        city.hero.global_position = mark.global_position
        check(not site.reachable(city.hero.global_position), "crossing an empty space cannot raise a stamp")
    city.hero.global_position = start


func check_rift(city) -> void:
    var hero: Node2D = city.hero
    var origin := hero.global_position
    var site = city.growth.get_node("Rifts/Site0")
    var seam: Line2D = site.get_node("Crack")
    var point := seam.global_position
    for delta in [Vector2.RIGHT * 420.0, Vector2.ZERO, Vector2.LEFT * 450.0]:
        hero.global_position = point + delta
        check(not site.is_processing() and site.source() == point and not site.has_node("Fragment"),
            "passing by should leave the seam in the paving")
    hero.global_position = origin


func physical_traces(city) -> void:
    var tools := {2:{"heat":"Q"}, 3:{"a":"Q","b":"Q"}, 4:{"b":"R"},
        6:{"a":"Q","b":"R","lens0":"Q","lens1":"R","lens2":"F"}}
    if not tools.has(city.zone):
        return
    var points: Node2D = city.points
    var ids: Dictionary = tools[city.zone]
    for tool in ["", "Q", "R", "F"]:
        city.thermal = tool == "Q"
        city.echo_left = 1.0 if tool == "R" else 0.0
        city._wire_used = tool == "F"
        city._visuals()
        for id: String in ids:
            var site := points.get_node(id)
            var visible: bool = ids[id] == tool
            check(site.get_node("Residue").visible != visible and
                (site.get_node("Icon").modulate.a > 0.0) == visible, "wrong tool reveals " + site.name)
    city._wire_used = false
    city._visuals()
    if city.zone == 2:
        var vent: Sprite2D = city.street.get_node("Paths/Loft/Flue")
        var cinder: Polygon2D = points.get_node("heat/Residue/Cinder")
        check(vent.get_rect().has_point(vent.to_local(cinder.global_position)), "burned corner left the vent")
    if city.zone == 4:
        var mouth: Marker2D = points.get_node("b/ReplayTo")
        var page: Polygon2D = points.get_node("b/Residue/Crease")
        check(page.global_position.distance_to(mouth.global_position) < 21.0, "torn edge misses tube mouth")
    if city.zone == 6:
        var lead: Line2D = points.get_node("lens2/Lead")
        check(lead.to_global(lead.points[-1]).distance_to(points.get_node("Hook/Icon").global_position) < 1.0,
            "final lens is not linked to the wire hook")


func roof_evidence(city) -> void:
    for site in city.roofs.get_node("Records").get_children():
        var progress = preload("res://casework/progress.gd").new()
        for id in site.requires:
            progress.facts[id] = true
        site.refresh(progress, 6, 1)
        var deck: Node2D = city.roofs.get_node(site.waypoints[-1])
        var paper: Sprite2D = site.get_node("Paper")
        var before := paper.global_position
        check(not site.get_node("Spark").visible, "premature guide " + site.id)
        progress.tracking = site.id
        site.refresh(progress, 6, 1, false, true)
        check(site.get_node("Spark").visible and site.get_node("Echo").visible and not site.is_processing(),
            "static tracking mark " + site.id)
        progress.tracking = ""
        site.refresh(progress, 6, 0, true)
        check(site.get_node("Spark").visible and site.is_processing(), "guide restored " + site.id)
        check(site.available and site.global_position.is_equal_approx(deck.global_position),
            "unreachable evidence " + site.id)
        site._process(0.42)
        check(before == paper.global_position, "evidence drift " + site.id)
        progress.records[site.id] = true
        site.refresh(progress, 6, 1)
        check(not site.available and not site.get_node("Spark").visible and not site.get_node("Echo").visible
            and not city.roofs.toward(site.id,city.hero), "false trail after inspection " + site.id)
        var installed := String(site.id) in ["pause", "wall", "sun", "spare"]
        check(site.visible == installed and deck.visible, "missing fixture " + site.id)
        site.refresh(city.state.research,city.record.level)


func pedestrian_flow(city, visual) -> void:
    var crowd: Node2D = visual.get_node("Crowd")
    var witness: Sprite2D = city.points.get_node("NPC/Icon")
    var strength: float = visual._strength
    var distance: float = visual._distance
    for density: float in [1.0, 1.5]:
        visual._strength = density
        var directions := 0
        for step in 96:
            visual._distance = (visual._width + 240.0) * 2.0 * step / (density * 96.0)
            visual._town(0.0)
            var passing := 0
            for person in crowd.get_children():
                if person.visible and absf(person.global_position.x - witness.global_position.x) < 310.0:
                    passing += 1
                    directions |= 1 << (person.get_index() % 2)
            check(passing <= 1, "oncoming pedestrians meet at the interview")
        check(directions == 3, "both street lanes stay in service")
    visual._distance = distance
    visual._strength = strength


func run() -> void:
    var game = preload("res://scenes/main.tscn").instantiate()
    game.get_node("Investigation").save_path = file
    root.add_child(game)
    var wake: CPUParticles2D = game.world.get_node("Spots/Hat/Updraft")
    var tube: CPUParticles2D = game.world.get_node("PneumaticTube/Exhaust")
    var current: Node2D = game.world.get_node("PneumaticTube/InductionArm/Current")
    check(not current.is_visible_in_tree() and not wake.emitting and tube.emitting, "do not show the trick in the opening")
    check(not game.world.induction.visible and game.world.get_node("PneumaticTube/Fittings/Gutter").is_visible_in_tree(),
        "only the loose loop protrudes from the gutter")
    post_line(game.world)
    var state = game.book.growth
    game.book.stage = Stage.CENSORED
    game.growth.bind(state, -1)
    game.world.apply_stage()
    check(not current.visible and not wake.emitting and not tube.emitting and not game.world.get_node("Spots/Awning/Pier").visible, "theft")
    state.earn(215, 950)
    for i in range(1, 4):
        state.owned["GFX_0%d" % i] = true
    game.world.apply_stage()
    check(not current.visible and not wake.emitting and tube.emitting and game.world.get_node("Spots/Awning/Pier").visible,
        "restoring colour cannot solve a case")
    game.book.stage = Stage.TRACE
    game.book.solved = preload("res://case/investigation.gd").Site.HAT
    game.world.apply_stage()
    check(current.is_visible_in_tree() and wake.emitting and not game.world.saw_wiring(), "a deduction can uncover the coil without a detour")
    game.book.stage = Stage.RELEASED
    game.world.apply_stage()
    check(not current.visible and not wake.emitting, "released objects still floating")
    check(game.world.hat.position == game.world.hat_rest.position
        and game.world.tube.position == game.world.tube_rest.position
        and is_equal_approx(game.world.tube.rotation, game.world.tube_rest.rotation), "release pose")
    var resting_places := {"a":game.world.hat_rest.global_position,"b":game.world.tube_rest.global_position}
    game._continue_city()
    var city = game.city
    city.record.level = 6
    await city.travel(1)
    check(not city.street.get_node("Decor/lamp1/Light").visible, "premature light")
    check(not city.points.get_node("Copper/Icon/Route").visible, "premature sign")
    for id in ["GFX_04", "GFX_05", "GFX_06", "GFX_07", "UI_MAP", "SYS_REVERT"]:
        city.state.owned[id] = true
    for index in 7:
        await city.travel(index)
        city._field()
        await physics_frame
        var lens: ShaderMaterial = city.get_node("PixelLayer/Resolution").material
        check(city.zone == index and lens.get_shader_parameter("daylight"), "light filter")
        layout(city)
        street_fixtures(city, resting_places)
        physical_traces(city)
        roof_evidence(city)
        if index == 5:
            check_bridge(city)
        if index in [4, 6]:
            replay_line(city)
    check_rift(city)
    city.state.owned["ECO_TOWN"] = true
    var visual = city.growth.get_node("Visuals")
    visual.refresh()
    pedestrian_flow(city, visual)
    visual._town(0)
    var walker := visual.get_node("Crowd/Walker1") as Node2D
    var original_size := walker.scale
    var gait: AnimatedSprite2D = walker.get_node("Walker")
    var camera: Camera2D = city.hero.get_node("Follow")
    city.hero.position.x = 600
    camera.reset_smoothing()
    camera.force_update_scroll()
    visual._distance = 3250.0
    visual._town(0)
    var old_cursor := Vector2(gait.frame, gait.frame_progress)
    var old_x := walker.position.x
    visual._town(0.57)
    check(walker.position.x > old_x + 40 and Vector2(gait.frame, gait.frame_progress) == old_cursor,
            "a distant walker travels without drawing each step")
    city.hero.global_position = walker.global_position
    camera.reset_smoothing()
    camera.force_update_scroll()
    visual._town(0)
    var arrived := Vector2(gait.frame, gait.frame_progress)
    var foot: Sprite2D = walker.get_node("Contacts").get_child(0)
    var arrived_contact := foot.position
    # Node2D stores the street coordinate as a float32. Reconstructing the
    # phase from that coordinate loses a fraction of a thousandth of a pixel.
    visual._walk_pose(walker, walker.position.x + 120.0, true)
    check(arrived != old_cursor and arrived.x == gait.frame and absf(arrived.y - gait.frame_progress) < .0001
            and arrived_contact.distance_to(foot.position) < .001, "camera jump restores the current gait and foot contact")
    for i in 10:
        visual._town(1.0 / 60)
    check(walker.visible and walker.modulate.a < .1 and walker.scale == original_size, "walker crossing the detective")
    city.hero.position.x = 600
    city.echo_left = 1.0
    var echo: Sprite2D = city.get_node("Echo")
    echo.global_position = walker.global_position
    echo.show()
    walker.modulate.a = 1.0
    visual._town(0.1)
    check(walker.modulate.a < .1, "a passerby obscures a projection")
    city.music.stop_all()
    game.queue_free()
    # Fixed-FPS tests can finish before the audio mixer releases its clips.
    var deadline := Time.get_ticks_msec() + 250
    while Time.get_ticks_msec() < deadline:
        OS.delay_msec(2)
        await process_frame
    print("World art: postal line, station fixtures, replay paths, rooftop evidence, signs, wires and rifts")
    quit(1 if failed else 0)


func _finalize() -> void:
    for path in [file, file + ".city"]:
        preload("res://case/save_slot.gd").clear(path)
