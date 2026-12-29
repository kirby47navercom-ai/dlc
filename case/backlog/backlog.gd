extends Node2D
## 압력이 빠진 뒤 골목에 쏟아진 우편 캡슐 다섯 통. 하지 않아도 철문은 열린다.
## 캡슐과 저울의 위치는 이 씬에서 옮긴다. 순서는 차양, 상자, 배수구, 굴러가는 통, 우체국 문이다.
const Balance := preload("res://case/backlog/Balance.tscn")
const SITES := [&"Awning", &"Crate", &"Drain", &"Runaway", &"Door"]
const KEY := "backlog"
const ALL := 31
const WEIGHED := 5
const TAGGED := 10
const MET := 1 << 15
const DONE := 1 << 16
const HEARD := 17
const REJECTED := 22
@export_group("보상")
@export_range(0, 10) var postage := 4
@export_range(0, 200, 5) var points := 60
@export_group("쏟아지는 연출")
@export_range(100, 700, 10, "suffix:px") var drop_height := 430.0
@export_range(0.2, 1.0, 0.05, "suffix:s") var drop_time := 0.45
@export_group("굴러가는 캡슐")
@export_range(80, 400, 10, "suffix:px") var shy_distance := 240.0
@export_range(200, 540, 10, "suffix:px/s") var roll_speed := 420.0
## 굴러갈 수 있는 왼쪽 끝과 오른쪽 끝.
@export var roll_range := Vector2(4060, 5060)
var game: Node
var balance: CanvasLayer
@onready var _start: Vector2 = $Runaway.position


func bind(owner_game: Node) -> void:
    game = owner_game


func bits() -> int:
    return int(game.book.growth.runs.get(KEY, 0)) if game else 0


func mark(bit: int) -> void:
    game.book.growth.runs[KEY] = bits() | bit


func has(bit: int) -> bool:
    return bits() & bit != 0


func open() -> bool:
    return game != null and game.book.stage == game.Stage.RELEASED


func refresh() -> void:
    var state := bits()
    for i in SITES.size():
        get_node(NodePath(SITES[i])).visible = open() and not state & (1 << i)
        $Scale/Shelf.get_child(i).visible = open() and state & (1 << i) != 0
    if not open():
        $Runaway.position = _start
    set_physics_process($Runaway.visible)


func spill(still: bool) -> void:
    refresh()
    if still:
        return
    for i in SITES.size():
        var picture: Node2D = get_node(NodePath(SITES[i])).get_node("Capsule")
        var rest := picture.position
        picture.position.y -= drop_height
        var fall := create_tween()
        fall.tween_property(picture, "position", rest, drop_time).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT).set_delay(0.06 * i)


func nearby(feet: Vector2) -> Node2D:
    if not open():
        return null
    for id in SITES:
        var spot := get_node(NodePath(id))
        if spot.visible and spot.contains(feet):
            return spot
    return $Scale if bits() & ALL and $Scale.contains(feet) else null


func prompt(spot: Node2D) -> String:
    if spot == $Scale:
        return "E   정리한 우편" if has(DONE) else "E   우편 저울"
    if spot == $Drain and not game.hero.crouched:
        return "S   앉기"
    return "E   캡슐 잡기" if spot == $Runaway else "E   캡슐 줍기"


func goal() -> String:
    if not open() or has(DONE):
        return ""
    var count := 0
    for i in SITES.size():
        count += int(has(1 << i))
    return "저울에서 꼬리표 붙이기" if count == SITES.size() else "밀린 우편 %d / %d" % [count, SITES.size()]


func interact(spot: Node2D) -> void:
    if spot != $Scale:
        if spot == $Drain and not game.hero.crouched:
            game.hud.hint(prompt(spot))
        else:
            _pick(SITES.find(spot.name))
    elif has(DONE):
        game._say(game.text.mail_after, game.book.growth.PENCIL.rewards.backlog)
    elif not has(MET):
        mark(MET)
        game._save()
        game._say(game.text.mail_scale, "E   우편 저울")
    else:
        _weigh()


func _pick(index: int) -> void:
    mark(1 << index)
    game._save()
    refresh()
    game.audio.get_node("Metal").play()
    game._say(game.text.mail_found[index], game._hint())


## 다가가면 노라 반대쪽으로 굴러간다. 달려서 따라붙거나 끝까지 몰아 E로 잡는다.
func _physics_process(delta: float) -> void:
    if game.mode != game.Mode.FIELD:
        return
    var gap: float = $Runaway.global_position.x - game.hero.global_position.x
    if absf(game.hero.global_position.y - $Runaway.global_position.y) > 90.0 or absf(gap) > shy_distance:
        return
    var next := clampf($Runaway.position.x + signf(gap) * roll_speed * delta, roll_range.x, roll_range.y)
    $Runaway/Capsule.rotation += (next - $Runaway.position.x) / 34.0
    $Runaway.position.x = next


func _weigh() -> void:
    if not balance:
        balance = Balance.instantiate()
        add_child(balance)
        balance.closed.connect(_leave)
        balance.finished.connect(_finish)
    game._set_mode(game.Mode.WEIGH)
    balance.open(self)


func _leave() -> void:
    balance.put_away()
    game._save()
    game._field(game._hint())


func _finish() -> void:
    balance.put_away()
    var before := [game.book.stamps, game.book.xp, game.book.growth.rank()]
    mark(DONE)
    game.book.growth.earn(postage, points)
    game._save()
    game.growth.refresh()
    game.apply_growth()
    game.audio.get_node("Reward").play()
    game._say(game.text.mail_done, game.book.growth.PENCIL.rewards.backlog)
    game.growth.announce(game.book.growth.bonus_notice(before[0], before[1], before[2]))
