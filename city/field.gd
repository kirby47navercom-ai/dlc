extends Node2D
## 구역은 각기 독립된 편집용 씬이다. 이동할 때 배우와 수첩만 유지한다.
enum Mode {FIELD, TALK, ASK, REPAIR, MACHINE, BOOK, CREDITS, BUSY, WORKSHOP, PROOF, INQUIRY, NEGATIVE, WINDING, ERRAND}
@export var districts: Array[PackedScene]
@export var wire_reach := 410.0
@export_range(.5,10,.1,"suffix:s") var replay_seconds := 3.0
@export_range(4,24,1) var replay_fps := 12
var film_paused := false
@export_group("기억 운하")
@export_range(0.15, 0.65, 0.01, "suffix:s") var wave_time := 0.32
@export_range(12,24,1,"suffix:px") var memory_block:=13
@export_group("열감 투시")
@export var thermal_tint:=Color(0.014,0.2,0.38,0.27)
@export_group("동행과 주민")
@export var owl_distance := Vector2(127, -191)
@export_range(1.5, 5, 0.1, "suffix:s") var breath_time := 2.8
@export_range(0, 0.015, 0.001) var breath_gain := 0.002
@export_range(0.04, 0.2, 0.01, "suffix:s") var look_time := 0.08
@export_range(0, 80, 1, "suffix:px") var look_margin := 38.0
@export_range(0.08, 0.3, 0.01, "suffix:s") var speech_time := 0.12
@export_range(0, 3, 0.05, "suffix:px") var speech_lift := 2.65
@onready var hero := $Detective
@onready var duet := $Detective/Duet
@onready var record := $Record
@onready var story := $Story
@onready var horizon := $Effects/Rays
@onready var hud := $HUD
@onready var music := $Soundscape
@onready var owl := $Owl
@onready var growth := $Growth
@onready var reconstruction := $Reconstruction
@onready var survey := $Survey
@onready var film_focus := $FilmFocus
var state
var initial_growth
var thermal_remaining := 0.0
var _practice := false
var save_path := "user://postal_case_01.json.city"
var mode := Mode.BUSY
var chapter: Node
var street: Node2D
var roofs: Node2D
var points: Node
var zone := 1
var clock := 0.0
var thermal := false
var echo_left := 0.0
var pixel := false
const MirrorMarks := preload("res://casework/observations/rubbing.gd")
var angles := PackedInt32Array([0,0,0])
var _echo_start: Vector2
var _echo_end: Vector2
var _old_wind := false
## 돌풍 안내는 거리에 들어올 때 한 번만 띄운다. 이후 돌풍은 날리는 종이로 보인다.
var _wind_told := false
var _shine: Tween
var _wave: Tween
var _clockwork: Array[Node] = []
var _spots: Array[Node2D] = []
var errand: Node2D  # 이 구역 주민의 부탁. 의회 탑에는 없다.
var _traces: Array[Node] = []
var projection: Node2D
var impressions: Node2D
var _film_sites: Array[Node2D] = []
var _street_motion := false
var _light := Color.TRANSPARENT
var _wire_used := false
var _last_goal := ""
## 결전 뒤 오토의 태엽은 스스로 멎었다고 말한 다음에 선다.
var _wound_down := false
var _full := false
@onready var _courier_texture: Texture2D = $Echo.texture
@onready var _courier_scale: Vector2 = $Echo.scale
@onready var _courier_offset: Vector2 = $Echo.offset


const ResidentArt := preload("res://city/streets/residents/resident.gd")


# 원화마다 신발을 기준으로 맞춘 크기가 달라 최초 배율을 따로 보존한다.
class Resident:
    var speaker: String
    var still: ResidentArt
    var gesture: Sprite2D
    var rest_size: Vector2
    var gesture_size: Vector2
    var direction := -1.0
    var looks_right := false
    var line := ""
    var accent := 0.0

    func _init(who: String, idle: ResidentArt, pose: Sprite2D = null) -> void:
        speaker = who
        still = idle
        gesture = pose
        rest_size = idle.scale
        if pose:
            gesture_size = pose.scale

    func pose(reply: bool, amount: Vector2) -> void:
        still.visible = not reply or not gesture
        still.flip_h = direction > 0.0
        still.scale = rest_size * amount
        if gesture:
            gesture.texture = still.texture
            gesture.visible = reply
            gesture.flip_h = still.flip_h
            gesture.scale = gesture_size * amount


var _witness: Node2D
var _residents: Array[Resident] = []


func _bind_residents(npc: Node2D) -> void:
    _witness = npc
    _residents.clear()
    _residents.append(Resident.new(chapter.speaker, npc.get_node("Icon"), npc.get_node("Gesture")))
    if zone == 1:
        for guest: ResidentArt in street.get_node("Square").get_children():
            var who: String = story.get_child(String(guest.name).right(1).to_int()).speaker
            _residents.append(Resident.new(who, guest))
    owl.reset_flight()


