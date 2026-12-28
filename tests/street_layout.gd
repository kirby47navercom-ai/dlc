extends "res://tests/automation.gd"
## 구역 이동, 이전 저장, 같은 층의 조사 범위, 화면 양 끝을 실제 게임 씬에서 검사한다.
var live := DisplayServer.get_name() != "headless"
var rendered := 0
var total_span := 0
var targets := 0
var arrivals := 0


func _one_wall(first: String, second: String) -> bool:
    return [first, second] in [["a", "Vault"], ["Vault", "a"]]


func spacing(world: Node2D, growth, points: Node2D, zone: int) -> void:
    var locations: Array[Vector2] = []
    var names: Array[String] = []
    var radii: Array[float] = []
    var ground: Array[float] = []
    var viaduct: Node2D = growth.get_node("Visuals/Viaduct")
    var engine: Sprite2D = viaduct.get_node("Engine")
    var train := engine.transform * engine.get_rect()
    train.position.y += viaduct.position.y
    # A passing carriage needs its own skyline, clear of the foreground railing.
    var quay: Sprite2D = world.get_node("Quay").get_child(0)
    var quay_top := world.to_local(quay.to_global(quay.get_rect().position)).y
    check(train.position.y >= 0.0 and train.end.y < quay_top,
            "viaduct outside the background band " + str(world.name))
    var ribs: Node2D = viaduct.get_node("ViaductRibs")
    var last: Rect2
    for rib: Node2D in ribs.get_children():
        var arch: Sprite2D = rib.get_node("Arch")
        var span := (rib.transform * arch.transform) * arch.get_rect()
        check(rib.modulate.a * ribs.modulate.a * arch.modulate.a * viaduct.modulate.a == 1.0,
                "transparent iron pier " + str(world.name))
        check(viaduct.position.y + span.end.y >= 667.0, "short viaduct pier " + str(world.name))
        if last.has_area():
            check(is_equal_approx(last.end.x, span.position.x), "viaduct gap at " + rib.name)
        var edge := span.end.x
        for segment: Sprite2D in rib.get_children().slice(1):
            var join := (rib.transform * segment.transform) * segment.get_rect()
            check(is_equal_approx(edge, join.position.x), "girder joint at " + segment.name)
            edge = join.end.x
        check(is_equal_approx(edge - span.position.x, 750.0), "one pier per three carriages")
        span.end.x = edge
        last = span
    for camera_x in [0.0, 1790.0, 2272.72, 2272.73, 8200.0]:
        var shift := 125.0 - fposmod(camera_x * 0.33, 750.0)
        check(ribs.get_child(0).position.x + shift <= 0 and last.end.x + shift >= 1600, "iron covers viewport")
    if points.has_node("Hook"):
        var support: Node2D = world.get_node("Paths/HookLanding/Structure")
        var rope: Line2D = support.get_node("Suspension")
        var hook: Marker2D = support.get_node("RailHoist/Trolley/Pin")
        check(rope.to_global(rope.points[2]).distance_to(hook.global_position) < 3.0,
                "hoist cable misses the trolley " + str(world.name))
        check(viaduct.z_index < support.get_node("RailHoist").z_index, "train in front of the columns")
    if world.has_node("Upper/Decks"):
        var embankment: float = world.get_node("Street/Ground").global_position.y - 105.0
        for deck in world.get_node("Upper/Decks").get_children():
            if not deck.fixed_balcony:
                continue
            var wall: Sprite2D = deck.get_node("Masonry")
            var extent := wall.global_transform * wall.get_rect()
            check(absf(extent.position.y - deck.global_position.y) < 2.0 and extent.end.y >= embankment,
                    "unsupported rooftop " + str(world.name) + "/" + str(deck.name))
            check(wall.self_modulate.a == 1.0 and wall.z_index < deck.get_node("Roof").z_index,
                    "facade covers the roof " + str(deck.name))
    for point in points.get_children():
        if point.name == &"Hook":
            continue # 발판 아래에서 F로 조작한다.
        # Keep the moving train clear of Nora's face even when it crosses a stop.
        var eye_level: float = point.position.y - 106.0
        check(eye_level + 37.0 < train.position.y or eye_level - 37.0 > train.end.y,
                "track behind " + str(world.name) + "/" + str(point.name))
        names.append(point.name)
        locations.append(point.global_position)
        radii.append(point.reach)
        # The hidden door replaces the wall trace at the same spot. Only one of them answers E.
        if is_equal_approx(point.position.y,772.0) and point.name != &"Vault":
            ground.append(point.position.x)
    var boxes: Array[Rect2] = points.reach_boxes()
    check(boxes.size() == names.size() and not points.is_processing(), "editor guide off " + str(world.name))
    for i in boxes.size():
        check(boxes[i].get_center().is_equal_approx(locations[i]), "misplaced reach box " + names[i])
        for j in i:
            check(_one_wall(names[i], names[j]) or not boxes[i].intersects(boxes[j]), "overlapping E rectangles " + names[i] + "/" + names[j])
    ground.sort()
    var longest := 0.0
    for i in range(1, ground.size()):
        var gap := ground[i] - ground[i-1]
        check(gap >= 440.0, "%s crowded ground at %d" % [world.name,ground[i]])
        longest = maxf(longest,gap)
    check(longest >= 840.0, "%s lacks an open stretch" % world.name)
    for marker in growth.routes.get_children():
        names.append(marker.name)
        locations.append(marker.position)
        radii.append(107.0 * growth.state.CATALOG.motion_reach)
    if world.has_node("RedLetter"):
        var beacon = world.get_node("RedLetter")
        names.append("RedLetter")
        locations.append(beacon.position)
        radii.append(beacon.radius)
    if zone in [0, 1]:
        for stop in (["Mail0","Mail1","Mail2"] if zone == 0 else ["Dispatch"]):
            var at: Vector2 = growth.get_node("Routes/" + stop).position
            names.append(stop)
            locations.append(at)
            radii.append(106.0)
            if stop == "Mail1":
                names.append("Mail1_ground")
                locations.append(Vector2(at.x,772))
                radii.append(106.0)
    var limit: int = actor.get_node("Follow").limit_right
    total_span += limit
    targets += locations.size()
    check(limit >= (5300 if zone < 0 else 7400), "width " + str(world.name))
    var deck_end := 0.0
    for tile: Sprite2D in world.get_node("Quay").get_children():
        check((deck_end == 0.0 or is_equal_approx(tile.position.x, deck_end)) and not tile.centered,
                "quay overlap or gap " + str(tile.get_path()))
        check(tile.flip_h == (tile.get_index() % 2 == 1), "mismatched pipe ends " + str(tile.get_path()))
        deck_end = tile.position.x + tile.texture.get_width() * tile.scale.x
    check(deck_end >= limit and world.get_node("Daylight").offset_right >= limit, "coverage " + str(world.name))
    check(growth.get_node("Prototype/Grid").offset_right >= limit, "grid " + str(world.name))
    var spawn_at: Vector2 = world.spawn if zone < 0 else world.get_node("Spawn").position
    for i in locations.size():
        var initial := (spawn_at - locations[i]).abs()
        if initial.y < 68:
            check(initial.x > radii[i] + 28.0, "%s spawn touches %s" % [world.name,names[i]])
        check(locations[i].x > 0 and locations[i].x < limit, "out of bounds " + names[i])
        for j in i:
            var gap := (locations[i] - locations[j]).abs()
            if gap.y < 68:
                check(_one_wall(names[i], names[j]) or gap.x > radii[i] + radii[j], "%s overlap %s/%s" % [world.name, names[i], names[j]])
    print("%s %d px, %d targets, longest interval %d px" % [world.name,limit,locations.size(),longest])


