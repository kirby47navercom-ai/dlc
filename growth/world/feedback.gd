extends CanvasLayer
## 공방 패치는 필드만 다시 인쇄한다. 조작, 대화, 게임 속도는 이 레이어와 무관하다.
enum Tier { WINDUP, BLOOM, WIPE }
@export_range(.25, 1.2, .01) var scan_seconds := .45
@export_range(.1, .6, .01) var flight_seconds := .30
@export var pitch := Vector3(1.0, 1.12, 1.25)
@export var warning_seconds := 10.0
@export_range(80, 240, 1, "suffix:px") var catch_height := 145.0
@export_range(8, 48, 1, "suffix:px") var prompt_gap := 16.0

var _game
var _state
var _owl: Sprite2D
var _scan: Tween
var _rate := 0
var _promoted_at := -1
var _warned := false
var _catch := 0.0
var _start := Vector2.ZERO
@onready var _seal_scale: Vector2 = $Fragment.scale


func _ready() -> void:
    clear()


func bind(game: Node, state, owl: Sprite2D) -> void:
    clear()
    _rate = 0
    if _state != state:
        _warned = false
    _state = state
    _game = game
    _owl = owl


func clear() -> void:
    if _scan:
        _scan.kill()
    _promoted_at = -1
    _catch = 0.0
    _finish_scan()
    $Aura.hide()
    $Fragment.hide()
    $Catch.hide()
    for player: AudioStreamPlayer in $Sound.get_children():
        player.stop()
    hide()


func refresh(level: int) -> void:
    # The same editable presentation curve that drives the camera and character.
    var presentation := get_node_or_null("../../Prototype")
    if not presentation or presentation.frame_rates.is_empty():
        return
    var rates: PackedInt32Array = presentation.frame_rates
    var before := _rate
    _rate = rates[mini(level - 1, rates.size() - 1)]
    if before > 0 and _rate > before:
        _promoted_at = Engine.get_process_frames()
        _flash(Tier.WIPE, before)


func restore(id: String) -> void:
    var entry: Resource = _state.entry(id)
    var branch := id.get_slice("_", 0)
    var synergy: bool = branch in _state.SYNERGY and _state.count_branch(branch) == _state.SYNERGY[branch]
    var tier := Tier.BLOOM if synergy or (entry and entry.major_cue) else Tier.WINDUP
    if branch == "GFX":
        _flash(Tier.WIPE)
        tier = Tier.BLOOM
    elif _promoted_at != Engine.get_process_frames():
        _flash(tier)
    if _state.rank() >= 2:
        $Sound/Windup.stop()
        $Sound/Bloom.stop()
        var note := $Sound/Windup if tier == Tier.WINDUP else $Sound/Bloom
        note.play()


func _flash(tier: Tier, old_rate := 0) -> void:
    if _scan:
        _scan.kill()
    var preferences := get_tree().get_first_node_in_group(&"player_preferences")
    if preferences and preferences.values.soft_light:
        _finish_scan()
        return
    var material: ShaderMaterial = $Scan.material
    material.set_shader_parameter("tier", tier)
    material.set_shader_parameter("phase", 0.0)
    var screen := get_viewport().get_visible_rect().size
    var focus := _owl.get_global_transform_with_canvas().origin
    material.set_shader_parameter("focus",focus / screen)
    material.set_shader_parameter("painted",_state.has("GFX_01"))
    _guard_faces()
    if tier == Tier.WIPE:
        var grade := maxi(0, _state.count_branch("GFX") - int(old_rate == 0))
        var block: float = _state.CATALOG.pixels[grade] if old_rate == 0 else _state.pixels()
        material.set_shader_parameter("previous_block", block)
        material.set_shader_parameter("previous_grade", grade)
        material.set_shader_parameter("previous_rate", float(old_rate))
    show()
    $Impression.visible = tier == Tier.BLOOM
    if $Impression.visible:
        $Impression.position = (focus - $Impression.pivot_offset).round()
        $Impression.scale = Vector2.ONE
        $Impression.modulate.a = .95
    $Copy.visible = tier == Tier.WIPE
    $Scan.show()
    _scan = create_tween()
    # Wind a spring for a beat before releasing the wave. Only this animation holds.
    # The paper desk withdraws first. Its edge must not hide the first ink mark.
    var hold := 0.10 if tier == Tier.WIPE else (.085 if tier == Tier.BLOOM else .06)
    if hold:
        _scan.tween_interval(hold)
    var duration := scan_seconds
    _scan.tween_property(material, "shader_parameter/phase", 1.0, duration)
    if $Impression.visible:
        var spring := _scan.parallel().tween_property($Impression, "scale", Vector2.ONE * 1.54, duration)
        spring.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        _scan.parallel().tween_property($Impression, "modulate:a", 0., duration * .7)
    _scan.tween_callback(_finish_scan)


