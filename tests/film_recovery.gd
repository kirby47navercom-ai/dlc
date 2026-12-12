extends SceneTree
## Run at --fixed-fps 60. Sample the actual field sprites, not only their resource metadata.
const State := preload("res://growth/state.gd")
const Hero := preload("res://actors/detective.tscn")
const Owl := preload("res://actors/companion.tscn")
const Film = preload("res://growth/film/frames.tres")
var failures := 0
var hero
var owl
var profile := State.new()
var contacts := 0


func check(valid: bool, why: String) -> void:
    if not valid:
        printerr("FAIL ", why)
        failures += 1


func _initialize() -> void:
    run.call_deferred()


func _step() -> void:
    contacts += 1


func trace(running: bool, direction: float, stage: int) -> PackedInt32Array:
    hero.facing = direction
    hero.art.scale.x = absf(hero.art.scale.x) * direction
    hero.art.reset_motion()
    var samples := PackedInt32Array()
    var step: float = hero.art.run_step if running else hero.art.walk_step
    contacts = 0
    for tick in 400:
        hero.art.present(1.0 / 240.0, step / 100.0 * direction, true, 0, running, false, stage < 0)
        var frame: int = hero.clip.frame
        if stage < 0:
            check(hero.clip.animation == &"idle" and frame == 0, "fixed stolen pose")
        else:
            check(hero.clip.animation == (&"run" if running else &"walk"), "gait on first tick")
            if tick % 100 == 0:
                var sole := ((2 if running else 0) + ((tick / 100) % 2) * (9 if running else 12))
                check(frame == sole, "contact frame %d tick %d" % [frame,tick])
        samples.append(frame)
    check(contacts == (0 if stage < 0 else 4), "fixed physical steps")
    return samples


func inspect_stage(stage: int) -> void:
    hero.configure(profile)
    check(hero.film_stage() == stage, "stage %d" % stage)
    var footprint: Vector2 = hero.art.scale.abs()
    var widths := []
    for running in [false, true]:
        var frames := trace(running, 1, stage)
        check(frames == trace(running, -1, stage), "matching traces at stage %d" % stage)
        var unique := {}
        for frame in frames:
            unique[frame] = true
        widths.append(unique.size())
        check(hero.art.scale.abs() == footprint, "no shrink on wider poses")
    var expected: Array = [[1,1],[2,2],[8,2],[16,10],[16,10],[24,18]][stage + 1]
    check(widths == expected, "visible walk/run %s vs %s" % [widths,expected])
    var total := 0
    for sprite: AnimatedSprite2D in hero.art.get_children():
        for action in sprite.sprite_frames.get_animation_names():
            var n := sprite.sprite_frames.get_frame_count(action)
            var seen := {}
            for i in n:
                var frame: int = Film.sample(action, i, n, stage)
                check(frame >= 0 and frame < n, "texture index " + action)
                seen[frame] = true
            check(seen.size() == Film.cuts(action, stage, n), "unique poses " + action)
            total += seen.size()
    if stage == 4:
        check(total == 188, "all 17 detective actions")
    var count := 0
    owl._stage = stage
    for action in [&"flight",&"answer",&"turn"]:
        owl._start(action)
        var unique := {}
        for index in owl.drawings.get_frame_count(action):
            owl._cell = index
            owl._present()
            unique[owl.texture] = true
        count += unique.size()
    if stage == 4:
        check(count == 80, "all owl actions")
    if stage == 1:
        check(count == 20, "first 20 owl poses")
    print("Tier %d  walk/run %s  views %d / %d" % [stage, widths, total, count])