func _residents_tick(delta: float, moving: bool, limited := false) -> void:
    var speaker: String = hud.talk.get_node("Speaker").text if moving and mode == Mode.TALK and hud.talk.visible else ""
    var passing: bool = moving and mode == Mode.FIELD and not growth.asides.guest.is_empty()
    if passing:
        speaker = growth.asides.guest
    for i in _residents.size():
        var person := _residents[i]
        if not person.still.get_parent().visible:
            continue
        if not moving:
            person.direction = -1.0
            person.looks_right = false
            person.accent = 0.0
            person.line = ""
            person.still.freeze_pose()
            person.pose(false, Vector2.ONE)
            continue
        var dx: float = hero.global_position.x - person.still.global_position.x
        if absf(dx) > look_margin:
            person.looks_right = dx > 0.0
        person.direction = move_toward(person.direction, 1.0 if person.looks_right else -1.0, 2.0 * delta / look_time)
        var turn := 1.0 - person.direction * person.direction
        var speaking := speaker == person.speaker
        var line := ""
        if speaking:
            line = growth.asides.words.text if passing else hud.talk.get_node("Body").text
        person.still.play_resident(delta, speaking, line != person.line, limited)
        # 정지한 기본 그림에만 미세한 호흡과 첫 음절의 무게를 준다.
        # 고개를 끄덕이는 원화에는 별도로 키를 늘리거나 줄이지 않는다.
        var lift := 0.0
        var resting := person.still.texture == person.still.poses.get_frame_texture(&"idle", 0)
        if resting:
            lift = breath_gain * (0.5 - 0.5 * cos(clock * TAU / breath_time + i * 2.4))
        else:
            person.accent = 0.0
        if line != person.line:
            person.line = line
            person.accent = speech_time if speaking and resting else 0.0
        if person.accent > 0.0:
            person.accent = maxf(0.0, person.accent - delta)
            var t := 1.0 - person.accent / speech_time
            var height := absf(person.still.offset.y) * 2.0 * person.rest_size.y
            var span := speech_lift / maxf(height, 1.0)
            var high := minf(lift + span * 0.5, 0.015)
            if t < 0.4:
                lift = lerpf(lift, high - span, sin(PI * t / 0.4))
            else:
                lift = lerpf(lift, high, sin(PI * (t - 0.4) / 0.6))
        person.pose(speaking, Vector2(1.0 - turn * 0.045, 1.0 + lift))
    if moving:
        _witness.get_node("Glint").modulate.a = 0.72 + 0.28 * sin(5.0 * clock)


func has(id: String) -> bool:
    return record.has("%d:%s" % [zone, id])


func mark(id: String) -> bool:
    return record.mark("%d:%s" % [zone, id])


func street_position(player_save := false) -> Dictionary:
    if reconstruction.active or growth.delivery_active():
        return {}
    # A map, a case page, a lens or a purchase can checkpoint with the
    # detective still on the same pavement. Resume the street, not the UI.
    var reading: bool = mode == Mode.BOOK or (mode == Mode.FIELD and (survey.active or film_paused)) \
            or (mode == Mode.WORKSHOP and (growth.workshop_open() or growth.dossier.visible)) \
            or mode in [Mode.MACHINE, Mode.ERRAND]
    if mode != Mode.FIELD and not reading:
        return {}
    if not hero.can_mark_pavement(player_save and not reading) or not _allows_street_resume():
        return {}
    if absf(hero.position.y - street.get_node("Street/Ground").position.y) > 1.0 or not _clear_sidewalk(hero.position.x):
        return {}
    return {"zone":zone, "x":hero.position.x, "facing":hero.facing}


func _allows_street_resume() -> bool:
    return has("visited") and not state.runs.has("unread_case") and not state.runs.has("untold") and not state.runs.get("epilogue_pending", false)


func _clear_sidewalk(x: float) -> bool:
    var body: CollisionShape2D = hero.get_node("Body")
    var radius: float = body.shape.get_rect().size.x * 0.5
    var walls: StaticBody2D = street.get_node("Street")
    if x < walls.get_node("West").position.x + radius or x > walls.get_node("East").position.x - radius:
        return false
    # Scene transforms are ready before the first physics tick. Never reuse a
    # saved y or assume a platform is still present in the current game build.
    var feet := Vector2(x, walls.get_node("Ground").position.y)
    var standing := global_transform * Transform2D(0.0, feet) * body.transform
    for wall: CollisionShape2D in street.find_children("*", "CollisionShape2D", true, false):
        if wall.get_parent() == walls or not wall.get_parent() is PhysicsBody2D or wall.disabled or not wall.shape:
            continue
        if body.shape.collide(standing, wall.shape, wall.global_transform):
            return false
    return true


