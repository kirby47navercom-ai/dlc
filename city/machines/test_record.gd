extends SceneTree
## godot --headless --script res://city/machines/test_record.gd

const Record := preload("res://city/record.gd")
var failures := 0


func _expect(ok: bool, condition: String) -> void:
    if not ok:
        printerr("FAIL ", condition)
        failures += 1


func _legacy(restored: Record, level: int) -> void:
    var flags := {}
    for district in range(1, level):
        for key in Record.REWARDS:
            flags["%d:%s" % [district, key]] = true
    var file := FileAccess.open(restored.save_path, FileAccess.WRITE)
    file.store_string(JSON.stringify({"version": 1, "zone": level - 1, "level": level, "flags": flags}))
    file.close()
    _expect(restored.restore() and restored.level == level, "v1 import %d" % level)
    _expect(restored.growth.research.closed(level-1), "v1 keeps every completed case")
    _expect(restored.growth.has("SYS_ECHO") and restored.growth.has("SYS_OWL") == (level == 7), "v1 systems")
    _expect(restored.stamps() == 2 * (level + 3) and restored.xp() == 100 * level + 15 * (level + 3), "v1 balance")


func _initialize() -> void:
    var record := Record.new()
    var restored := Record.new()
    record.save_path = "user://city_test_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
    restored.save_path = record.save_path
    _expect(not record.restore() and record.xp() == 160 and record.stamps() == 8, "completed first case")
    for event in ["0:npc", "0:a", "0:b", "0:won"]:
        _expect(record.has(event) and not record.mark(event), "prior case " + event)
    record.mark("0:talk")
    _expect(record.count_rare() == 0 and record.stamps() == 8, "unrelated events")
    _expect(record.mark("0:delivery") and not record.mark("0:delivery"), "one reward only")
    _expect(record.stamps() == 11 and record.xp() == 175, "postal bonus")
    for tag in Record.RARE:
        record.mark(tag)
    _expect(record.count_rare() == 15 and record.stamps() == 25 and record.xp() == 320, "collection")
    _expect(not record.repair(), "collection cannot skip case")
    for district in range(1, 7):
        record.zone = district
        record.mark("%d:won" % district)
        _expect(not record.can_repair(), "missing evidence")
        for event in ["a", "npc", "b"]:
            record.mark("%d:%s" % [district, event])
        _expect(record.stamps() == 25 + 12 * district + 2 * mini(district,3) and record.xp() == 320 + 115 * district, "case rewards")
        _expect(not record.can_repair(), "story flags cannot replace proof")
        record.growth.research.inherit_until(district+1)
        if district == 6:
            _expect(not record.repair(), "repair owl first")
            record.growth.can_fix_owl = true
            for slot in record.growth.upgrades:
                if slot.id not in ["SYS_THERM","SYS_ECHO","SYS_REVERT","SYS_OWL"]:
                    record.growth.unlock_old([slot.id])
            for node in ["SYS_THERM", "SYS_ECHO", "SYS_REVERT", "SYS_OWL"]:
                _expect(record.growth.purchase(node), "buy " + node)
        var balance := record.stamps()
        _expect(record.can_repair() and record.repair() and not record.repair(), "one chapter")
        _expect(record.level == district + 1 and record.stamps() == balance, "chapter does not consume stamps")
        record.save_game()
        _expect(restored.restore() and restored.flags == record.flags, "v2 roundtrip")
        _expect(restored.level == record.level and restored.zone == district, "position")
        _expect(restored.stamps() == balance and restored.growth.rare == 15, "restore economy")
    record.zone = 0
    record.save_game()
    _expect(restored.restore() and restored.zone == 0 and restored.level == 7, "postal revisit")
    _expect(not record.repair() and record.xp() == 1025, "endgame")
    _legacy(restored, 4)
    _legacy(restored, 7)
    _expect(Record.Slot.clear(record.save_path), "no fallback for invalid fixtures")
    for broken in [
        "{",
        "{}",
        '{"version":1,"zone":1,"level":7,"flags":{}}',
        '{"version":1,"zone":-1,"level":1,"flags":{}}',
        '{"version":1,"zone":1,"level":1.5,"flags":{}}',
        '{"version":1,"zone":1,"level":1,"flags":{"1:a":123}}',
        '{"version":2,"zone":1,"level":1,"flags":{},"growth":{}}'
    ]:
        var file := FileAccess.open(record.save_path, FileAccess.WRITE)
        file.store_string(broken)
        file.close()
        _expect(not restored.restore() and restored.level == 1 and restored.zone == 1
            and restored.flags.is_empty(), "bad save")
        if not restored.invalid_path.is_empty():
            DirAccess.remove_absolute(restored.invalid_path)
    _expect(Record.Slot.clear(record.save_path), "clear test save")
    record.free()
    restored.free()
    print("City save tests: %d failures" % failures)
    quit(1 if failures else 0)
