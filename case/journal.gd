extends RefCounted
## The two halves of a run travel together. Browsing an old pair never changes
## either original. The first successful import commits one complete new file.
signal saved
signal failed

const Book := preload("res://case/investigation.gd")
const City := preload("res://city/record.gd")
const Slot := preload("res://case/save_slot.gd")
const Status := Slot.Status
const AUTO := 0
const COUNT := 6
const QUICK := COUNT + 1
const FORMAT := Slot.JOURNAL_FORMAT
const LEGACY := "postal_case_01.json"
const LAST_TIMESTAMP := 253402300799 # 9999-12-31 UTC

var folder: String
var current: Dictionary = {}:
    get:
        if _pending:
            finish_checkpoint()
        return current
var _pending: Slot.Pending
var _quick: Slot.Pending
var seconds := 0.0
var recovered := false
var _pending_first: Dictionary = {}
var _cards: Array[Slot.Preview] = []
var _rotations: Array[Slot.Rotation] = []


func _init(directory := "user://") -> void:
    folder = directory
    for index in QUICK + 1:
        _rotations.append(Slot.Rotation.new())
        _cards.append(Slot.Preview.new())


func path(index: int) -> String:
    if index == QUICK:
        return folder.path_join("quick.json")
    assert(index in range(COUNT + 1))
    return folder.path_join("auto.json" if index == AUTO else "manual_%02d.json" % index)


static func _whole(value: Variant) -> bool:
    return typeof(value) in [TYPE_FLOAT, TYPE_INT] and is_finite(value) and value >= 0 and value == int(value)


static func _decode(data: Dictionary, preview := false) -> Dictionary:
    if not Slot.supported(data) or not Slot.is_journal(data) or not _whole(data.get("time")) \
            or not _whole(data.get("seconds")) or not data.get("first") is Dictionary or not data.get("city") is Dictionary:
        return {}
    if data.time > LAST_TIMESTAMP:
        return {}
    if data.first.is_empty():
        if not data.city.is_empty() or not data.get("opening") is bool or not data.opening:
            return {}
        return _card(data, {}, {}) if preview else data
    var first := Book.decode_record(data.first, true)
    if first.is_empty():
        return {}
    var district: Dictionary = {}
    if not data.city.is_empty():
        if first.stage != Book.Stage.SOLVED:
            return {}
        district = City._decode(data.city)
        if district.is_empty():
            return {}
    return _card(data, first, district) if preview else data


func _make(first: Dictionary, city: Dictionary, elapsed: int, stamp: int) -> Dictionary:
    return {"format":FORMAT, "version":Slot.VERSION, "time":stamp, "seconds":elapsed,
        "first":first, "city":city, "opening":first.is_empty()}


func _legacy() -> Dictionary:
    var old := folder.path_join(LEGACY)
    var book := Book.new()
    var first := Slot.inspect(old, func(data: Dictionary) -> Dictionary:
        return data if not book._decode(data).is_empty() else {})
    var city := Slot.inspect(old + ".city", func(data: Dictionary) -> Dictionary:
        return data if not City._decode(data).is_empty() else {})
    book.free()
    if Status.BLOCKED in [first.status, city.status]:
        return {"status":Status.BLOCKED, "state":{}}
    if first.status == Status.EMPTY and city.status == Status.EMPTY:
        return first
    if first.state.is_empty():
        return {"status":Status.DAMAGED, "state":{}}
    # Old profiles may retain a stale city after restarting chapter one.
    if first.state.stage != Book.Stage.SOLVED:
        city = {"status":Status.EMPTY, "state":{}, "time":0}
    elif city.status == Status.DAMAGED:
        return {"status":Status.DAMAGED, "state":{}}
    var recovered_pair := Status.BACKUP in [first.status, city.status]
    var state := _make(first.state, city.state, 0, maxi(first.time, city.time))
    return {"status":Status.BACKUP if recovered_pair else Status.READY, "state":state, "legacy":true}