func _mode(next: Mode, film := false, reading_names := false) -> void:
    if mode == Mode.TALK:
        music.read_names(false)
    music.hold(next in [Mode.ASK, Mode.PROOF, Mode.MACHINE, Mode.INQUIRY, Mode.NEGATIVE, Mode.WINDING, Mode.CREDITS, Mode.ERRAND])
    film_focus.cancel()
    survey.cancel()
    duet.stop()
    if $ReturnPacket.visible:
        $ReturnPacket.stop()
    if next != Mode.FIELD:
        $HUD/ClimbNote.clear()
        film_paused=false
        $Growth/Guide.cancel()
    $Growth/Visuals/Discovery.cancel()
    mode = next
    $Growth/Visuals.dialogue(mode == Mode.TALK and not film,$PixelLayer/Resolution.material)
    # 광장과 수로의 가족 기록 장면에서는 수거·배달 표시만 가린다.
    var gathering: bool = next == Mode.TALK and zone == 1 and record.has("6:won") and not record.has("square")
    $Growth/Rifts.modulate.a = 0.0 if gathering or reading_names else 1.0
    $Growth/Postbox.modulate.a = $Growth/Rifts.modulate.a
    if gathering or reading_names:
        $Growth/Pulse.hide()  # 탐색으로 돌아가면 field_tick이 방향을 갱신한다.
    $Detective/Trail.visible = next == Mode.FIELD
    hero.can_move = next == Mode.FIELD
    hero.examining = next in [Mode.ASK, Mode.REPAIR, Mode.PROOF]
    hud.clear()


func _refresh_films() -> void:
    for site in _film_sites:
        site.refresh(self)


func film_site() -> Node2D:
    if mode != Mode.FIELD or growth.delivery_active() or survey.active:
        return null
    for site in _film_sites:
        if site.within(self):
            return site
    return null


func _field(line := "") -> void:
    _mode(Mode.FIELD)
    if state.runs.erase("untold"):
        record.save_game()
    _refresh_films()
    if is_instance_valid(roofs):
        roofs.mark_trail(state, hud.preferences != null and hud.preferences.values.motion)
    if not line.is_empty() and line != _last_goal:
        hud.hint(line, 4, true)
        _last_goal = line


func _resolution(source: Node2D) -> void:
    # 난간과 풍경을 먼저 찍고(z=3), 노라와 오토(z=4,5)를 더한 뒤 복원한 필터를 한 번 입힌다.
    $PixelLayer/Resolution.material.set_shader_parameter("block_size",float(state.pixels()))
    var backdrop:ColorRect=$Detective/MemoryGrid
    var filter:ShaderMaterial=backdrop.material
    var previous: float = filter.get_shader_parameter("block_size")
    var layered:bool=pixel and not reconstruction.active
    var target:float=memory_block if layered else 1.0
    if _wave:
        _wave.kill()
    filter.set_shader_parameter("block_size", target)
    filter.set_shader_parameter("memory_radius", -1.0)
    if not source or is_equal_approx(previous, target):
        backdrop.visible=layered
        return
    backdrop.show()
    # 충돌과 이동은 즉시 갱신한다. 단말기의 램프에서 화면 해상도만 퍼진다.
    var origin := source.get_global_transform_with_canvas().origin / get_viewport_rect().size
    var extent := origin.max(Vector2.ONE - origin)
    extent.x *= get_viewport_rect().size.aspect()
    filter.set_shader_parameter("memory_origin", origin)
    filter.set_shader_parameter("previous_grid", previous)
    filter.set_shader_parameter("memory_radius", 0.0)
    _wave = create_tween()
    if source != hero:
        _wave.tween_interval(source.get_node("../Icon").shift_time * 0.72)
    _wave.tween_property(filter, "shader_parameter/memory_radius", extent.length() + 0.05, wave_time)
    _wave.tween_callback(filter.set_shader_parameter.bind("memory_radius", -1.0))
    if not layered:_wave.tween_callback(backdrop.hide)


func challenge_open() -> bool:
    return not chapter.challenge_proof.is_empty() and zone==record.level and not has("won") \
            and not has("challenged") and state.has("SYS_INTER") and has("npc") and has("a") and has("b") \
            and state.research.proved(chapter.challenge_proof) and not state.research.proved(chapter.challenge_until) \
            and not state.research.negatives.entries.has(chapter.challenge_until)


func _has_interview() -> bool:
    if challenge_open():
        return true
    if not state.has("SYS_INTER") or not has("asked") or not chapter.interview:
        return false
    if not state.research.proved(chapter.interview_proof):
        return false
    if zone == 0:
        return record.level == 7
    if zone == 4 and record.has("5:npc") and not state.research.proved("boots"):
        return false
    return not record.has("6:won") and record.level < 7


