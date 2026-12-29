extends Control
## The upper press is one apparatus. Only the current plate is ever at risk.
## Rank, the extra copy and the backup circuit supply a shared reserve.
const Paragraph := preload("res://interface/press/paragraph.gd")
const KEYS := ["stamp_set", "stamp_spent", "stamp_misses", "stamp_wait", "stamp_loss"]
const HEADINGS := ["현장 위장   1 / 3", "보도 교정   2 / 3", "기억 말소   3 / 3"]
const RULES := [
    "날개가 펴지면 가운데 눈금에서 받아친다.",
    "두 금빛 중 빗금이 없는 쪽을 받아친다.",
    "오토가 날개를 접은 박자는 흘려보낸다.",
]
const LOSSES := [
    "색을 빼앗겼다. 원이 모일 때 받아친다.",
    "소리가 막혔다. 빗금 없는 눈금에 집중한다.",
    "움직임이 끊긴다. 날개를 펼 때 받아친다.",
]
const CALM_LOSS := ["박자를 놓쳤다. 원이 모일 때 받아친다.", "소리가 막혔다. 빗금 없는 눈금에 집중한다.", "박자를 놓쳤다. 날개를 펼 때 받아친다."]
const RECOVERED := ["색 복원", "소리 복원", "움직임 복원"]
const SWEEP := deg_to_rad(144.0)

@export_group("편집판")
@export_range(0.12, 0.22, 0.01) var split := 0.16
@export_range(0.5, 1.0, 0.01) var second_span := 0.80
@export_range(0.5, 1.0, 0.01) var third_span := 0.65
@export_range(0.05, 0.20, 0.01) var extension := 0.12
@export_range(0.5, 2.5, 0.05) var response_time := 1.25
@export_group("교신")
@export_range(0.2, 1.2, 0.05) var pull_time := 0.6
@export_range(0.0, 1.0, 0.05) var colour_left := 0.45
@export_range(-18.0, 0.0, 1.0) var veil_db := -10.0
@export var warning: PackedStringArray
@export var kept: PackedStringArray
@export var recovery: PackedStringArray

@onready var _console := get_parent()
@onready var _wait := $"../Instructions/Wait"
@onready var _bleach := $"../../Impression"
@onready var _campaign := get_node("../../..")
@onready var brake := $Axis/Brake
var active := false
var phase := 0
var spent := 0
var misses := 0
var untimed := false
var lost := false
var decoy := false
var penalized := false
## 판마다 X를 처음 누르기 전에 그냥 흘려보내도 되는 박자.
var warmup := 0
var _practice := false
var _quiet := false
var _frozen := false
var _on_pass := 0
var _pull := 0.0
var _released := false


func start(practice: bool) -> int:
    active = true
    _practice = practice
    var saved: Dictionary = {} if practice else _campaign.state.runs
    phase = int(saved.get("stamp_set", 0))
    spent = int(saved.get("stamp_spent", 0))
    misses = int(saved.get("stamp_misses", 0))
    untimed = bool(saved.get("stamp_wait", 0))
    lost = bool(saved.get("stamp_loss", 0))
    return spent