func _join_slot(index: int) -> void:
    if index == QUICK:
        finish_quick()
    if _pending and (index == AUTO or (_pending.manual and path(index) == _pending.manual.path)):
        finish_checkpoint()


func inspect(index: int, preview := false) -> Dictionary:
    _join_slot(index)
    # A preview can prove which raw bytes passed validation for a later
    # overwrite. No load, write or erase uses the card's displayed state.
    var entry := Slot.inspect(path(index), _decode.bind(preview), _cards[index] if preview else null,
            _rotations[index] if preview else null)
    if index == AUTO and entry.status == Status.EMPTY:
        entry = _legacy()
        if preview:
            entry.revision = {} if entry.status in [Status.EMPTY, Status.BLOCKED] else revision(AUTO)
        return entry
    if preview:
        _format_card(entry)
    return entry


func _format_card(entry: Dictionary) -> void:
    if not entry.state.is_empty():
        entry.summary = entry.state.summary
        entry.state = entry.state.data
        entry.summary.date = _local_date(entry.state)


## Check each pair again on opening the page, including the backups.
## Each worker owns one position at a time. The arrays never resize while
## reads run. Legacy data and local time formatting stay on the main thread.
func previews(automatic: Dictionary = {}) -> Array[Dictionary]:
    finish_checkpoint()
    finish_quick()
    var rows: Array[Dictionary] = []
    rows.resize(QUICK + 1)
    var batch := WorkerThreadPool.add_group_task(_read_row.bind(rows), QUICK, 4, false, "Read save cards")
    rows[AUTO] = automatic if not automatic.is_empty() else inspect(AUTO, true)
    WorkerThreadPool.wait_for_group_task_completion(batch)
    for index in range(1, rows.size()):
        _format_card(rows[index])
    return rows


func _read_row(offset: int, rows: Array[Dictionary]) -> void:
    var index := offset + 1
    rows[index] = Slot.inspect(path(index), _decode.bind(true), _cards[index], _rotations[index])


## A just-written manual save usually mirrors the autosave. Only share
## its private, validated preview when a new read finds identical bytes.
static func _share_preview(source: Slot.Preview, dest: Slot.Preview) -> void:
    if not dest.checked.is_empty():
        dest.version_checked = dest.checked.bytes
    dest.checked = source.checked


func inspect_manual_copy(index: int) -> Dictionary:
    finish_checkpoint()
    if index in range(1, COUNT + 1):
        _share_preview(_cards[AUTO], _cards[index])
    return inspect(index, true)


## The writer still owns both slots. Read the committed files, not the
## requested snapshot. Time zone formatting and all controls stay on the main thread.
static func _read_saved(index: int, automatic: String, destination: String, cards: Array, rotations: Array) -> Dictionary:
    var result := {AUTO: Slot.inspect(automatic, _decode.bind(true), cards[0], rotations[0])}
    _share_preview(cards[0], cards[1])
    result[index] = Slot.inspect(destination, _decode.bind(true), cards[1], rotations[1])
    return result


## A confirmation may stay open while another process replaces either
## generation. Modification times alone cannot distinguish same-second writes.
func revision(index: int) -> Dictionary:
    _join_slot(index)
    return _revision(path(index), folder.path_join(LEGACY) if index == AUTO else "")


static func _revision(primary: String, legacy := "") -> Dictionary:
    var names := [primary]
    if not legacy.is_empty() and not FileAccess.file_exists(primary) and not FileAccess.file_exists(primary + ".bak"):
        names.append(legacy)
        names.append(legacy + ".city")
    var files := {}
    for name: String in names:
        for file: String in [name, name + ".bak"]:
            if FileAccess.file_exists(file):
                files[file] = Slot.file_revision(file)
    return files


enum Access { EMPTY, MANAGE, LOAD }