func _interview_tag() -> String:
    if challenge_open():
        return "challenged"
    return "interview_return" if zone == 4 and state.research.proved("boots") else "interview"


func _new_interview() -> bool:
    return _has_interview() and not has(_interview_tag())


# 이미 조사한 현장을 새 증거로 다시 읽는다. 수집 개수와 보상은 그대로 둔다.
func _revisit(id: String) -> String:
    if not has(id):
        return ""
    if zone == 0 and id == "a" and record.has("5:asked") and state.has("SYS_ECHO"):
        return "echo"
    if thermal and id == chapter.journal_site:
        # 주조소에서는 실제 서류를 먼저 주워야 주형 옆 전표와 대조할 수 있다.
        if not points.has_node("heat") or (has("heat") and state.research.proved(chapter.journal_detail_proof)
                and state.research.proved(chapter.journal_reply_proof)):
            return "heat"
    if id == "b" and ((zone == 4 and state.research.proved("edit"))
            or (zone == 6 and state.research.proved("spare"))):
        return "heat"
    return ""


func bridge_visible() -> bool:
    return pixel or (has("won") and not state.has("ACH_DEEP"))


func _visuals(switch_light: Node2D = null) -> void:
    hero.configure(state)
    var calm: bool = hud.preferences != null and hud.preferences.values.motion
    roofs.refresh(state,record.level,pixel,calm)
    hero.traversal.thermals = roofs.read_wind(thermal and state.thermal_glide(),calm)
    _refresh_films()
    for detail in _traces:
        detail.reveal(self)
    hud.apply_growth(state)
    _full = state.has("ACH_100")
    _street_motion = state.people_restored()
    $Detective/Trail.emitting = _full or state.rank() >= 13
    $Owl/Gold.visible = _full or record.level == 7
    $Effects/Rays.visible = state.has("GFX_04") and zone != 5 and not thermal
    $Detective/Gazette.emitting = zone == 4 and state.has("GFX_06")
    $Detective/Air.emitting = state.has("GFX_02")
    $Detective/Air.modulate = Color(0.3, 0.94, 1) if zone == 5 else Color.WHITE
    street.get_node("Daylight").modulate.a = 0.56 if state.has("GFX_03") else 1.0
    var npc := points.get_node("NPC")
    if record.level == 7 and zone < 6:
        $ReturnPacket.prepare(npc)
    if npc != _witness:
        _bind_residents(npc)
    npc.visible = (zone != 0 or record.level == 7) and (zone != 6 or not has("won") or not record.has("square"))
    if zone == 1:
        street.get_node("Square").visible = record.has("6:won") and record.level < 7
    if zone == 3:
        street.get_node("Focus/Beam").visible = _all("prism",3) and (not has("won") or state.research.proved("wall"))
        var vault := points.get_node("Vault/Icon")
        vault.visible = _all("prism", 3)
        # 문이 열리면 같은 벽의 잔열 윤곽을 거두고, 조사할 곳도 문 하나만 남긴다.
        points.get_node("a").visible = not vault.visible or has("won")
        points.get_node("a/Icon").visible = not vault.visible
        if vault.visible and not vault.frame:
            vault.reset(true)
    for spot in points.get_children():
        var id := String(spot.name)
        var done := has(id.to_lower())
        var icon := spot.get_node("Icon")
        var glow := spot.get_node("Glint")
        var marked := id in ["a", "b", "heat", "lens0", "lens1"]
        var hidden := _needs(id) != "" and not done
        # 장소에 남은 자국은 도구를 쓰기 전에만 보인다. 색과 움직임은 복원 상태를 따른다.
        var residue := spot.get_node_or_null("Residue") as Node2D
        if residue:
            residue.visible = hidden
            residue.get_node("Motion").visible = not calm and state.has("GFX_02")
        glow.visible = state.has("UI_GUIDE") and not done and not hidden and (marked or id == "NPC")
        if id == "NPC" and (_new_interview() or record.recipient_at(zone) > 0):
            glow.visible = state.has("UI_GUIDE")
        if state.has("ACH_GLASS") and has("pin") and id == "b":
            glow.visible = true
        if id in ["Drain","Lift"] and state.has("ACH_DEEP"):
            glow.visible = true
        if id == "reverse" and record.level == 7:
            spot.caption = "오버클럭 도전"
        icon.modulate = Color(1,1,1,0) if hidden else Color.WHITE
        if thermal and marked and not hidden:
            icon.modulate = Color(1.8, 0.59, 0.42)
        if id == "rail":
            icon.set_track(1 if done else 0, false)
        if id == "scale":
            icon.frame = floori(icon.hframes * icon.vframes * 0.5) if done else 0
            spot.get_node("WarmWeight").visible = thermal and not done
        if id == "heat":
            spot.visible = state.has("SYS_THERM")
        if done and id in ["diary", "heat", "chest", "delivery", "safe"]:
            spot.hide()
        if id == "Hook":
            glow.visible = state.has("MOV_WIRE")
        if id.begins_with("prism"):
            var index := id.right(1).to_int()
            angles[index] = MirrorMarks.angles()[index] if done else int(state.runs.get(id,0))
            icon.align_to(angles[index], done, calm)
        if id.begins_with("switch"):
            icon.switch_to(pixel)
        if done and (id.begins_with("switch") or id.begins_with("lens") or id.begins_with("type")):
            icon.modulate = Color(0.52, 1.24, 0.86)
    $Postmarks.update_sites(self)
    if errand:
        errand.refresh()
    if zone == 5:
        for path in street.get_node("Paths").get_children():
            if not path.has_meta("mode"):
                continue
            var active: bool = pixel
            if path.get_meta("mode") == "bridge":
                active = bridge_visible()
            path.modulate.a = 1.0 if active else 0.14
            path.get_node("Surface").set_deferred("disabled", not active)
        growth.sync_bridge_rifts()
    _resolution(switch_light)
    _light = thermal_tint if thermal else Color.TRANSPARENT
    if echo_left > 0:
        _light = Color(0.09,0.48,0.60,0.10 if state.has("GFX_03") else 0.28)
    if not _shine or not _shine.is_running():
        $Effects/Light.color = _light


