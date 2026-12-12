extends SceneTree
## godot --headless --script res://city/machines/test_record.gd

const Record := preload("res://city/record.gd")
var failures := 0


func _expect(ok: bool, condition: String) -> void:
    if not ok:
        push_error(condition)
        failures += 1


func _initialize() -> void:
    var record := Record.new()
    var restored := Record.new()
    record.save_path = "user://city_test_%d.json" % OS.get_process_id()
    restored.save_path = record.save_path
    _expect(not record.restore() and record.xp() == 100 and record.stamps() == 0, "fresh")
    for event in ["0:npc", "0:a", "0:b", "0:won"]:
        _expect(record.has(event) and not record.mark(event), "prior case " + event)
    record.mark("0:talk")
    _expect(record.count_rare() == 0 and record.stamps() == 0, "unrelated events")
    _expect(record.mark("0:delivery") and not record.mark("0:delivery"), "one reward only")
    _expect(record.stamps() == 3 and record.xp() == 100, "postal bonus")
    for tag in Record.RARE:
        record.mark(tag)
    _expect(record.count_rare() == 15 and record.stamps() == 17, "complete collection")
    _expect(not record.repair(), "collection cannot skip case")
    for district in range(1, 7):
        record.zone = district
        record.mark("%d:won" % district)
        _expect(not record.can_repair(), "missing evidence")
        for event in ["a", "npc", "b"]:
            record.mark("%d:%s" % [district, event])
        _expect(record.stamps() == 27 and record.xp() == (district + 1) * 100, "case rewards")
        _expect(record.can_repair() and record.repair() and not record.repair(), "one upgrade")
        _expect(record.level == district + 1 and record.stamps() == 17, "upgrade cost")
        record.save_game()
        _expect(restored.restore() and restored.flags == record.flags, "save roundtrip")
        _expect(restored.level == record.level and restored.zone == district, "position")
    record.zone = 0
    record.save_game()
    _expect(restored.restore() and restored.zone == 0 and restored.level == 7, "postal revisit")
    _expect(not record.repair() and record.xp() == 700, "endgame")
    for broken in [
        "{",
        "{}",
        '{"version":1,"zone":1,"level":7,"flags":{}}',
        '{"version":1,"zone":-1,"level":1,"flags":{}}',
        '{"version":1,"zone":1,"level":1.5,"flags":{}}',
        '{"version":1,"zone":1,"level":1,"flags":{"1:a":123}}'
    ]:
        var file := FileAccess.open(record.save_path, FileAccess.WRITE)
        file.store_string(broken)
        file.close()
        _expect(not restored.restore() and restored.level == 1 and restored.zone == 1
            and restored.flags.is_empty(), "bad save")
    DirAccess.remove_absolute(record.save_path)
    record.free()
    restored.free()
    print("City save tests: %d failures" % failures)
    quit(1 if failures else 0)
