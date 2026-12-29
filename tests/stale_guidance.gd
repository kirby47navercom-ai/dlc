extends "res://tests/automation.gd"
## 이미 아는 것을 새로 발견하지 않고, 잠긴 철문을 다음 목표로 말하지 않는지 확인한다.
const Book := preload("res://case/investigation.gd")
var number := 0


func line() -> String:
    return game.hud.get_node("Screen/Notice/Line").text if game.hud.notice.visible else ""


func street(stage: int, evidence: int, tools: Array, facts: Array) -> void:
    number += 1
    file = "user://stale_guidance_%d_%d.json" % [OS.get_process_id(), number]
    var save := Book.new()
    save.save_path = file
    save.growth.earn(20, 150)
    save.growth.unlock_old(tools)
    for fact in facts:
        save.growth.research.prove(fact)
    save.stage = stage
    save.evidence = evidence
    save.growth.runs.desk_used = true
    check(save.save_at(100), "prepare the alley")
    save.free()
    spawn()
    await frames(6)
    await tap()
    await frames(4)


func close() -> void:
    game.queue_free()
    await frames(4)
    preload("res://case/save_slot.gd").clear(file)


func climb() -> void:
    actor.global_position = game.world.sight.global_position + Vector2(0, -30)
    await frames(40)


func play() -> void:
    var advice: String
    # The hint about the eaves belongs to the eaves.
    await street(2, 3, ["MOV_BASE"], [])
    advice = tr(game.text.sight.get_slice("|",1))
    await climb()
    check(line().ends_with(advice), "Otto suggests crouching on the awning")
    actor.global_position = Vector2(alley_x("Crate") - 220, game.world.sight.global_position.y - 30)
    for i in 90:
        if not line().ends_with(advice): break
        await frames(1)
    check(actor.is_on_floor() and not line().ends_with(advice), "the hint leaves with Nora")
    await climb()
    check(line().ends_with(advice), "the hint returns on the next climb")
    await close()

    # A magnet already proved in the notebook is not discovered again.
    await street(2, 3, ["MOV_BASE"], ["hat"])
    await climb()
    check(not line().ends_with(advice), "no hint about a known magnet")
    key(KEY_S, true)
    var heard := false
    for i in 120:
        await frames(1)
        heard = heard or line().ends_with(tr(game.text.discovery.get_slice("|",1)))
    key(KEY_S, false)
    check(not heard, "no second discovery")
    await close()

    # An early lens is tried at the gate only once the gate can open.
    await street(3, 15, ["MOV_BASE","UI_LENS","UI_RING","SYS_PRESS","GFX_01","GFX_02"], ["strap"])
    book.growth.runs.try_GFX_02 = 1
    game.growth._trial_due = true
    game.growth._suggest_trial()
    var gate: String = book.growth.entry("GFX_02").trial_text
    check(not gate.is_empty() and not tr(gate) in game._hint() and not gate in game._hint(), "a locked gate is not the next goal")
    await close()
    await drain_audio()
    print("Stale guidance · eaves, known magnet, locked gate · %d failures" % failures)
    quit(int(failures>0))