func entry_lit() -> bool:
    return _shine != null and _shine.is_running()


func _shine_in(tint := Color(1,0.85,0.44,0.6), duration := 0.53) -> void:
    if _shine:
        _shine.kill()
    if hud.preferences and hud.preferences.values.soft_light:
        $Effects/Light.color = _light
        return
    $Effects/Light.color = tint
    _shine = create_tween()
    _shine.tween_property($Effects/Light, "color", _light, duration)
    _shine.tween_callback(func(): $Effects/Light.color = _light)


func _all(prefix: String, count: int) -> bool:
    for i in count:
        if not has(prefix + str(i)):
            return false
    return true


func _needs(id: String) -> String:
    if (id == "heat" or (zone == 3 and id in ["a", "b"]) or (zone == 6 and id in ["a", "lens0"])) and not thermal:
        return "Q   열감 투시" if state.has("SYS_THERM") else "열감 투시 필요"
    if ((zone in [4, 6] and id == "b") or id == "lens1") and echo_left <= 0:
        return "R   3초 잔상" if state.has("SYS_ECHO") else "잔상 재생 필요"
    if id == "lens2" and not _wire_used:
        return "황동 고리 아래에서 F   와이어" if state.has("MOV_WIRE") else "와이어 필요"
    return ""


func _nearest() -> Node2D:
    var focus: Node2D
    var best := INF
    var feet: Vector2 = hero.global_position
    for spot in _spots:
        var d := absf(spot.global_position.x - feet.x)
        if d < best and d < spot.reach and spot.near(feet):
            best = d
            focus = spot
    return focus


func _hook() -> Node2D:
    var spool: Node2D = roofs.hook(hero,wire_reach)
    if spool:
        return spool
    var ring := points.get_node_or_null("Hook") as Node2D
    if ring and hero.position.y - ring.position.y > 75 and absf(hero.position.x - ring.position.x) < wire_reach:
        return ring
    return null


var _hooking := false


func _wire() -> void:
    var ring := _hook()
    if not ring:
        hud.hint("황동 고리 아래에서 F   와이어")
        return
    _mode(Mode.BUSY)
    _hooking = true
    var departure: Vector2 = hero.position
    _wire_used = true
    growth._wire_collect = true
    _visuals()
    music.cue(&"travel")
    hero.wire_begin()
    ring.get_node("Icon").play_once()
    $Cable.show()
    $Cable.set_point_position(0, ring.get_node("Icon").global_position)
    $Cable.set_point_position(1, hero.position + Vector2(0, -100))
    var motion := create_tween()
    motion.tween_property(hero, "position", ring.global_position + Vector2(-64, -15), 0.49/(1+0.03*state.tune("OC_SPEED"))).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    await motion.finished
    $Cable.hide()
    hero.wire_release()
    _hooking = false
    _field()
    growth.asides.hooked(departure)