func ends(world: Node2D, opening := false) -> void:
    if not live:
        return
    var camera := actor.get_node("Follow") as Camera2D
    var sky := world.get_node("City" if opening else "Vista") as Sprite2D
    for side in ["west","east"]:
        actor.position = Vector2(570 if side == "west" else camera.limit_right - 570,772)
        actor.velocity = Vector2.ZERO
        camera.position.x = 0.0
        camera.reset_smoothing()
        camera.force_update_scroll()
        await frames(12)
        await RenderingServer.frame_post_draw
        var left := sky.get_global_transform_with_canvas().origin.x
        var right := left + sky.texture.get_width() * sky.scale.x
        var label := "street_%s_%s" % [str(world.name).to_lower(),side]
        check(left < 1 and right >= 1600 and sky.is_visible_in_tree(), "sky " + label)
        var offset := -root.canvas_transform.origin.x
        check(absf(offset - (0.0 if side == "west" else camera.limit_right - 1600.0)) < 4.0, "edge " + label)
        await snap(label)
        rendered += 1


func high_jump(path: String) -> void:
    var at: Vector2 = city.street.get_node("Paths/" + path).position
    actor.position = at - Vector2(0,2)
    actor.velocity = Vector2.ZERO
    var follow := actor.get_node("Follow") as Camera2D
    follow.reset_smoothing()
    follow.force_update_scroll()
    await frames(42)
    var sky := city.street.get_node("Vista") as Sprite2D
    var before: float = actor.position.y
    var headroom := 900.0
    var wing := 900.0
    var sky_top := -900.0
    var sky_bottom := 1800.0
    city.hud.hint("균열 회수    우표 +5    XP +15", 2)
    await tap(KEY_SPACE)
    for frame in 70:
        await physics_frame
        var feet: float = actor.get_global_transform_with_canvas().origin.y
        var top := sky.get_global_transform_with_canvas().origin.y
        sky_top = maxf(sky_top, top)
        sky_bottom = minf(sky_bottom, top + sky.texture.get_height() * sky.scale.y)
        headroom = minf(headroom, feet)
        wing = minf(wing, city.owl.get_global_transform_with_canvas().origin.y)
        if frame == 21:
            check(actor.position.y < before - 200, "jump " + path)
            if live:
                await snap("jump_" + path)
    check(actor.is_on_floor(), "land " + path)
    check(headroom > 315 and wing > 147, "notice covers jump " + path)
    check(sky_top <= 0 and sky_bottom >= 900, "jump outside sky " + path)
    print("Jump %s, top clearance Nora %.1f, Otto %.1f" % [path,headroom - 180,wing - 42])


