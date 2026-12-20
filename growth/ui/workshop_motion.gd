extends Node
## 버튼, 슬라이더는 제자리에 둔 채 아래의 종이와 위의 그림만 펼친다.
@export_group("종이 펼침")
@export_range(0.0, 0.45, 0.01, "suffix:s") var open_seconds := 0.18
@export_range(0.0, 0.3, 0.01, "suffix:s") var turn_seconds := 0.12
@export_range(0.6, 1.0, 0.01) var folded_width := 0.86
@export_range(0.8, 1.0, 0.01) var album_scale := 0.94
@export_range(-5.0, 5.0, 0.1, "degrees") var cover_angle := -1.5
@export_range(0.0, 40.0, 1.0, "suffix:px") var slide := 16.0
@export_group("부품과 수집품")
@export_range(0.0, 0.05, 0.005, "suffix:s") var stagger := 0.02
@export_range(0.0, 0.3, 0.01, "suffix:s") var part_seconds := 0.10
@export_range(0.0, 22.0, 1.0, "suffix:px") var pin_drop := 8.0
@export_range(0.0, 4.0, 0.1, "degrees") var photo_angle := 1.2
@export_range(0.0, 0.8, 0.01, "suffix:s") var shine_seconds := 0.38
@export_range(0.0, 25.0, 0.5, "suffix:°/s") var gear_speed := 8.0
@export var shine: ShaderMaterial

@onready var _desk: Control = $"../Desk"
var _board: Control
var _gear: Control
var _leaves: Control
var _reward: Control
var _gear_home := 0.0

var _enabled := false
var _preferences: Node
var _state: RefCounted
var _album := false
var _polished := false
var _page := Track.new()
var _selection := Track.new()
var _selected: Control


# 열고 닫는 도중 다시 입력해도 에디터에서 정한 원래 자세에서 시작한다.
class Track:
    var tween: Tween
    var restore: Array[Callable] = []

    func clear() -> void:
        if tween:
            tween.kill()
            tween = null
        for undo in restore:
            undo.call()
        restore.clear()

    func begin(node: Node) -> void:
        clear()
        tween = node.create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

    func enter(item: Control, key: NodePath, start: Variant, duration: float, delay := 0.0) -> void:
        if duration <= 0.0:
            return
        var home: Variant = item.get_indexed(key)
        restore.append(item.set_indexed.bind(key, home))
        item.set_indexed(key, start)
        tween.tween_property(item, key, home, duration).set_delay(delay)


func _ready() -> void:
    set_process(false)
    _preferences = get_tree().get_first_node_in_group(&"player_preferences")
    if _preferences:
        _preferences.changed.connect(_update_motion)


func bind_blueprint(sheet: Control) -> void:
    _board = sheet.get_node("Blueprint")
    _gear = _board.get_node("Gear")
    _gear_home = _gear.rotation


func bind_album(sheet: Control) -> void:
    _leaves = sheet.get_node("Leaves")
    _reward = sheet.get_node("Reward")


func configure(state: RefCounted, album: bool) -> void:
    _state = state
    _album = album
    _update_motion()


func _update_motion() -> void:
    if not _state or not get_parent().visible:
        return
    var active: bool = _state.rank() > 1 and _state.has("UI_GUIDE") and (
            not _preferences or not _preferences.values.motion)
    if _enabled and not active:
        reset()
    _enabled = active
    _polished = _enabled and _state.has("GFX_02")
    set_process(_enabled and not _album and _state.has("GFX_03") and gear_speed > 0.0)


func _process(delta: float) -> void:
    _gear.rotation = wrapf(_gear.rotation + deg_to_rad(gear_speed) * delta, -PI, PI)


func reset() -> void:
    _page.clear()
    _selection.clear()
    _selected = null
    if _gear:
        _gear.rotation = _gear_home
    set_process(false)