func _review_input(key: int) -> bool:
    if mode!=Mode.FIELD or echo_left<=0.0 or not state.research.proved("time"):
        return false
    if key==KEY_R:
        film_paused=not film_paused
        hero.can_move=not film_paused
        if film_paused:
            # 첫 장과 마지막 장도 조사 가능하게 한 프레임의 잔상은 남겨둔다.
            echo_left=clampf(roundf(echo_left*replay_fps)/replay_fps,1.0/replay_fps,replay_seconds)
            hud.notice.hide()
            hud.prompt.hide()
            $HUD/ClimbNote.clear()
            $Growth/Pulse.hide()
            growth.salvage.cancel_tap()
        music.cue(&"select" if film_paused else &"reveal")
        return true
    if not film_paused:
        return false
    if key in [KEY_A,KEY_D,KEY_LEFT,KEY_RIGHT]:
        var step := -1.0 if key in [KEY_D,KEY_RIGHT] else 1.0
        echo_left=clampf(echo_left+step/replay_fps,1.0/replay_fps,replay_seconds)
        music.cue(&"select")
        return true
    if key in [KEY_ESCAPE,KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_Q,KEY_C,KEY_N,KEY_TAB,KEY_M,KEY_B]:
        film_paused=false
        hero.can_move=true
        return key==KEY_ESCAPE
    return true


func _replay() -> void:
    film_paused = false
    echo_left = replay_seconds
    if state.has("ACH_GLASS"):
        mark("pin")
        record.save_game()
    # 인쇄소의 발송 경로는 거리에서도 보인다. 탑의 잔상은 해당 조사 자리에서만 고정한다.
    var source := points.get_node("b") as Node2D if zone == 4 else _nearest()
    if source and source.has_node("ReplayFrom") and source.has_node("ReplayTo"):
        _echo_start = to_local(source.get_node("ReplayFrom").global_position)
        _echo_end = to_local(source.get_node("ReplayTo").global_position)
    else:
        _echo_start = hero.position - Vector2(260, 0)
        _echo_end = _echo_start + Vector2(670, 0)
    $Echo.flip_h = zone != 4
    $Echo.rotation = 0.0
    $Echo.material = preload("res://art/field_ink.tres")
    if zone in [1, 2]:
        $Echo.texture = _courier_texture
        $Echo.offset = _courier_offset
        $Echo.scale = _courier_scale
    elif zone == 4:
        var capsule: Sprite2D = source.get_node("ReplayFrom")
        $Echo.texture = capsule.texture
        $Echo.material = capsule.material
        $Echo.rotation = capsule.rotation
        $Echo.offset = Vector2.ZERO
        $Echo.scale = capsule.scale
    else:
        var pose: Sprite2D = points.get_node("NPC/Gesture")
        $Echo.texture = pose.texture
        $Echo.offset = pose.offset
        $Echo.scale = _residents[0].gesture_size
    $Echo.position = _echo_start
    $Echo.show()
    # The two original courier sightings are collectibles. Never substitute
    # a reenactment before the player has had the opportunity to see them.
    if is_instance_valid(projection):
        projection.stop()
        if projection.start(self):
            $Echo.hide()
            hud.prompt.hide()
    music.cue(&"reveal")
    _visuals()


## When the player stops over an exhibit, N opens its actual page. Preserve
## an explicit lead, films, the rooftop route and still-unheard reactions.
func nearby_proof(spot: Node2D = null) -> String:
    if zone < 1 or record.level >= 7 or not growth.studying() or not state.has("UI_GUIDE"):
        return ""
    var guide = growth.dossier.registry
    if guide.zone != zone or guide.chapter() != zone or guide.tracking or guide.requested():
        return ""
    if not spot:
        spot = _nearest()
        if roofs.nearby(hero) or film_site():
            return ""
    if not spot or spot.name not in [&"a",&"b"] or not has(spot.name):
        return ""
    var id := String(spot.name)
    if _revisit(id) or (id == "a" and zone in [2,6] and state.research.proved("lead")):
        return ""
    for page in guide.FILES.files[zone].pages:
        if page.source != id and page.corroboration != id:
            continue
        if not guide.data.proved(page.id) and not guide.prerequisite(page) and guide.exists(page.id) and not guide.room_locked(page):
            return page.id
    return ""


