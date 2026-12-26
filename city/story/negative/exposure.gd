extends RefCounted
## 마지막 우표를 붙인 뒤에는 이미 복원한 관찰을 쓴다. 새 화폐나 정답 비용은 없다.
const Log = preload("res://reconstruction/log.gd")
const PAIRS := [[Log.TIME, Log.SOUND], [Log.LAYER, Log.LENS], [Log.VOICE, Log.LAYER]]
const INSTALLED := "lens:installed"
const WINDING := ["lens:wind0", "lens:wind1", "lens:wind2", "lens:wind3"]
enum Result { QUIET, MOVED, TURNED, ADJUSTED, HEARD, EXPLAIN, TRY_AGAIN, FOUND, NEXT, FINISHED }
const COUNT := 3
# Matching street chapters, then the two possible paths in each chapter.
enum Aid { TIME_PIN, ECHO, RETICLE, FILTER, SEAM, HALFWAY, THREAD, HOLD, WINDOW, GLOSS }
const Grants = preload("res://reconstruction/crossings/ledger.gd")
const COATS := 4
var aids := 0
var previous_sound := -1
var last_sound := -1
var pinned := false
var aimed := false
const TILT := 3
var sheet := 0
var side := 0
var point := 0
var time := 0
var raised := 0
var angle := -2
var voices := 0
var isolated := -1
var found := false
var hint := 0
var attempts := 0


# Pre-film saves have no lens markers. A new roll is always a contiguous prefix,
# including each result that was printed but not read before leaving the game.
static func valid_roll(flags: Dictionary, level: int, pending: bool) -> bool:
    var progress := [INSTALLED]
    # Earlier repairs went directly from the purchase to the three films.
    for turn in WINDING:
        if flags.has(turn):
            progress.append_array(WINDING)
            break
    progress.append("lens:begin")
    for i in COUNT:
        progress.append("lens:seen%d" % i)
        progress.append("lens:read%d" % i)
    var gap := false
    for tag in progress:
        if not flags.has(tag):
            gap = true
        elif gap or level != 7:
            return false
    return not flags.has(INSTALLED) or pending or not gap


func begin(record: Node) -> void:
    collect(record.growth.research.crossings)
    var index := 0
    while index < COUNT and record.has("lens:read%d" % index):
        index += 1
    _load(index)
    if sheet < COUNT and record.has("lens:seen%d" % sheet):
        _restore_observation()


func collect(ledger: RefCounted) -> void:
    aids = 0
    for i in Grants.CHAPTERS.size():
        for path in 2:
            if ledger.restored(Grants.CHAPTERS[i],path):
                aids |= 1 << (i*2+path)


func has_aid(which: Aid) -> bool:
    return (aids & (1 << which)) != 0


func _load(index: int) -> void:
    sheet = index
    side = 0
    time = 0
    angle = -2
    raised = 0
    point = 0
    isolated = -1
    previous_sound = -1
    last_sound = -1
    aimed = false
    pinned = false
    voices = 0
    found = false
    attempts = 0
    hint = 0


func _restore_observation() -> void:
    found = true
    side = 1
    point = last()
    time = 2
    isolated = 2
    voices = 7
    raised = COATS
    angle = 0


func last() -> int:
    return 3 if sheet == 2 else 2


func sense() -> int:
    return PAIRS[sheet][side]


func clear_to_print() -> bool:
    if not side:
        return false
    match sheet:
        0: return time == 2 and isolated == 2
        1: return raised == COATS and angle == 0
        2: return voices == 7 and raised == COATS
    return false


func first_pass() -> bool:
    match sheet:
        0: return time == 2
        1: return raised == COATS
        2: return voices == 7
    return false


func witnessed(i: int) -> bool:
    match sheet:
        0: return i <= time
        1: return raised == COATS and (i != last() or (side == 1 and angle == 0))
        2: return (voices & (1 << i)) != 0 if i < 3 else raised == COATS and side == 1
    return false


func select(index: int) -> Result:
    if found or index < 0 or index > last():
        return Result.QUIET
    point = index
    hint = 0
    if sheet == 0 and side == 1:
        return _listen()
    return Result.MOVED


func _listen() -> Result:
    isolated = point if point <= time else -1
    if isolated < 0:
        return Result.EXPLAIN
    if has_aid(Aid.ECHO) and last_sound!=isolated:
        previous_sound = last_sound
        last_sound = isolated
    return Result.HEARD


func shift(direction: int) -> Result:
    hint = 0
    match sense():
        Log.TIME:
            time = clampi(time + direction, 0, 2)
            point = time
            if time == 1 and has_aid(Aid.TIME_PIN):
                pinned = true
            isolated = -1
        Log.SOUND:
            return _listen()
        Log.LAYER:
            raised = clampi(raised + direction, 0, COATS)
        Log.LENS:
            angle = clampi(angle + direction, -TILT, TILT)
            aimed = has_aid(Aid.RETICLE)
        Log.VOICE:
            if point == last():
                return Result.EXPLAIN
            voices |= 1 << point
            return Result.HEARD
    return Result.ADJUSTED


func key(code: int) -> Result:
    if sheet >= COUNT:
        return Result.QUIET
    if found:
        if code in [KEY_E, KEY_ENTER, KEY_KP_ENTER]:
            _load(sheet + 1)
            return Result.FINISHED if sheet == COUNT else Result.NEXT
        return Result.QUIET
    match code:
        KEY_H:
            hint = 1 + hint % 2
            return Result.EXPLAIN
        KEY_A, KEY_LEFT:
            return select(posmod(point - 1, last() + 1))
        KEY_D, KEY_RIGHT:
            return select(posmod(point + 1, last() + 1))
        KEY_L, KEY_TAB:
            hint = 0
            side = 1 - side
            if sense() == Log.SOUND:
                return _listen()
            return Result.TURNED
        KEY_W, KEY_UP, KEY_S, KEY_DOWN:
            return shift(1 if code in [KEY_W, KEY_UP] else -1)
        KEY_E, KEY_ENTER, KEY_KP_ENTER:
            hint = 0
            if sense() == Log.VOICE and point < last() and not witnessed(point):
                return shift(1)
            if point != last():
                attempts += 1
                return Result.TRY_AGAIN if witnessed(point) else Result.EXPLAIN
            if not clear_to_print():
                return Result.EXPLAIN
            found = true
            return Result.FOUND
    return Result.QUIET
