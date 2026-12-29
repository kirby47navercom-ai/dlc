extends ColorRect
## 노라의 시선과 활자, 효과음이 한 시계를 공유한다. 카메라와 필드 조명은 건드리지 않는다.

signal finished
@export_range(0.70, 1.6, 0.01) var duration := 1.18
@export_range(0.45, 0.9, 0.01) var print_duration := 0.65
@export_range(0, 23) var key_pose := 15
@export_range(0, 23) var opening_pose := 11
@export var exposures := PackedInt32Array([1,6,10,15,24])
@export_group("두 번 찍는 시각 · 전체 길이의 비율")
@export_range(0.22, 0.40, 0.005) var left_at := 0.285
@export_range(0.40, 0.60, 0.005) var right_at := 0.455
@export var paper_at := Vector2(0.16,0.415)
@export_group("English lettering")
@export var english_dies: Array[Texture2D]
@export_range(150.0,280.0) var english_width := 274.0
var _plates: Array[Texture2D] = []
var _widths: Array[float] = []
var _length := 0.0
var _elapsed := 0.0
var _poses := 1
var _pose := -1
var _played := 0
var _beats := Vector2.ZERO
@onready var _marks := [$Hae,$Gyeol]
@onready var _sounds := [$LeftKnock,$RightLock]
@onready var _levels := [$LeftKnock.volume_db,$RightLock.volume_db]


func _ready() -> void:
    cancel()
    for mark in _marks:
        _plates.append(mark.material.get_shader_parameter("lettering"))
        _widths.append(mark.material.get_shader_parameter("face_width"))
    _set_plates()


func _notification(what: int) -> void:
    if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
        _set_plates()


func _set_plates() -> void:
    var english := tr("해결") != "해결" and english_dies.size() == 2
    for i in _marks.size():
        var die: ShaderMaterial = _marks[i].material
        die.set_shader_parameter("lettering",english_dies[i] if english else _plates[i])
        die.set_shader_parameter("face_width",english_width if english else _widths[i])


func play(state: RefCounted) -> void:
    cancel()
    if state and not state.has("UI_RING"):
        return
    var level := 4 if not state else clampi(state.motion_stage(), 0, 4)
    _poses = clampi(exposures[level],1,24)
    var preferences := get_tree().get_first_node_in_group(&"player_preferences")
    if preferences and preferences.values.motion:
        _poses = 1
    var paper := _poses == 1
    _length = print_duration if paper else duration
    _beats = paper_at if paper else Vector2(left_at,right_at)
    _elapsed = 0.0
    _pose = -1
    _played = 0
    var paint: int = 7 if not state else state.count_branch("GFX")
    var richness := minf(1.0,paint/3.0)
    material.set_shader_parameter("pixel",float(state.pixels()) if state else 1.0)
    material.set_shader_parameter("saturation",richness)
    material.set_shader_parameter("detail",paint >= 3 and not paper)
    material.set_shader_parameter("still",paper)
    material.set_shader_parameter("stitch",Vector2($Hae.position.x+$Hae.pivot_offset.x, $Gyeol.position.x+$Gyeol.pivot_offset.x))
    for mark in _marks:
        var die := mark.material as ShaderMaterial
        die.set_shader_parameter("paper",paper)
        die.set_shader_parameter("detail",paint >= 3)
        die.set_shader_parameter("richness",richness)
        die.set_shader_parameter("slope",material.get_shader_parameter("slope"))
        die.set_shader_parameter("half_band",material.get_shader_parameter("half_band"))
    if not paper:
        $Aperture.play()
    _step(0.0)
    show()
    set_process(true)


func _step(phase: float) -> void:
    var paper := _poses == 1
    var t := phase
    if not paper:
        # ‘해’에서 눈을 뜨기 시작하고 ‘결’에 맞춰 정지화와 같은 시선에 닿는다.
        var opening := (opening_pose + 0.5) / 24.0
        var gaze := (key_pose + 0.5) / 24.0
        if phase < left_at:
            t = remap(phase,0.0,left_at,0.0,opening)
        elif phase < right_at:
            t = remap(phase,left_at,right_at,opening,gaze)
        else:
            t = remap(phase,right_at,1.0,gaze,1.0)
    var i := mini(int(t * _poses),_poses - 1)
    var pose := key_pose if paper else roundi(23.0 * i / (_poses-1))
    if pose != _pose:
        material.set_shader_parameter("frame",pose)
        _pose = pose
    material.set_shader_parameter("phase",phase)
    var times := (Vector2.ONE * phase - _beats)*_length
    material.set_shader_parameter("beats",times)
    var ink := 1.0-smoothstep(0.782,0.848,phase)
    for j in _marks.size():
        var mark := _marks[j] as ColorRect
        mark.visible = times[j] >= (0.0 if paper else -0.051) and ink > 0.0
        if mark.visible:
            var die := mark.material as ShaderMaterial
            die.set_shader_parameter("age",times[j])
            die.set_shader_parameter("phase",phase)
            die.set_shader_parameter("opacity",ink)


func _process(delta: float) -> void:
    _elapsed += delta
    if _elapsed >= _length:
        finish()
        return
    var phase := _elapsed / _length
    _step(phase)
    for j in 2:
        if phase >= _beats[j] and (_played & (1 << j)) == 0:
            _played |= 1 << j
            _sounds[j].volume_db = _levels[j] - (5.0 if _poses == 1 else 0.0)
            _sounds[j].play()


func finish() -> void:
    if visible:
        cancel()
        finished.emit()


func cancel() -> void:
    $Aperture.stop()
    for sound in _sounds:
        sound.stop()
    hide()
    set_process(false)