func _prompt(spot: Node2D) -> String:
    var id := String(spot.name)
    if errand and errand.owns(spot):
        return errand.prompt(spot)
    if spot.destination >= 0:
        if (id == "Lift" or (zone == 0 and id == "Drain")) and record.level < 6:
            return "지름길 폐쇄   ·   수로 복구 필요"
        if spot.destination > record.level:
            return spot.caption + "   ·   노선 폐쇄"
    if id == "reverse" and record.level == 7:
        return "E   오버클럭      V   결전 재도전" + ("      G   연쇄 역전" if state.relay_open() else "")
    if id == "Desk" and zone == 0 and record.level == 6 and record.has("square") and not state.last_tool():
        return "E   오토의 태엽 맞추기"
    if id == "chest":
        return "X   검열 역전" if state.has("SYS_REVERT") else "검열 상자   ·   봉인됨"
    if id == "heat" and not state.has("SYS_THERM"):
        return ""
    if not has(id) and not _needs(id).is_empty():
        return _needs(id)
    if id == "NPC" and record.recipient_at(zone) > 0:
        return "E   편지 건네기" if zone in [0,5] else "E   기록 건네기"
    if id == "NPC" and errand and (errand.offers() or errand.reports()):
        return "E   부탁 듣기" if errand.offers() else "E   결과 알리기"
    if id == "NPC" and _new_interview():
        return "E   새 질문     V   거짓 제보" if zone in range(1,6) else "E   새 질문"
    if id == "NPC" and state.has("SYS_INTER") and zone in range(1,6):
        return ("E   말 걸기" if record.level == 7 else "E   심문" if has("npc") else "E   " + spot.caption) + "     V   거짓 제보"
    if id == "NPC" and has("npc") and state.has("SYS_INTER"):
        return "E   " + chapter.speaker + "에게 묻기"
    if id in ["a", "b"] and has(id):
        if _revisit(id):
            return "E   다시 조사"
        if id=="a" and state.research.proved("lead"):
            if zone==2:
                return "E   다시 두드리기   ·   긴 울림"
            if zone==6:
                return "E   다시 두드리기   ·   짧은 울림"
        return ""
    if id in ["type0", "type1"]:
        return "" # The last press prints all three words.
    if id == "scale" and not thermal and state.has("SYS_THERM") and not has("won"):
        return "Q   열감 투시"
    if (has("won") or has(id)) and (id in ["scale", "rail", "board", "Archive", "Vault"] or id.begins_with("prism") or id.begins_with("lens") or id.begins_with("type")):
        return ""
    if id == "Vault":
        if not _all("prism",3):
            return ""
        if state.research.closed(3):
            return "E   클라라와 두 자리 확인"
        if not has("room"):
            return "E   문 너머 조사"
        if growth.dossier.film_ready("cups"):
            return "E   찻상과 계산서 대조"
    if id == "Lift":
        return "E   승강기   ·   " + spot.caption
    return "E   " + spot.caption


func _update_duration(delta: float) -> void:
    if echo_left > 0:
        if not film_paused:
            echo_left = maxf(0.0, echo_left - delta)
        $Echo.position = _echo_start.lerp(_echo_end, 1.0 - echo_left / replay_seconds)
        # 재생한 배달부를 노라의 앞에 남긴다. 정지한 한 장에서도 어느 쪽을 보는지 읽혀야 한다.
        var still: bool = hud.preferences and hud.preferences.values.motion
        $Echo.modulate.a = .96 if film_paused else (.80 if still else .76 + .075 * sin(echo_left*9.))
        if is_instance_valid(projection) and projection.visible:
            if echo_left>0:
                projection.seek(1.0-echo_left/replay_seconds)
            else:
                projection.stop()
        if echo_left <= 0:
            $Echo.hide()
            _visuals()
    if echo_left > 0:
        hud.duration("정지" if film_paused else "잔상",echo_left,replay_seconds,state.research.proved("time"),film_paused)
    elif thermal and not state.has("ACH_FORGE"):
        hud.duration("열감 투시", thermal_remaining, 8.0)
    else:
        hud.duration("",0,1)