func alley() -> void:
    spawn()
    await frames(6)
    await finish_lines()
    await ends(game.world,true)
    game.book.stage = Stage.CENSORED
    game.growth.bind(book.growth,-1)
    game.world.apply_stage()
    spacing(game.world,game.growth,game.world.spots,-1)
    for item in [[1836,"Hat"],[2200,"Capsule"],[2655,"Drain"],[3050,"Lever"],[3625,"Bench"],[4470,"Gate"]]:
        check(is_equal_approx(game.world.from_original_street(item[0]),alley_x(item[1])), "old " + item[1])
    check(alley_x("Capsule")-alley_x("Crate") < 1200.0, "first walk stays short")
    var old_growth: Dictionary = book.growth.snapshot()
    old_growth.runs.offer_x = 2200
    var pending := {"version":2,"stage":1,"evidence":3,"solved":0,"growth":old_growth,"x":2018}
    game.queue_free()
    await frames(5)
    var save := FileAccess.open(file,FileAccess.WRITE)
    save.store_string('{"version":1,"stage":4,"evidence":31,"solved":7,"x":3050}')
    save.close()
    await verify_checkpoint(false)
    save = FileAccess.open(file,FileAccess.WRITE)
    save.store_string(JSON.stringify(pending))
    save.close()
    await verify_checkpoint(true)


func verify_checkpoint(offer: bool) -> void:
    for i in 2:
        spawn()
        await frames(6)
        var expected := (alley_x("Hat") + alley_x("Capsule")) * 0.5 if offer else alley_x("Lever")
        check(game.mode == Mode.RESUME and is_equal_approx(actor.position.x, expected), "legacy checkpoint %d" % i)
        if offer:
            check(is_equal_approx(book.growth.runs.get("offer_x",-1),alley_x("Capsule")), "portable bench %d" % i)
        check(book.save_at(actor.position.x), "write widened checkpoint")
        game.queue_free()
        await frames(4)


func backtrack(zone: int, exit_name: String, destination: int, arrival: String) -> void:
    await city.travel(zone)
    city._field()
    actor.position = city.points.get_node(exit_name).position
    actor.velocity = Vector2.ZERO
    await frames(4)
    await tap()
    await frames(4)
    check(city.zone == destination, "exit %d/%s" % [zone,exit_name])
    if city.zone != destination:
        return
    var marker: Node2D = city.points.get_node(arrival + "/Arrival")
    check(actor.position.distance_to(marker.global_position) < 1.5 and actor.is_on_floor(), "return near " + arrival)
    check(city._nearest() == null and city.growth.nearest() == -1, "step clear of " + arrival)
    arrivals += 1


func play() -> void:
    file = "user://streets_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
    await alley()
    await station()
    city.state.earn(650,3000)
    city.record.level = 6
    for index in range(7):
        city.record.mark("%d:visited" % index)
        if index > 0:
            for flag in ["npc","a","b","asked"]:
                city.record.mark("%d:%s" % [index,flag])
            if index < 6:
                city.record.mark("%d:won" % index)
    city.state.can_fix_owl = true
    for part in city.state.upgrades:
        if not city.state.has(part.id) and part.id != "SYS_OWL":
            check(city.state.purchase(part.id), "street fixture " + part.id)
    city.state.last_badge = ""
    for index in 7:
        await city.travel(index)
        city._field()
        await frames(34 if live else 4)
        check(city.zone == index, "entry %d" % index)
        spacing(city.street,city.growth,city.points,index)
        if index in range(1,6):
            city.record.level = index
            var desk := city.points.get_node("Desk") as Node2D
            for step in [[-330,"D"],[0,"E"],[330,"A"]]:
                actor.position = desk.position + Vector2(step[0],0)
                check(city.goal().begins_with(step[1] + "   검수 작업대"), "desk guidance %d %s" % [index,step[1]])
            city.record.level = 6
        await ends(city.street)
        if index == 1 or index == 4:
            await high_jump("HookLanding" if index == 1 else "Roof0")
    for row in [[1,"West",0,"East"],[2,"West",1,"Copper"],[3,"West",1,"Glass"],[4,"West",1,"News"],
            [5,"Drain",0,"Drain"],[0,"Drain",5,"Drain"],[2,"Canal",5,"Canal"],[5,"Canal",2,"Canal"]]:
        await backtrack(row[0],row[1],row[2],row[3])
    await unload()
    await drain_audio()
    check(arrivals == 8 and (not live or rendered == 16), "incomplete route sweep")
    print("Street layout: %d px, %d targets, %d returns, %d rendered ends, %d failures" % [
        total_span,targets,arrivals,rendered,failures])
    quit(1 if failures else 0)
