extends Node
## 각 노드의 음량은 해당 트랙의 최대 음량이다. 두 층은 서로 독립적으로 이어진다.

@export_range(0.05, 3.0, 0.05) var transition_seconds := 0.85
@export_range(-30, 0, 0.5) var life_under_score_db := -5.0
@export_range(-28,0,.5) var listen_under_db:=-14.0
@export_range(-30,0,0.5) var archive_under_db := -16.0
## 같은 곡이 이만큼 돈 뒤 거리의 소리만 남긴다.
@export_range(1, 6, 1) var plays_before_rest := 2
@export_range(0, 180, 5, "suffix:s") var rest_seconds := 40.0
@export var districts := PackedStringArray([
    "Post", "Terminal", "Foundry", "Glasshouse", "Press", "Archive", "Sunloom", "Sunrise"
])

var _base: Dictionary[AudioStreamPlayer, float] = {}
var _fades: Dictionary[AudioStreamPlayer, Tween] = {}
var _cues: Dictionary[StringName, AudioStreamPlayer] = {}
var _index := -1
var _full := false
var _destination := -1
var _with_score := false
var _reading_names := false
var _clock := 0.0
var _resting := false
var _held := false
## 첫 철문과 중앙역의 생활음은 같은 녹음이다. 새 거리에서 한 번만 이어 받는다.
var arrival_position := 0.0


func _ready() -> void:
    set_physics_process(false)
    for layer in [$Score, $Life]:
        for track: AudioStreamPlayer in layer.get_children():
            _base[track] = track.volume_linear
    for effect: AudioStreamPlayer in $Cues.get_children():
        _cues[effect.name] = effect


# A street mounts after physics. Start its two looping streams on the next
# tick, after the first view, without holding up controls or the travel cue.
func _physics_process(_delta: float) -> void:
    visit(_destination, _with_score)


func _process(delta: float) -> void:
    if _index < 0 or not _full:
        return
    _clock += delta
    if _resting:
        if _clock >= rest_seconds:
            wake()
    elif not _held and rest_seconds > 0.0 and _clock >= plays_before_rest * _score().stream.get_length():
        _clock = 0.0
        _resting = true
        _crossfade(_score(), 0.0)


func _score() -> AudioStreamPlayer:
    return $Score.get_node(districts[_index])


## 새 단서를 얻으면 쉬던 곡이 바로 돌아온다.
func wake() -> void:
    if not _resting:
        return
    _clock = 0.0
    _resting = false
    _crossfade(_score(), _base[_score()] * (db_to_linear(archive_under_db) if _reading_names else 1.0))


## 심문, 방과 결전에서는 쉬지 않는다.
func hold(steady: bool) -> void:
    _held = steady
    if steady:
        wake()


func visit(index: int, full := true, arriving := false) -> void:
    if index < -1 or index >=  districts.size():
        push_warning("알 수 없는 음악 구역 번호 %d" % index)
        return
    set_physics_process(false)
    if index == _index and full == _full:
        return
    if arriving and index >= 0:
        _destination = index
        _with_score = full
        set_physics_process(true)
        return
    # A second trip can start before the first fade ends. Leave older
    # departures on their original clocks, unless we return to one.
    if _index >= 0 and _index != index:
        _crossfade($Score.get_node(districts[_index]), 0.0)
        _crossfade($Life.get_node(districts[_index]), 0.0)
    var carried := arrival_position if index == 1 and _index < 0 else 0.0
    arrival_position = 0.0
    if index != _index:
        _reading_names = false
    _index = index
    _full = full
    _clock = 0.0
    _resting = false
    if index < 0:
        return
    _mix(carried)


func _mix(carried := 0.0) -> void:
    var score: AudioStreamPlayer = $Score.get_node(districts[_index])
    var life: AudioStreamPlayer = $Life.get_node(districts[_index])
    var gain := db_to_linear(archive_under_db) if _reading_names else 1.0
    _crossfade(score, _base[score] * gain if _full and not _resting else 0.0)
    _crossfade(life, _base[life] * gain * (db_to_linear(life_under_score_db) if _full else 1.0), carried)


## 토비가 가족의 이름을 읽을 동안만 두 거리 트랙을 낮춘다.
## 마스터, 대화 효과음과 각 트랙의 재생 위치는 그대로 둔다.
func read_names(quiet: bool) -> void:
    if _reading_names == quiet:
        return
    if is_physics_processing():
        visit(_destination, _with_score)
    if _index < 0 or districts[_index] != "Archive":
        return
    _reading_names = quiet
    _mix()


# Only the two tower loops pass under glass. Never attenuate the input
# cue, stop a stream or overwrite either of the listener's volume settings.
func veil_tower(db: float) -> void:
    var bus := AudioServer.get_bus_index(&"UnderSeal")
    if bus < 0:return
    AudioServer.set_bus_volume_db(bus, db)
    # Close the filter with the volume instead of all at once.
    var filter := AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter
    if filter:filter.cutoff_hz = lerpf(16000.0, 1700.0, clampf(db / -10.0, 0.0, 1.0))
    $Score/Sunloom.bus = &"UnderSeal"


func silence_tower(covered: bool) -> void:
    $Score/Sunloom.bus = &"DistantMusic" if covered else &"Music"
    $Life/Sunloom.bus = &"MuffledLife" if covered else &"Effects"


func listen(isolate:bool) -> void:
    if is_physics_processing():
        visit(_destination, _with_score)
    if _index<0:return
    # 관측 중에만 현 구역의 생활 소리를 낮춘다. 설정과 전역 버스에는 손대지 않는다.
    var room:AudioStreamPlayer=$Life.get_node(districts[_index])
    var level:float=_base[room]*db_to_linear(life_under_score_db if _full else 0.)
    _crossfade(room,level*db_to_linear(listen_under_db if isolate else 0.))


func _crossfade(track: AudioStreamPlayer, level: float, offset := 0.0) -> void:
    if _fades.has(track):
        _fades[track].kill()
        _fades.erase(track)
    if not track.playing:
        if level == 0.0:
            return
        track.volume_linear = 0.0
        track.play(offset)
    var fade := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _fades[track] = fade
    fade.tween_property(track, "volume_linear", level, transition_seconds)
    if level == 0.0:
        fade.tween_callback(track.stop)
    fade.tween_callback(func() -> void: _fades.erase(track))


func cue(id: StringName) -> void:
    if _cues.has(id):
        _cues[id].play()
    elif id in $Resonance.SOUNDS:
        $Resonance.strike(id)


func weigh(difference: int) -> void:
    # 목표와의 차이가 클수록 같은 재료의 음높이가 올라간다.
    var force:=clampf(absf(difference)/9.0,0.0,1.0)
    $Resonance.strike(&"shell" if difference<0 else &"ingot" if difference>0 else &"timber",force)


func stop_all() -> void:
    _clock = 0.0
    _resting = false
    _reading_names = false
    silence_tower(false)
    set_physics_process(false)
    for fade: Tween in _fades.values():
        fade.kill()
    _fades.clear()
    $Resonance.stop()
    for track: AudioStreamPlayer in _base:
        track.stop()
        track.volume_linear = _base[track]
    for player: AudioStreamPlayer in _cues.values():
        player.stop()
    _index = -1
    _full = false