func _process(delta: float) -> void:
    if not street:
        return
    survey.tick(delta)
    if reconstruction.active:
        reconstruction.tick(delta)
        return
    clock += delta
    var body: Vector2 = $Detective/Body.global_position
    for device in _clockwork:
        device.clear_silhouette(body)
        if _street_motion and absf(device.global_position.x - hero.global_position.x) < 1380.0 and not horizon.stopped(device):
            device.wind_clock(delta)
    var resting: bool = record.has("6:won") and record.level < 7 and (_wound_down or zone != 6)
    var limits := Vector2(street.get_node("Street/West").position.x + 40,
            street.get_node("Street/East").position.x - 40)
    var expressive: bool = state.owl_moving()
    owl.follow(delta, hero, duet.distance(owl_distance, delta), limits, expressive, hud.talk, resting)
    if $Cable.visible:
        var end: Vector2 = hero.position + Vector2(0,-103)
        var start: Vector2 = $Cable.get_point_position(0)
        var arc := (end-start).length()*0.12
        $Cable.points = PackedVector2Array([start, start.lerp(end,0.5)+Vector2(arc*sin(clock*19),arc),end])
    var actors_moving: bool = state.has("GFX_03") or state.has("ANI_04")
    _residents_tick(delta, actors_moving and hero.mobility, not state.people_restored())
    if mode != Mode.FIELD or survey.active:
        if is_instance_valid(impressions) and impressions.visible:
            impressions.clear()
        $HUD/ClimbNote.clear()
        hero.wind = 0  # 관측하며 걷는 동안 마지막 돌풍이 남지 않게 한다.
        return
    # 프레임 검토는 거리 위에 그려도 수첩·현상실과 같은 조사 시간이다.
    if film_paused:
        _update_duration(0.0)
        if is_instance_valid(impressions):
            impressions.examine(self,delta)
        hero.wind = 0
        return
    roofs.tick_echo(delta)
    $HUD/ClimbNote.guide(self,delta)
    if thermal and not state.has("ACH_FORGE"):
        thermal_remaining -= delta
        if thermal_remaining <= 0:
            thermal = false
            _visuals()
    if zone == 4:
        var gust: bool = (not (state.research.proved("draft") and state.research.proved("roller"))
                and fmod(clock, 4.8) < 1.85
                and hero.position.x > street.get_node("WindStart").position.x
                and hero.position.x < street.get_node("WindEnd").position.x)
        # On high refresh displays this can run before the first physics tick.
        # A newly restored detective on the pavement has no floor contact yet.
        var above_street: bool = hero.position.y < street.get_node("Street/Ground").position.y - 1.0
        hero.wind = -245 if gust and above_street else 0
        $Detective/Gazette.amount = 24 if gust else 6
        # 업적 알림이 떠 있으면 다음 돌풍에 알려 준다.
        var receipt: bool = hud.notice.visible and not hud._return_tip.is_empty()
        if gust and not _old_wind and not _wind_told and not receipt and hero.position.y < 620:
            _wind_told = true
            hud.hint("맞바람    ·    잦아들 때 점프", 1.65)
        _old_wind = gust
    _update_duration(delta)
    if is_instance_valid(impressions):
        impressions.examine(self,delta)
    if growth._mail > 0:
        growth.field_tick(delta)
        return
    var resting_here: bool = growth.studying()
    var spot := _nearest() if resting_here else null
    var clipping: Node2D = roofs.nearby(hero) if resting_here else null
    if clipping:
        hud.nearby("E   " + clipping.title, clipping.anchor() + Vector2(0,-225))
        growth.field_tick(delta)
        return
    var site := film_site() if resting_here else null
    if site:
        hud.nearby("E   " + site.action, site.caption.get_global_transform_with_canvas().origin)
        growth.field_tick(delta)
        return
    var label := _prompt(spot) if spot else ""
    if spot and label.is_empty() and spot.name in [&"a",&"b"]:
        var proof := nearby_proof(spot)
        if proof:
            var notes = growth.dossier.registry
            var page: Resource = notes.FILES.page(proof)
            var missing: String = notes.unmet(page)
            label = "N   " + (tr("필요 부품   ·   %s") % tr(state.entry(missing).title) if missing else page.title)
    var ring := _hook() if state.has("MOV_WIRE") else null
    if resting_here and not ring and label.is_empty() and is_instance_valid(projection) and state.has("UI_GUIDE") \
            and echo_left<=0 and projection.available(self):
        spot=projection.get_parent()
        label="R   현장 재연"
    elif resting_here and not ring and label.is_empty() and state.has("UI_GUIDE") and is_instance_valid(impressions):
        label=impressions.hint(self)
        if label: spot=impressions.get_parent()
    if is_instance_valid(projection) and projection.visible and spot==projection.get_parent():
        label=""
    if not label.is_empty():
        # 노라의 조사 위치와 증인이 서 있는 자리는 서로 다르다.
        var subject: Node2D = spot.get_node("Icon") if spot == _witness else spot
        var anchor := subject.get_global_transform_with_canvas().origin
        anchor.y -= maxf(spot.height, 195) + 24
        if is_instance_valid(impressions) and impressions.visible and spot==impressions.get_parent():
            anchor.y=minf(anchor.y,impressions.get_node("Focus").get_global_transform_with_canvas().origin.y-105)
        if not state.has("UI_GUIDE") and spot.name in [&"a", &"b"] and label.begins_with("E "):
            label = "E   조사"
        if ring and not label.begins_with("F "):
            label += "     F   와이어"
        hud.nearby(label, anchor)
    elif ring:
        var target := ring.get_global_transform_with_canvas().origin + Vector2(0, 55)
        if target.y < 0.0:
            target = hero.get_global_transform_with_canvas().origin + Vector2(0,-250)
        hud.nearby("F   와이어 고리", target)
    else:
        var vent: Node2D = roofs.outlet(hero) if resting_here else null
        if vent:
            hud.nearby(vent.hint(),vent.get_global_transform_with_canvas().origin + Vector2(0,-242))
        else:
            hud.prompt.hide()
    growth.field_tick(delta)


func goal() -> String:
    return ""