func _guard_faces() -> void:
    var head: Vector2 = _game.hero.get_global_transform_with_canvas().origin - Vector2(0,136)
    $Scan.material.set_shader_parameter("detective",head / get_viewport().get_visible_rect().size)


func skip_print() -> void:
    if _scan:
        _scan.kill()
    _finish_scan()


func _finish_scan() -> void:
    $Copy.hide()
    $Scan.hide()
    $Impression.hide()


func steam() -> void:
    if _state and _state.rank() >= 3 and _game.mode == _game.Mode.FIELD:
        $Sound/Steam.play()


func reward() -> void:
    if _state.rank() >= 2:
        $Sound/Chime.pitch_scale = pitch[clampi(_state.current_chain() - 1, 0, 2)]
        $Sound/Chime.play()
    chain_tick(_catch)


func chain_tick(catch_left: float) -> void:
    var seconds: float = _state.runs.get("chain_time", 0.)
    if seconds > warning_seconds or seconds <= 0:
        _warned = false
    elif not _warned and _state.current_chain() > 0 and _game.mode == _game.Mode.FIELD:
        _warned = true
        if _state.rank() >= 2:
            $Sound/Tick.play()
    if catch_left > 0. and _catch <= 0.:
        var screen := get_viewport().get_visible_rect().size
        var target := _owl.get_global_transform_with_canvas().origin
        _start = Vector2((screen.x + 30.) if target.x < screen.x * .5 else -30., target.y - 35.)
    _catch = catch_left
    follow()


func _place_catch(owl: Vector2) -> void:
    var card: Control = $Catch
    var margin := Vector2(20, 22)
    var limit := get_viewport().get_visible_rect().size - card.size - margin
    var at := (owl - Vector2(card.size.x * .5, catch_height)).round().clamp(margin, limit)
    var prompt: Control = _game.hud.prompt
    if prompt.is_visible_in_tree():
        var reserved := prompt.get_global_rect().grow(prompt_gap)
        if Rect2(at, card.size).intersects(reserved):
            # Keep the investigation anchored to the witness. Above a high
            # landing, use the spare side instead of covering the notice row.
            var above := reserved.position.y - card.size.y
            if above >= 114.0:
                at.y = above
            else:
                var left := reserved.position.x - card.size.x
                var right := reserved.end.x
                at.x = left if right > limit.x or (left >= margin.x and owl.x < reserved.get_center().x) else right
    card.position = at.round().clamp(margin, limit)


func follow() -> void:
    if $Scan.visible:
        _guard_faces()
    var field: bool = _game.mode == _game.Mode.FIELD and _owl.is_visible_in_tree()
    var chain: int = _state.current_chain() if field else 0
    var observing: bool = "survey" in _game and (_game.survey.active or _game.film_paused or _game.reconstruction.active)
    $Catch.visible = field and _catch > 0. and not observing
    $Aura.visible = chain > 0
    $Fragment.hide()
    if not $Aura.visible and not $Catch.visible:
        return
    show()
    var pos := _owl.get_global_transform_with_canvas().origin
    if $Aura.visible:
        $Aura.position = (pos - $Aura.size * .5).round()
        $Aura.material.set_shader_parameter("chain", chain)
        var time: float = _state.runs.chain_time
        $Aura.modulate.a = .69 + .31 * cos(time * TAU) if time <= warning_seconds else 1.
    if not $Catch.visible:
        return
    var duration: float = maxf(.001, _state.catch_seconds())
    $Catch/Time.value = _catch / duration
    _place_catch(pos)
    var t := clampf((duration - _catch) / flight_seconds, 0., 1.)
    if t < 1.:
        var ease := 1. - (1. - t) * (1. - t)
        $Fragment.position = _start.lerp(pos, ease) - Vector2(0, sin(ease * PI) * 102.)
        $Fragment.rotation = .155 + t * TAU
        $Fragment.scale = _seal_scale * (1. - smoothstep(.69, 1., t))
        $Fragment.show()