func begin(assembly, assist: bool, calm: bool) -> float:
    _quiet = calm
    var research = _campaign.state.research
    brake.begin(research.proved("time") and research.proved("bridge") and research.proved("reverse"),untimed,calm,
        _campaign.state.PENCIL.learned(_campaign.state.runs, "canal"))
    _pull = 0.0
    _released = false
    penalized = false
    warmup = 0 if misses or lost else 2
    _on_pass = misses
    _frozen = false
    decoy = false
    _console.get_node("Section").text = HEADINGS[phase]
    _console.get_node("Question").text = RULES[phase]
    _wait.show()
    _wait.caption = "시간 제한 켜기" if untimed else "시간 제한 해제"
    $Radio.show()
    _broadcast(warning[phase])
    var angle := (center() - 0.5) * SWEEP
    for part in [$Axis/Window, $"Axis/Tick-14", $Axis/Tick0, $Axis/Tick14]:
        part.rotation = angle
    $Axis/Focus.position = Vector2.UP.rotated(angle) * 243.0
    assembly.get_node("Flare").position = position + $Axis.position + $Axis/Focus.position
    $Axis/Overprint.visible = phase > 0
    $Axis/Overprint.rotation = -angle
    $Axis/Overprint/Band.scale.x = 1.15 if assist else 1.0
    $Axis/Overprint/Scratch.visible = phase == 1
    $Axis/Overprint/Glimmer.hide()
    for index in assembly.locks.size():
        var lock: Node2D = assembly.locks[index]
        lock.modulate = Color.WHITE if index >= phase else Color(0.46, 0.44, 0.43)
        lock.get_node("Item").visible = index >= phase
        lock.get_node("Catch").position.y = 27.0 if index >= phase else 35.0
        lock.get_node("Outer").rotation = 0.0 if index >= phase else -0.56
    _apply_loss()
    return 1.0 if phase == 2 else 0.0


func _broadcast(line: String) -> void:
    var actor := line.get_slice("|", 0).get_slice("@", 0)
    $Radio/Name.text = "노라" if actor == "탐정" else "오토" if actor == "부엉이" else actor
    $Radio/Sentence.text = Paragraph.balance($Radio/Sentence, line.get_slice("|", 1), 0.0, true)


func hint() -> String:
    if lost:
        return CALM_LOSS[phase] if _quiet else LOSSES[phase]
    if decoy:
        return "붉은 잉크가 금박 위에 남았다." if phase == 1 else "눈을 감았다. 한 박자 기다린다."
    return "오토가 날개를 펴면 X를 눌러도 된다."


func center() -> float:
    return 0.5 + (split if phase == 1 else -split if phase == 2 else 0.0)


func span(normal: float, duration: float, grace: float) -> float:
    var seconds := normal
    if phase > 0:
        seconds *= (second_span if phase == 1 else third_span) / 0.96
    # Always leave room for a wing cue, then a clear empty beat at each end.
    return minf(seconds + floorf(_on_pass * 0.5) * extension, duration * (0.5 - absf(center() - 0.5)) * 1.72 - grace * 2.0)


func tick(before: float, after: float, duration: float) -> float:
    after = before + brake.step(after - before)
    if (not _quiet or phase == 1) and not lost and _pull < 1.0:
        _pull = minf(1.0, _pull + (after - before) / pull_time)
        _preview(smoothstep(0.0, 1.0, _pull))
    if _frozen:
        return before
    var turn := floori(before / duration)
    if untimed:
        var focus := (turn + (center() if turn % 2 == 0 else 1.0 - center())) * duration
        if before <= focus and after >= focus:
            _frozen = true
            return fmod(focus, 2.0 * duration)
    if floori(after / duration) != turn:
        brake.turned()
        penalized = false
        _on_pass = misses
    return fmod(after, duration * 2.0)


func adjust_effects(calm: bool) -> void:
    brake.motion(calm)
    if active and _released:
        # This plate is already answered. Its loss must not come back.
        if calm:_bleach.hide()
    elif active and _quiet != calm:
        _quiet = calm
        _apply_loss()
    _quiet = calm
    if calm:
        $Axis/Overprint/Glimmer.hide()


func mark_false(position_ratio: float, width: float) -> void:
    decoy = phase > 0 and absf(position_ratio - (1.0 - center())) <= width
    $Axis/Overprint/Glimmer.visible = decoy and not _quiet


func toggle_hold(in_gold: bool) -> void:
    untimed = not untimed
    brake.hold_at_gold(untimed)
    _frozen = untimed and in_gold
    _wait.caption = "시간 제한 켜기" if untimed else "시간 제한 해제"
    _store()


func miss(guarded: bool) -> void:
    penalized = true
    var prior := misses
    misses = mini(12, misses + 1)
    if guarded:
        spent += 1
    elif not lost:
        lost = true
        _apply_loss()
    elif misses == prior:
        return
    _store()


