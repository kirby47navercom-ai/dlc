extends Resource
## Each exercise teaches one way to check a deduction. Reuse the completed
## receipt, including in older saves. Looking at an item never grants a mark.
const DISTRICTS := ["post", "station", "foundry", "garden", "press", "canal"]
const DELIVERED := 128
const WEIGHED := 1 << 16
@export var rewards: Dictionary[String, String]
## "claim/exhibit" => [exercise, marginal note]. IDs survive shuffling both rows.
@export var pairs: Dictionary[String, PackedStringArray]


func learned(runs: Dictionary, source: String) -> bool:
    if source == "backlog":
        return int(runs.get("backlog", 0)) & WEIGHED != 0
    var district := DISTRICTS.find(source)
    return district >= 0 and int(runs.get("errand%d" % district, 0)) & DELIVERED != 0


func marked(runs: Dictionary, board) -> Dictionary:
    var notes := {}
    for row in board.claims.size():
        var claim: int = board.claims[row]
        var item: int = board.pins[claim] - 1
        if item < 0 or item == claim or (board.inking and row == board.row):
            continue
        var key: String = board.book.pages[claim].id + "/" + board.book.pages[item].id
        if pairs.has(key) and learned(runs, pairs[key][0]):
            notes[row] = pairs[key][1]
    return notes
