extends "res://tests/scene_soak.gd"
## Run a longer circuit with --script res://tests/reel_soak.gd -- --loops=10.
## The first circuit warms up the renderer. Each remaining one loads all nine sheets.
const Book = preload("res://reconstruction/log.gd")
var primed := 0
var screenings := 0
var complete := 0


func visit(zone: int, turn: int) -> void:
    await super.visit(zone, turn)
    if failures: return
    var cinema = city.reconstruction
    var lens = city.survey
    var camera: Camera2D = city.hero.get_node("Follow")
    var origin: Vector2 = city.hero.position
    var edge := camera.limit_right
    for i in Book.PAGES.size():
        if Book.DISTRICTS[i] != zone: continue
        var id: String = Book.PAGES[i]
        var finish := (turn + i) % Book.PAGES.size() == 0
        var progress: Dictionary = city.state.research.snapshot()
        phase = "read record"
        var page: Resource = cinema.Kit.file(i)
        var dossier = city.growth.dossier
        dossier.open(id)
        await frames(30)
        if cinema.loader.prepared(page.street) and cinema.loader.prepared(page.film):
            primed += 1
        phase = "open film"
        await tap(KEY_L)
        check(cinema.active and cinema.replaying and cinema.still.visible == (id != "boots"), "replay " + id)
        if failures: return
        var former_room: WeakRef = weakref(cinema.room)
        var art: Sprite2D = cinema.room.exchange if id == "boots" else cinema.still.get_node("Art")
        check(art.visible and art.texture != null and art.frame == 0, id + " first frame")
        await frames(2)
        phase = "film"
        if finish:
            if id == "boots":
                for n in 10:
                    if city.hud._line_number == 5: break
                    await tap()
            await frames(204)
            check(art.frame == (79 if id == "boots" else 35) and not cinema.still.is_processing(), id + " final frame")
            await settle()
            complete += 1
        else:
            await frames(3 + (turn + i) % 4 * 15)
            await tap(KEY_ESCAPE)
        check(dossier.visible and dossier.view == dossier.View.INDEX, id + " saved index")
        await tap(KEY_N)
        await frames(6)
        check(not cinema.loader.prepared(page.street) and not cinema.loader.prepared(page.film),
                id + " no retained preview")
        check(not cinema.active and not cinema.replaying and not cinema.still.is_processing(),
                id + " no live screening")
        check(not former_room.get_ref() and not cinema.room and (not is_instance_valid(art) or not art.texture)
                and city.hero.art.visible,
                id + " release room and spritesheet")
        check(camera.limit_right == edge and city.hero.position.distance_to(origin) < 2.0,
                id + " back on the street")
        phase = "survey"
        await tap(KEY_L)
        check(lens.active and lens.opened.size() == 5, id + " restored senses")
        for k in 5:
            await tap(KEY_TAB)
        await tap(KEY_ESCAPE)
        await frames(20)
        check(not lens.active and not lens.veil.visible and camera.offset.is_zero_approx(),
                id + " field restored")
        check(city.hero.can_move and city.mode == city.Mode.FIELD, id + " controls returned")
        check(progress == city.state.research.snapshot(), id + " unaltered notebook")
        check(funds == Vector2i(city.state.stamps, city.state.xp), id + " no secondary reward")
        screenings += 1
    if zone == 6:
        check(screenings == (turn + 1) * Book.PAGES.size() and complete == turn + 1,
                "one full projection and eight interruptions per circuit")
        print("Archive screens ", screenings, " full ", complete,
                " interruptions ", screenings - complete, " ready before L ", primed)