func list_access(automatic: Dictionary = {}) -> Access:
    if automatic.is_empty():
        automatic = inspect(AUTO)
    # Loading a different slot must first be allowed to replace the autosave.
    if automatic.status == Status.BLOCKED:
        return Access.EMPTY
    if not automatic.state.is_empty():
        return Access.LOAD
    var access := Access.EMPTY
    for index in range(1, QUICK + 1):
        var entry := inspect(index)
        if not entry.state.is_empty():
            return Access.LOAD
        if entry.status == Status.DAMAGED:
            access = Access.MANAGE
    return access


func can_load(automatic: Dictionary = {}) -> bool:
    return list_access(automatic) == Access.LOAD


func summary(entry: Dictionary) -> Dictionary:
    if entry.state.is_empty():
        return {}
    if entry.has("summary"):
        return entry.summary
    var info: Dictionary = _decode(entry.state, true).get("summary", {})
    if not info.is_empty():
        info.date = _local_date(entry.state)
    return info


func _local_date(data: Dictionary) -> String:
    var local_time := int(data.time) + int(Time.get_time_zone_from_system().bias) * 60
    return Time.get_datetime_string_from_unix_time(local_time, true)


static func _card(data: Dictionary, first: Dictionary, town: Dictionary) -> Dictionary:
    var zone: int = town.get("zone", 0)
    var chapter := mini(int(town.get("level", 0)) + 1, 7)
    var growth = town.growth if not town.is_empty() else (first.growth if not first.is_empty() else Book.Growth.new())
    var prologue: bool = data.first.is_empty() or data.first.stage == Book.Stage.NORMAL
    var info := {"zone":zone, "chapter":chapter, "rank":growth.rank(),
        "features":growth.count_branch(""), "total":growth.upgrades.size(), "seconds":int(data.seconds),
        "prologue":prologue, "block":1 if prologue else growth.pixels(),
        "color":1.0 if prologue else clampf(growth.count_branch("GFX") / 5.0, 0.0, 1.0)}
    return {"data":data, "summary":info}


# Call only after confirmation. Commit BEFORE discarding the running scene.
# Never change the active checkpoint on a failed write or a failed load.
func _can_replace_auto() -> bool:
    # Slot checks both live generations before writing. Only an absent
    # journal can have a separate protected legacy pair.
    var auto := path(AUTO)
    return FileAccess.file_exists(auto) or FileAccess.file_exists(auto + ".bak") or _legacy().status != Status.BLOCKED


func begin() -> bool:
    finish_checkpoint()
    finish_quick()
    var data := _make({}, {}, 0, int(Time.get_unix_time_from_system()))
    if not _can_replace_auto() or not _write(AUTO, data):
        return false
    return _activate(data, false)


## A staged chapter can defer the switch without updating either file.
func resume(index: int, ready := Callable()) -> bool:
    finish_checkpoint()
    finish_quick()
    if index != AUTO and not _can_replace_auto():
        return false
    var entry := Slot.resume_to(path(index), path(AUTO), _decode, _rotations[AUTO], ready)
    if index == AUTO and entry.status == Status.EMPTY:
        entry = _legacy()
        if entry.state.is_empty() or (ready.is_valid() and not ready.call(entry.state)):
            return false
        if not _write(AUTO, entry.state):
            return false
    if entry.state.is_empty():
        return false
    return _activate(entry.state, entry.status == Status.BACKUP)


func _activate(data: Dictionary, repair: bool) -> bool:
    current = data
    _pending_first = {}
    seconds = data.seconds
    recovered = repair
    return true


func _snapshot(part: Dictionary, town: bool) -> Dictionary:
    var first: Dictionary = current.first if town else part
    if town and not _pending_first.is_empty():
        first = _pending_first
    return _make(first, part if town else {}, int(seconds), int(Time.get_unix_time_from_system()))


func quick_save(part: Dictionary, town: bool) -> bool:
    return queue_quick_save(part, town) != null and finish_quick()


