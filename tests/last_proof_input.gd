extends RefCounted
## 입력으로만 마지막 세 컷을 닫는다. 첫 우표부터 걷는 두 경로와 우편물 검사에서 공유한다.
const STEPS := [
    [KEY_W, KEY_W, KEY_L, KEY_E],
    [KEY_W, KEY_W, KEY_W, KEY_W, KEY_L, KEY_D, KEY_D, KEY_W, KEY_W, KEY_E],
    [KEY_W, KEY_D, KEY_W, KEY_D, KEY_W, KEY_D, KEY_L, KEY_W, KEY_W, KEY_W, KEY_W, KEY_E],
]


static func wind(test: SceneTree, city: Node) -> void:
    if not city.record.has("lens:wind0"):
        return
    for i in 3:
        if city.record.has("lens:wind%d" % (i+1)):
            continue
        test.check(city.mode==city.Mode.WINDING and city.winding.turns==i,"turn %d" % (i+1))
        await test.tap()
        for frame in 220:
            if city.record.has("lens:wind%d" % (i+1)):
                break
            await test.physics_frame
    test.check(city.mode==city.Mode.TALK and city.record.has("lens:wind3"),"wake before the negatives")


static func run(test: SceneTree, city: Node) -> void:
    await wind(test,city)
    var shot: Node = city.get_node("LastProof")
    test.check(city.mode == city.Mode.TALK and city.hud._spoken == shot.introduction.get_slice("|",1),"Last plate in the taped lens")
    await test.tap()
    var before := Vector2i(city.state.stamps,city.state.xp)
    for i in STEPS.size():
        test.check(city.mode == city.Mode.NEGATIVE and shot.visible and shot.book.sheet == i,"View memory "+str(i))
        for code in STEPS[i]:
            await test.tap(code)
        test.check(shot.book.found and city.record.has("lens:seen%d"%i),"Print memory "+str(i))
        await test.tap()
        test.check(shot.get_node("Screen").get_child_count() == int(i < 2), "Only the live picture")
        test.check(city.record.has("lens:read%d"%i),"Acknowledged")
    test.check(city.mode==city.Mode.TALK and not shot.visible and not shot.plate and city.hud._scene==&"repair","Film returns to reunion")
    test.check(Vector2i(city.state.stamps,city.state.xp)==before,"Same delivery, no second charge")
