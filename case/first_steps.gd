extends Node
## Use the live case as the lesson. Loading an old save, finding the clues
## in reverse order or buying another feature first needs no tutorial flag.
const Book := preload("res://case/investigation.gd")
const Stage := Book.Stage
const Clue := Book.Clue
@export_range(1.0, 15.0, 0.5) var wait_seconds := 4.5
@export_range(4.0, 45.0, 0.5) var repeat_seconds := 18.0
@export_range(2.0, 12.0, 0.5) var tip_seconds := 6.0
@export_group("첫 의뢰")
@export var walk := "D   오른쪽으로 이동    Space   상자 뛰어넘기"
@export var hop := "오른쪽으로 걸으면서 Space를 눌러 상자를 넘는다."
@export var inspect := "캡슐에 다가가 E를 누르거나 조사 표시를 클릭한다."
@export var stripped := "점프를 잃었다. A/D로 걸으면서 E로 주변을 조사한다."
@export var locked_jump := "작업대에서 ‘기본 기동 복원’을 고르면 다시 뛰고 점프할 수 있다."
@export var locked_bag := "작업대에서 ‘단서 가방과 확대’를 복원하면 가방을 열 수 있다."
@export var ledger := "N   수사 수첩을 열어 단서를 검증한다."
@export var first_choice := "원하는 기능부터 복원한다. 우표가 더 필요하면 거리의 균열을 조사한다."
@export var compare := "짧게 눌러 열고 고른 뒤 다시 눌러 맞춘다."
@export_group("잠긴 조작")
@export var start_here := "먼저 오른쪽 기송관에 걸린 캡슐을 조사한다."
@export var locked_ledger := "수사 수첩은 현장 물증 둘을 찾으면 열린다."
@export var locked_badges := "업적 도감은 현장 물증 둘을 찾으면 열린다."
@export var locked_bench := "‘휴대 작업대’를 복원하기 전에는 검수 작업대를 사용한다."
@export var alley_map := "노선도는 이 골목을 벗어난 뒤에 사용할 수 있다."
@onready var game := get_parent()
@onready var book := $"../Investigation"
@onready var hud := $"../HUD"
var _quiet := 0.0
var _shown := false
var _last := ""


func enabled() -> bool:
    return not hud.preferences or hud.preferences.values.tutorial != 0


func field_started() -> void:
    _quiet = 0.0
    _shown = false
    _last = ""


func blocked(key: int) -> bool:
    if not enabled():
        return false
    var line := ""
    if key in [KEY_SPACE, KEY_SHIFT] and book.stage == Stage.CENSORED:
        line = locked_jump if book.found(Clue.PLATE | Clue.STRAP) else stripped
    elif key == KEY_TAB and book.stage != Stage.NORMAL and not book.growth.has("UI_LENS"):
        line = locked_bag
    elif key in [KEY_B, KEY_N, KEY_C, KEY_M, KEY_F, KEY_V, KEY_T, KEY_L, KEY_P, KEY_G, KEY_H, KEY_Q, KEY_R, KEY_X] and book.stage == Stage.NORMAL:
        line = start_here
    elif key in [KEY_N, KEY_B] and not book.found(Clue.PLATE | Clue.STRAP):
        line = locked_ledger if key == KEY_N else locked_badges
    elif key == KEY_C and not book.growth.has("ECO_CALL"):
        line = locked_bench if book.found(Clue.PLATE | Clue.STRAP) else game._hint()
    elif key == KEY_M:
        line = alley_map
    elif key in [KEY_F, KEY_V, KEY_T, KEY_L, KEY_P, KEY_G, KEY_Q, KEY_R, KEY_X]:
        line = "아직 사용할 수 없는 기능이다."
    if line.is_empty():
        return false
    _quiet = 0
    _last = ""
    hud.explain(line)
    return true


func _show(line: String) -> void:
    if line.is_empty():
        return
    _last = line
    _shown = true
    _quiet = 0.0
    hud.lesson(line, tip_seconds)


func watch(delta: float) -> void:
    if not enabled() or book.stage > Stage.TRACE:
        return
    var still: bool = absf(game.hero.velocity.x) < 1 and game.hero.is_on_floor()
    if not still or game._holding > 0.0:
        _quiet = 0.0
        if not _last.is_empty() and hud.notice.visible and hud.get_node("Screen/Notice/Line").text == _last:
            hud.dismiss_hint()
        return
    _quiet += delta
    if _quiet < (repeat_seconds if _shown else wait_seconds) or hud.notice.visible:
        return
    if hud.prompt.visible:
        # A prompt already points at the object. Only explain multi-key
        # actions here, without naming the correct evidence.
        var spot: Node = game.world.nearby()
        if spot and spot.name == &"Crate" and book.stage == Stage.NORMAL:
            _show(hop)
        elif book.stage == Stage.TRACE and spot and spot.name in game.PROOF_SITES and not (book.solved & game.PROOF_SITES[spot.name]):
            _show(compare)
        elif book.stage == Stage.MOBILITY and spot and spot.name == &"Drain" and not game.hero.crouched:
            _show(game.text.hints[5])
        elif game.growth.near_offer() and not book.growth.has("MOV_BASE"):
            _show(first_choice)
        return
    match book.stage:
        Stage.NORMAL:
            var x: float = game.hero.position.x
            if x > game.world.spots.get_node("Crate").position.x:
                _show(inspect)
            else:
                _show(walk)
        Stage.CENSORED:
            _show(stripped if not book.evidence else game._hint())
        Stage.DETAIL:
            _show(ledger if not book.growth.research.proved("ink") else game._hint())
        _:
            _show(game._hint())
