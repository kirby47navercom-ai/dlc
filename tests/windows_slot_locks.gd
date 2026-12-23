extends SceneTree
## Windows file handles for the tested paths are held by windows_slot_locks.ps1.
const Slot := preload("res://case/save_slot.gd")
const Journal := preload("res://case/journal.gd")
const Preferences := preload("res://interface/front/preferences.gd")
const LOCKS := ["primary", "backup", "temporary", "backup_stage", "primary_read", "backup_read",
    "primary_shared", "backup_shared", "primary_readonly", "backup_readonly"]

var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        printerr("FAIL ", label)


## Repeat with the same Windows locks through the deferred street write and
## both directions of the paired save. Only one destination is locked.
func check_checkpoint(kind: String, path: String, label: String, target: Dictionary, locked: bool) -> void:
    if kind in ["auto", "quick"]:
        var pending := Slot.Pending.new()
        pending.start(Slot.new(), path, target, Journal._decode, Slot.Rotation.new(), null, kind == "quick")
        check(pending.finish() == (not locked), label + " queued checkpoint")
        if not locked:
            check(Slot.inspect(path, Journal._decode).state == target, label + " queued contents")
    if kind not in ["auto", "manual_01"]:
        return
    for queued in [true, false]:
        var route := label + (" worker" if queued else " sync")
        check_pair(kind, path, route, target, locked, queued)


func check_pair(kind: String, path: String, label: String, target: Dictionary, locked: bool, queued: bool) -> void:
    var other := path + ".other"
    var automatic := path if kind == "auto" else other
    var manual := Slot.ManualSave.new(other if kind == "auto" else path, Slot.Rotation.new())
    var saved: bool
    if queued:
        var pair := Slot.Pending.new()
        pair.start(Slot.new(), automatic, target, Journal._decode, Slot.Rotation.new(), manual)
        saved = pair.finish()
    else:
        saved = Slot.new().save(automatic, target, Journal._decode, false, Slot.Rotation.new(), manual)
    # A failed autosave must not touch the manual destination. A failed
    # manual copy must still leave the new, readable autosave in place.
    var expected := not locked or kind == "manual_01"
    check(saved == expected and manual.written == (not locked), label + " paired result")
    if not locked:
        check(Slot.inspect(path, Journal._decode).state == target, label + " retried contents")
    var copy := Slot.inspect(other, Journal._decode)
    check(copy.state == target if expected else copy.status == Slot.Status.EMPTY, label + " companion file")
    check(Slot.clear(other), label + " remove companion file")


func _initialize() -> void:
    var args := OS.get_cmdline_user_args()
    if args.size() != 2 or not args[1] in ["held", "retry", "erase"]:
        quit(2)
        return
    var dir := args[0]
    if not dir.get_file().begins_with("dlc-locks-") or not FileAccess.file_exists(dir.path_join("sandbox.marker")):
        quit(2)
        return
    var journal := Journal.new(dir)
    var prefs := Preferences.new()
    for kind in ["auto", "manual_01", "quick", "preferences"]:
        var settings: bool = kind == "preferences"
        var decoder: Callable = prefs._decode if settings else journal._decode
        var target: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(kind + "_target.json")))
        for condition in LOCKS:
            var path: String = dir.path_join(kind + "_" + condition + ".json")
            var label: String = kind + "/" + condition
            if args[1] == "erase":
                check(Slot.clear(path,true),label + " retry deletion")
                check(not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".bak"),
                        label + " removed both saves")
                continue
            var slot := Slot.new()
            var card := Slot.inspect(path, decoder)
            var locked := args[1] == "held"
            var unreadable: bool = locked and condition in ["primary", "backup"]
            check(card.status == (Slot.Status.BLOCKED if unreadable else Slot.Status.READY), label + " status")
            check(card.state.is_empty() == unreadable, label + " preview")
            check(slot.restore(path, decoder).is_empty() == unreadable, label + " load")
            check_checkpoint(kind, path, label, target, locked)
            check(slot.save(path, target, decoder) == (not locked), label + " save")
            if locked:
                check(not Slot.clear(path,true), label + " cannot partially erase a locked pair")
            else:
                var updated := slot.restore(path, decoder)
                check(not updated.is_empty(), label + " saved data")
                if not updated.is_empty():
                    if settings:
                        check(updated.options.music == target.options.music, label + " volume")
                    else:
                        check(updated.city.get("zone", -1) == target.city.zone, label + " saved district")
    prefs.free()
    print("Slot locks ", args[1], " · ", checks, " checks, ", failures, " failures")
    quit(int(failures > 0))