func progression() -> void:
    profile.earn(6,45)
    check(not profile.purchase("ANI_01"), "basic controls first")
    inspect_stage(-1)
    check(profile.purchase("MOV_BASE"), "controls")
    inspect_stage(0)
    check(profile.purchase("ANI_01") and profile.stamps == 0, "exact first budget")
    check(not profile.purchase("ANI_02"), "level cap")
    inspect_stage(1)
    profile.earn(100,700)
    check(profile.purchase("ANI_02"), "acceleration and turn")
    inspect_stage(2)
    check(profile.purchase("ANI_03") and profile.linked("ANI"), "full landing and synergy")
    inspect_stage(3)
    check(profile.purchase("ANI_05") and not profile.purchase("ANI_06"), "two-parent capstone")
    check(profile.sweep_distance() == 480 and profile.catch_seconds() == 3.5, "courier upgrade")
    inspect_stage(4)
    check(profile.purchase("ANI_04") and profile.purchase("ANI_06"), "backfill street side")
    check(profile.stamps == 75 and profile.people_restored(), "fixed price and actor poses")
    var old := State.new()
    old.stamps = 32
    old.xp = 180
    old.purchase("MOV_BASE")
    var data: Dictionary = JSON.parse_string(JSON.stringify(old.snapshot()))
    var restored := State.new()
    check(restored.restore(data) and restored.motion_stage() == 0, "new game resumes key poses")
    data.erase("prior_film")
    check(restored.restore(data) and restored.motion_stage() == 4 and not restored.has("ANI_01"), "legacy animation, no free prizes")
    check(restored.stamps == 29 and restored.xp == 180 and not restored.owl_moving(), "legacy pre-expression balance")
    check(old.restore(restored.snapshot()) and old.motion_stage() == 4, "legacy flag survives resave")
    data.prior_film = "yes"
    check(not old.restore(data), "invalid legacy marker")
    data.erase("prior_film")
    data.owned = []
    check(old.restore(data) and old.motion_stage() == -1 and not old.prior_film, "old bare save")
    data.owned = ["MOV_BASE","GFX_03","ACH_100"]
    check(old.restore(data) and old.has("ACH_100") and old.owl_moving() and old.people_restored(), "legacy visual and medal")


func cases_and_jobs() -> void:
    var state := State.new()
    state.earn(10,129)
    state.owned.ACH_CASE1 = true
    check(not state.case_ready(0) and state.claim_case(0) == "", "no premature start")
    state.xp = 130
    check(state.case_ready(0) and state.claim_case(1) == "", "order and level gate")
    for i in 3:
        state.xp = state.levels[state.CATALOG.breach_level[i]-1]
        var before := state.stamps
        var xp := state.xp
        check(state.case_ready(i), "reachable %d" % i)
        check(not state.claim_case(i).is_empty() and state.claim_case(i).is_empty(), "once per file")
        check(state.stamps == before + 8 + i*2 and state.xp == xp + 65 + i*20, "case pays once %d" % i)
    state.owned.SYS_INTER = true
    check(state.commission() == PackedStringArray(["patrol","inspect"]), "first order")
    state.reward("patrol")
    state.reward("patrol")
    check(state.runs.seals == 1, "no duplicate seal")
    var other := State.new()
    check(other.restore(JSON.parse_string(JSON.stringify(state.snapshot()))) and other.runs.seals == 1, "one seal persists")
    var notice := other.reward("inspect")
    check("의뢰 완료" in notice and other.runs.seals == 0 and other.runs.commission_cd == 60, "second job pays")
    other.reward("mail")
    check(other.runs.seals == 0, "cooldown cannot bank progress")
    other.tick(60.0)
    other.reward("mail")
    check(other.runs.seals == 1, "new assignment")
    var invalid := other.snapshot().duplicate(true)
    invalid.runs.seals = 3
    check(not state.restore(invalid), "forged seal mask")
    var tuned := State.new()
    tuned.owned.ANI_03 = true
    tuned.owned.ANI_06 = true
    tuned.reward("patrol",0,false,1,true)
    check(tuned.xp == 19 and tuned.stamps == 3, "precision and proof ring")
    tuned.owned.ACH_COUNTER1 = true
    tuned.owned.ACH_COUNTER2 = true
    for i in 5:
        tuned.reward("patrol")
    check(tuned.xp == 109 and tuned.stamps == 22, "patrol cycle and extra experience")
    tuned.reward("patrol",0,false,1,false,true)
    check(tuned.runs.red == 0, "emergency does not mint red scraps")
    tuned = State.new()
    tuned.owned.ACH_CASE1 = true
    for item in tuned.upgrades.slice(0,8):
        tuned.owned[item.id] = true
    check(tuned.case_ready(0) and tuned.resonance() == 0, "count gate independent of XP")
    tuned.owned.clear()
    for branch in ["MOV","UI","SYS","ECO","GFX","ANI"]:
        for item in tuned.upgrades:
            if item.id.begins_with(branch) and tuned.count_branch(branch) < 4:
                tuned.owned[item.id] = true
        if branch == "SYS":
            check(tuned.resonance() == 1, "three developed branches")
    check(tuned.resonance() == 2 and is_equal_approx(tuned.sweep_time(1),31.5), "five branches accelerate recovery")
    for item in tuned.upgrades:
        tuned.owned[item.id] = true
    check(tuned.resonance() == 3, "33 restored")


func run() -> void:
    hero = Hero.instantiate()
    owl = Owl.instantiate()
    root.add_child(hero)
    root.add_child(owl)
    hero.set_physics_process(false)
    hero.stepped.connect(_step)
    progression()
    cases_and_jobs()
    print("Film, cases and commissions: %d failures" % failures)
    quit(int(failures > 0))