func present(album: bool, opening: bool) -> void:
    var duration := open_seconds if opening else turn_seconds
    if not _enabled or duration <= 0.0:
        return
    _page.begin(self)
    if opening:
        _page.enter($"../Shade", "modulate:a", 0.16, duration)
        _page.enter(_desk, "modulate:a", 0.26, duration)
    if album:
        if opening:
            _page.enter(_leaves, "scale", Vector2.ONE * album_scale, duration)
            _page.enter(_leaves, "rotation", deg_to_rad(cover_angle), duration)
        else:
            _page.enter(_leaves, "position:x", _leaves.position.x + slide, duration)
        _page.enter($"../Desk/Badges/List", "modulate:a", 0.24, duration)
        _page.enter(_reward, "position:x", _reward.position.x + slide, duration)
        _page.enter($"../Desk/Badges/Options", "modulate:a", 0.32, duration)
    else:
        if opening:
            _page.enter(_board, "scale:x", folded_width, duration)
        else:
            _page.enter(_board, "position:x", _board.position.x - slide, duration)
        _page.enter($"../Desk/Invest/Tape", "modulate:a", 0.0, duration)
        _page.enter($"../Desk/Invest/Tape2", "modulate:a", 0.0, duration)
        _page.enter($"../Desk/Invest/Layouts", "modulate:a", 0.0, duration)
        _page.enter($"../Desk/Invest/Choice/Tape", "modulate:a", 0.0, duration)
        _page.enter($"../Desk/Invest/Choice/Portrait", "position:y",
                $"../Desk/Invest/Choice/Portrait".position.y - pin_drop, duration)
        for row: Control in $"../Desk/Invest/List".get_children():
            if not row.visible:
                continue
            var delay := stagger * row.get_index() if opening else 0.0
            _page.enter(row, "modulate:a", 0.14, part_seconds, delay)
            var socket: Control = row.get_node("Socket")
            _page.enter(socket, "position:y", socket.position.y - pin_drop, part_seconds, delay)


func finish_entry() -> void:
    _page.clear()


func point_at(part: Control, branch_changed: bool) -> void:
    if not _enabled:
        return
    finish_entry()
    if turn_seconds <= 0.0:
        return
    _selection.begin(self)
    var pointer: Control = part.get_node("Pointer")
    _selection.enter(pointer, "position:y", pointer.position.y - pin_drop, turn_seconds)
    if branch_changed:
        var lines: Control = $"../Desk/Invest/Layouts"
        _selection.enter(lines, "position:x", lines.position.x - slide, turn_seconds)
        _selection.enter(lines, "modulate:a", 0.2, turn_seconds)
        _selection.enter($"../Desk/Invest/List", "modulate:a", 0.55, turn_seconds)


func select_stamp(card: Control) -> void:
    if not _enabled or _selected == card:
        return
    _selection.clear()
    _selected = card
    if not card or turn_seconds <= 0.0:
        return
    _selection.begin(self)
    var pin: Control = card.get_node("Pin")
    _selection.enter(pin, "position:y", pin.position.y - pin_drop, turn_seconds)
    var tilt := deg_to_rad(photo_angle) * (-1.0 if card.get_index() % 2 else 1.0)
    var emblem: Control = _reward.get_node("Emblem")
    _selection.enter(emblem, "rotation", emblem.rotation + tilt, turn_seconds)
    _selection.enter(emblem, "position:y", emblem.position.y - pin_drop, turn_seconds)
    var seal: Control = card.get_node("Seal")
    if not _polished or not seal.visible or shine_seconds <= 0.0:
        return
    for ink: Control in [seal, _reward.get_node("Imprint")]:
        _selection.restore.append(ink.set_material.bind(ink.material))
        ink.material = shine
    shine.set_shader_parameter("progress", 0.0)
    _selection.tween.tween_property(shine, "shader_parameter/progress", 1.0, shine_seconds).set_delay(turn_seconds)