## F5 owns a separate file and rotation. A checkpoint collected during
## the next stride must never replace this mark, or wait for its disk I/O.
func queue_quick_save(part: Dictionary, town: bool) -> Slot.Pending:
    finish_quick()
    if current.is_empty():
        return null
    _quick = Slot.Pending.new()
    _quick.start(Slot.new(), path(QUICK), _snapshot(part, town), _decode, _rotations[QUICK], null, true)
    return _quick


func finish_quick() -> bool:
    if not _quick:
        return true
    var job := _quick
    _quick = null
    return job.finish()


## Freeze a city checkpoint now, including the first chapter, timer and rewards.
## A manual save and an arrival share one writer. Reading current or either
## affected file always joins the worker before exposing any result.
func queue_city_checkpoint(part: Dictionary) -> void:
    finish_checkpoint()
    if current.is_empty():
        failed.emit()
        return
    _queue(_snapshot(part, true))


static func _matches(include_auto: bool, destination: String, automatic: String, legacy: String,
        expected: Dictionary, auto_expected: Dictionary) -> bool:
    return _revision(destination) == expected and (not include_auto or _revision(automatic, legacy) == auto_expected)


func queue_manual_save(index: int, part: Dictionary, town: bool, expected: Dictionary) -> Slot.Pending:
    var manual := manual_save(index)
    if not manual or not expected.has(index) or not expected.has(AUTO) or current.is_empty():
        return null
    # Bind a static function to plain filenames and copied hashes. Neither
    # the live journal nor the active menu is used on the worker.
    manual.verify = _matches.bind(manual.path, path(AUTO), folder.path_join(LEGACY),
            expected[index].duplicate(), expected[AUTO].duplicate())
    # As with a full page read, these two preview caches and rotations
    # belong to the worker until the next access joins this job.
    manual.read_back = _read_saved.bind(index, path(AUTO), manual.path,
            [_cards[AUTO], _cards[index]], [_rotations[AUTO], _rotations[index]])
    return _queue(_snapshot(part, town), manual)


func _queue(data: Dictionary, manual: Slot.ManualSave = null) -> Slot.Pending:
    _pending = Slot.Pending.new()
    _pending.start(Slot.new(), path(AUTO), data, _decode, _rotations[AUTO], manual)
    return _pending


func finish_checkpoint(wait := true) -> bool:
    if not _pending:
        return true
    if not wait and not _pending.ready():
        return false
    var job := _pending
    _pending = null
    if job.finish():
        if job.manual:
            for entry: Dictionary in job.manual.cards.values():
                _format_card(entry)
        _committed(job.snapshot)
    elif not job.manual or not job.manual.changed:
        failed.emit()
    return true


func manual_save(index: int) -> Slot.ManualSave:
    if index not in range(1, COUNT + 1):
        return null
    return Slot.ManualSave.new(path(index), _rotations[index])


func checkpoint(part: Dictionary, town: bool, manual: Slot.ManualSave = null) -> bool:
    if current.is_empty():
        return false
    var data := _snapshot(part, town)
    if not _write(AUTO, data, manual):
        # The gate can open while storage is unavailable. The first scene is
        # then discarded, and a city checkpoint requires its solved snapshot.
        if not town and not _decode(data).is_empty() and not part.is_empty() and part.stage == Book.Stage.SOLVED:
            _pending_first = part.duplicate(true)
        failed.emit()
        return false
    # snapshot() includes live dictionaries. Keep the last commit independent of play.
    _committed(data.duplicate(true))
    return true


func _committed(data: Dictionary) -> void:
    current = data
    _pending_first = {}
    saved.emit()


func store(index: int) -> bool:
    if index < 1 or index > COUNT or current.is_empty():
        return false
    return _write(index, current)


func _write(index: int, data: Dictionary, manual: Slot.ManualSave = null) -> bool:
    return Slot.new().save(path(index), data, _decode, index == QUICK, _rotations[index], manual)


func erase(index: int) -> bool:
    if index < 1 or index > QUICK or inspect(index).status == Status.BLOCKED:
        return false
    return Slot.clear(path(index))
