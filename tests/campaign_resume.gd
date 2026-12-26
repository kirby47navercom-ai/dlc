extends "res://tests/campaign_continuity.gd"
## 입증 직후와 사건 보고 직후에 실제 이어하기를 거쳐 다음 추리까지 진행한다.
var resumes := 0


func _evidence() -> Dictionary:
    var data: Dictionary = city.state.research.snapshot()
    # 입구에서 다시 시작하면 첫 몇 걸음만큼 이동 거리가 달라질 수 있다.
    data.erase("distance")
    return JSON.parse_string(JSON.stringify(data))


func _continue_at(label: String) -> void:
    var where := Vector2i(city.zone, city.record.level)
    var wallet := Vector2i(city.state.stamps, city.state.xp)
    var equipment_before: Dictionary = city.state.owned.duplicate()
    var evidence := _evidence()
    await reload_city()
    check(not city.record.save_blocked and not city.record.restored_from_backup, label + " primary")
    check(city.mode == city.Mode.FIELD and city.hero.can_move, label + " controls")
    check(where == Vector2i(city.zone, city.record.level), label + " chapter")
    check(wallet == Vector2i(city.state.stamps, city.state.xp), label + " balance")
    check(equipment_before == city.state.owned, label + " upgrades")
    check(evidence == _evidence(), label + " investigation")
    resumes += 1
    print("Continue ", resumes, " after ", label, " · ", city.state.research.facts.size(), " proofs")


func resume_question(id: String) -> void:
    await _continue_at("second question " + id)
    check(not city.state.research.proved(id) and city.state.research.work[id].get("follow_up",false),
        "resume before the second answer, without paying early")


func collect_proof(id: String, held := false) -> void:
    await super.collect_proof(id,held)
    if id in ["pause", "cups", "punch", "boots", "consent"]:
        await _continue_at(id)
    if id == "boots":
        # 입구에서 이어 할 때는 도트 다리를 다시 켜야 수문 위로 올라갈 수 있다.
        if not city.pixel:
            await inspect("switch0")
        check(city.pixel, "canal switch remains usable")
        await climb_sluice()


func report(zone: int) -> void:
    await super.report(zone)
    await _continue_at("district " + str(zone))


func districts() -> void:
    await super.districts()
    check(resumes == 11, "one open question, five investigations and five reports")
    print("PASS eleven mid-story resumes and both ending reloads")
