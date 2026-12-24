extends RefCounted
## 공유 입력 경로. 발판과 촬영 좌표는 게임에서 읽으며 캐릭터 위치를 쓰지 않는다.
var host: SceneTree
var game
var hero: CharacterBody2D
var visited := 0
var lowest_headroom := 9999.0


func bind(controller,scene) -> void:
    host=controller
    game=scene
    hero=scene.hero


func check(ok: bool, label: String) -> void:
    host.check(ok,label)


func key(code: Key,down: bool) -> void:
    host.key(code,down)


func tap(code: Key) -> void:
    await host.tap(code)


func pause(n: int) -> void:
    for i in n:
        await host.physics_frame


func capture(label: String) -> void:
    if host.has_method(&"capture"):
        await host.capture(label)


func walk_to(x: float) -> void:
    if absf(hero.position.x-x)<9:
        return
    var direction := KEY_D if x>hero.position.x else KEY_A
    var dx := signf(x-hero.position.x)
    key(direction,true)
    if absf(x-hero.position.x)>450:
        key(KEY_SHIFT,true)
    for i in 1350:
        if i>2 and not Input.is_key_pressed(direction) and not Input.is_physical_key_pressed(direction):
            if not Input.is_action_pressed("left" if direction == KEY_A else "right"):
                print("Restoring held key after focus change at ",hero.position)
                key(direction,true)
        if (x-hero.position.x)*dx<9:
            break
        await host.physics_frame
    key(KEY_SHIFT,false)
    key(direction,false)
    await pause(3)
    check(absf(hero.position.x-x)<17,"walk to %.0f" % x)


func leap_to(target: Node2D, air := false, jet := false, glide := false, owl := false) -> void:
    var pos := target.global_position
    var label := String(target.name)
    for i in 18:
        if hero._landing<=0.0:
            break
        await host.physics_frame
    key(KEY_S,true)
    await pause(24)
    var move := signf(pos.x-hero.position.x)
    var side := KEY_A if move<0 else KEY_D
    var start := hero.position
    var shift := absf(pos.x-hero.position.x)>614
    key(KEY_SPACE,true)
    await host.physics_frame
    key(KEY_S,false)
    key(KEY_SPACE,false)
    if shift:
        key(KEY_SHIFT,true)
    var stage := 0
    var held := false
    var action := 0
    var flipped := false
    for i in 740:
        if i<2 and hero.is_on_floor():
            await host.physics_frame
            continue
        var dx := (pos.x-hero.position.x)*move
        if (dx>12) != held:
            held = not held
            key(side,held)
        if shift and dx < 240:
            key(KEY_SHIFT,false)
            shift = false
        var y := hero.get_global_transform_with_canvas().origin.y
        lowest_headroom = minf(lowest_headroom,y)
        action = maxi(0,action-1)
        if action == 1:
            if stage == 1 and not glide:
                key(KEY_SPACE,false)
            if stage == 2:
                key(KEY_SHIFT,false)
                key(KEY_W,false)
            if stage == 3:
                key(KEY_F,false)
                key(KEY_W,false)
        if air and i>3 and stage==0 and hero.velocity.y>=-48:
            key(KEY_SPACE,true)
            stage = 1
            action = 4
        elif jet and action==0 and stage==1 and hero.velocity.y>=-46:
            key(KEY_W,true)
            key(KEY_SHIFT,true)
            stage = 2
            action = 4
        elif owl and action==0 and stage==2 and hero.velocity.y>=-46:
            key(KEY_W,true)
            key(KEY_F,true)
            stage = 3
            action = 4
        if "layer" in target and target.layer!=0 and not flipped and not target.available and not hero.is_on_floor() and i>3:
            key(KEY_T,true)
            key(KEY_T,false)
            flipped = true
        if i==22 and label in ["Mirror","Manuscript"]:
            await capture(label+"_jump")
        if i==129 and label in ["Mirror","Manuscript","Finial"]:
            await capture(label+"_air")
        await host.physics_frame
        if hero.is_on_floor():
            break
    for k in [KEY_SHIFT,KEY_SPACE,KEY_W,KEY_F,side]:
        key(k,false)
    await pause(3)
    if hero.is_on_floor() and absf(pos.y-hero.position.y)<1.5 and absf(pos.x-hero.position.x)<300:
        await walk_to(pos.x)
    check(hero.is_on_floor() and absf(pos.y-hero.position.y)<1.5 and absf(pos.x-hero.position.x)<172,
            "leap %s from %s to %s stage %d" % [label,start,pos,stage])


func jump(id: String, air := false, jet := false, glide := false, owl := false) -> void:
    await leap_to(game.roofs.get_node("Decks/"+id),air,jet,glide,owl)


func current(id: String) -> void:
    var vent: Node2D = game.roofs.get_node("Steam/Stack")
    var pos: Vector2 = game.roofs.get_node("Decks/"+id).global_position
    await walk_to(vent.position.x)
    key(KEY_W,true)
    for i in 181:
        if i == 38 and id == "Chimney":
            await capture("updraft")
        if hero.position.y < pos.y-22:
            break
        await host.physics_frame
    check(hero.position.y<pos.y,"steam height "+id)
    key(KEY_W,false)
    var side := KEY_D if pos.x>hero.position.x else KEY_A
    var sign_x := signf(pos.x-hero.position.x)
    key(side,true)
    for i in 90:
        if hero.is_on_floor():
            break
        if (pos.x-hero.position.x)*sign_x<8.0:
            key(side,false)
        await host.physics_frame
    key(side,false)
    check(hero.is_on_floor() and absf(hero.position.y-pos.y)<1.5,"steam arrival "+id)
    await walk_to(pos.x)


func wire(id: String) -> void:
    var target: Node2D = game.roofs.get_node("Decks/"+id)
    await walk_to(target.position.x)
    await tap(KEY_F)
    await pause(45)
    check(absf(hero.position.y-target.position.y)<2 and hero.is_on_floor(),"wire to "+id)


func pick(id: String) -> void:
    var clipping: Node = game.roofs.nearby(hero)
    check(clipping and clipping.id==id,"near "+id)
    if not clipping:
        return
    var page: Resource = game.growth.dossier.registry.FILES.page(id)
    check(page and clipping.description == page.exhibit,"field and notebook must give the same observation "+id)
    await pause(7)
    if id in ["time","cart","wall","punch","diary","spare"]:
        await capture(id)
    await tap(KEY_E)
    check(game.state.research.records.has(id) and not game.state.research.proved(id),"record "+id)
    for i in 24:
        if game.mode == game.Mode.FIELD:
            break
        await tap(KEY_E)
    check(game.mode == game.Mode.FIELD,"finish "+id)
    visited += 1
    print("Reached rooftop ",id, " ", hero.position)
