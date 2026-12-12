extends SceneTree
## 실제 캐릭터의 물리 입력만 사용한다. 이름이 같은 기능을 우표만으로 살 수는 없다.
const State = preload("res://growth/state.gd")
const Actor = preload("res://actors/detective.tscn")
const Column = preload("res://city/streets/upper/Current.tscn")
const KEYS := ["jump","crouch","sprint","up","right","left"]
var hero
var state := State.new()
var errors := 0
var jumps := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, label: String) -> void:
    if not ok:
        errors += 1
        printerr("FAIL ",label," pos=",hero.position," velocity=",hero.velocity)


func wait_frames(n: int) -> void:
    for i in n:
        await physics_frame


func start() -> void:
    for key in KEYS:
        Input.action_release(key)
    if hero:
        hero.free()
    hero = Actor.instantiate()
    root.add_child(hero)
    hero.configure(state)
    hero.jumped.connect(func(): jumps += 1)
    jumps = 0
    await wait_frames(6)
    check(hero.is_on_floor(),"test floor")


func arc(charge: bool, step: bool) -> float:
    await start()
    if charge:
        Input.action_press("crouch")
        await wait_frames(25)
        if state.research.proved("weight"):
            check(hero.clip.animation==&"spring","charged pose")
    Input.action_press("jump")
    await wait_frames(2)
    Input.action_release("jump")
    Input.action_release("crouch")
    for i in 60:
        if hero.velocity.y >= -40:
            break
        await physics_frame
    if step:
        Input.action_press("jump")
        await wait_frames(2)
        Input.action_release("jump")
        if state.research.proved("rails"):
            check(hero.clip.animation==&"airstep","second kick pose")
        for i in 60:
            if hero.velocity.y >= -40:
                break
            await physics_frame
    return -hero.position.y


func run() -> void:
    var floor_body := StaticBody2D.new()
    var ground := CollisionShape2D.new()
    ground.shape = WorldBoundaryShape2D.new()
    floor_body.add_child(ground)
    root.add_child(floor_body)
    var column := Column.instantiate()
    root.add_child(column)
    column.enable(true)
    state.stamps = 9999
    state.xp = 9999
    check(await arc(true,true) < 1,"stripped even with savings")
    state.unlock_old(["MOV_BASE","MOV_DASH"])
    var base := await arc(true,true)
    check(base > 230 and base < 250 and jumps == 1,"before the proofs")
    Input.action_press("up")
    await wait_frames(50)
    check(hero.is_on_floor(),"before heat transfer")
    state.research.prove("weight")
    var high := await arc(true,false)
    check(high > 450 and high < 470 and jumps == 1,"charged arc")
    state.research.prove("rails")
    var twice := await arc(true,true)
    check(twice > 650 and twice < 690 and jumps == 2,"one extra step")
    hero.can_move = false
    await wait_frames(2)
    hero.can_move = true
    Input.action_press("jump")
    await wait_frames(5)
    check(jumps == 2 and hero.velocity.y>0,"menu cannot refresh the step")
    Input.action_release("jump")
    state.research.prove("trail")
    Input.action_press("crouch")
    await wait_frames(3)
    check(hero.velocity.y>1400 and hero.clip.animation==&"plunge","plunge")
    await wait_frames(40)
    check(hero.is_on_floor() and not hero.traversal.stepped,"refill on landing")
    state.research.prove("cool")
    await start()
    Input.action_press("up")
    await wait_frames(54)
    check(hero.clip.animation==&"rise" and hero.traversal.riding and hero.position.y < -690,"riding warm steam")
    await wait_frames(35)
    check(hero.position.y < -875 and not hero.traversal.riding,"release above the stack")
    column.enable(false)
    state.research.prove("glass")
    for side in [-1,1]:
        await start()
        var direction := "left" if side < 0 else "right"
        Input.action_press("jump")
        Input.action_press(direction)
        await wait_frames(98)
        check(hero.clip.animation==&"sail" and hero.traversal.floating and hero.velocity.y < 125 and side*hero.position.x>670,"glide both ways")
        Input.action_release("jump")
        await wait_frames(28)
        check(hero.is_on_floor(),"landing after glide")
    state.research.prove("roller")
    for side in [-1,0,1]:
        await arc(false,false)
        var x: float = hero.position.x
        if side != 0:
            Input.action_press("left" if side < 0 else "right")
        Input.action_press("up")
        Input.action_press("sprint")
        await wait_frames(12)
        check(hero.traversal.aimed and hero.position.y < -407 and (side==0 or side*(hero.position.x-x)>160),"directional air jet")
        Input.action_release("sprint")
        await wait_frames(26)
        Input.action_press("sprint")
        await wait_frames(2)
        check(hero.velocity.y > -370, "no infinite air jet")
    for key in KEYS:
        Input.action_release(key)
    var saved = JSON.parse_string(JSON.stringify(state.snapshot()))
    var copy := State.new()
    check(copy.restore(saved) and copy.research.proved("roller") and not copy.research.proved("spare"),"save proof flags")
    saved.research.facts.append("unknown")
    check(not copy.restore(saved) and copy.research.proved("glass"),"bad proof cannot replace a good record")
    saved.erase("research")
    check(copy.restore(saved) and not copy.research.proved("glass"),"legacy profile")
    print("Traversal arcs %.0f / %.0f / %.0f px, plunge, steam, glide, jets and save. %d failures" % [base,high,twice,errors])
    quit(int(errors>0))