func _preview(amount: float) -> void:
    if phase == 0:
        var ink: ShaderMaterial = _bleach.get_node("Bleach").material
        ink.set_shader_parameter("pull", amount)
        ink.set_shader_parameter("drain", 1.0 if lost else amount * (1.0 - colour_left))
    elif phase == 1:
        _campaign.music.veil_tower(veil_db * amount)


func _apply_loss() -> void:
    _bleach.visible = not _quiet and phase == 0
    var paper: ColorRect = _bleach.get_node("Bleach")
    paper.material.set_shader_parameter("origin", $Seal.get_global_rect().get_center() / paper.size)
    paper.material.set_shader_parameter("radius", -0.2)
    if phase == 1:
        _campaign.music.silence_tower(lost)
    if (not _quiet or phase == 1) and (not lost or phase == 0):
        _preview(1.0 if lost else _pull)
    $Bulletin.visible = lost and phase == 1
    _console.get_node("Question").visible = not $Bulletin.visible


func stuttering() -> bool:
    return active and not _quiet and phase == 2 and (lost or _pull >= 0.5)


func release_plate(animation: Tween, assembly, duration: float) -> void:
    brake.stop()
    _released = true
    _broadcast(recovery[phase] if not _quiet or phase == 1 else kept[phase])
    $Window.text = "반사 성공"
    $Beat.text = RECOVERED[phase] if lost and (not _quiet or phase == 1) else "검열 해제"
    $Axis/Focus.hide()
    $Axis/Overprint/Glimmer.hide()
    _wait.hide()
    var lock: Node2D = assembly.locks[phase]
    var tap := duration * 0.24
    animation.tween_property(lock.get_node("Catch"), "position:y", 35.0, tap)
    animation.parallel().tween_property(lock.get_node("Outer"), "rotation", -0.56, tap)
    animation.parallel().tween_property(lock, "modulate", Color(0.46, 0.44, 0.43), tap)
    if phase == 0 and not _quiet:
        var paper: ColorRect = _bleach.get_node("Bleach")
        paper.material.set_shader_parameter("origin", $Seal.get_global_rect().get_center() / paper.size)
        animation.parallel().tween_property(paper.material, "shader_parameter/radius", 1.6, duration * 0.66).set_trans(Tween.TRANS_QUAD)
    else:
        _bleach.hide()
    $Bulletin.hide()
    _console.get_node("Question").show()
    if phase == 1:
        if lost:
            _campaign.music.silence_tower(false)
        else:
            animation.parallel().tween_method(_preview, _pull, 0.0, duration * 0.66)
            animation.parallel().tween_callback(_campaign.music.silence_tower.bind(false)).set_delay(duration * 0.66)
    animation.parallel().tween_callback(lock.get_node("Item").hide).set_delay(tap)
    # Persist the next plate before the reply animation. The last one is
    # committed together with the campaign's existing victory checkpoint.
    if phase < 2:
        _store(phase + 1)


func advance() -> void:
    phase += 1
    lost = false
    misses = 0


func _store(next := -1) -> void:
    if _practice:
        return
    var runs: Dictionary = _campaign.state.runs
    runs.stamp_set = phase if next < 0 else next
    runs.stamp_spent = spent
    runs.stamp_misses = misses if next < 0 else 0
    runs.stamp_wait = int(untimed)
    runs.stamp_loss = int(lost and next < 0)
    _campaign.record.queue_checkpoint(_campaign.street_position())


func stop(won: bool) -> void:
    if not active:
        return
    brake.stop()
    if won and not _practice:
        for key in KEYS:
            _campaign.state.runs.erase(key)
    active = false
    _campaign.music.silence_tower(false)
    _wait.hide()
    _bleach.hide()
    $Radio.hide()
    $Bulletin.hide()
    _console.get_node("Question").show()
    $Axis/Overprint.hide()
    for part in [$Axis/Window, $"Axis/Tick-14", $Axis/Tick0, $Axis/Tick14]:
        part.rotation = 0.0
    $Axis/Focus.position = Vector2.UP * 243.0
