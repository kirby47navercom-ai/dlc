@tool
extends Node2D
## 월드만 촬영한다. 증거물 인화지, 대화창, 관측 눈금은 이 층 위에서 그린다.
@export_group("뷰포트에서 보기")
@export_enum("우체국", "중앙역", "주조소", "온실", "인쇄소", "운하", "의회 탑", "비 오던 문턱", "수첩 재연", "잔상") var example := 0
@export_range(0.,12.,.01,"suffix:s") var preview_time := 1.32
@export_range(0,7) var preview_grade := 7
@export var preview_clear := false
@export_group("촬영")
## 재구성 아홉 곳에서 쓸 Skylights 자식 순번. 하늘을 가린 방의 직사광은 낮춘다.
@export var room_lights: PackedInt32Array
@export_range(.1,1.2,.01,"suffix:s") var wind_time := .54
@export_range(.15,2.,.01,"suffix:s") var inspection_time := .94
@export_range(0.,1.,.01) var archive_density := .89
@export_range(0.,1.,.01) var trace_density := .79
@export_range(0.,1.,.01) var echo_density := .92
@export_range(0.,1.,.01) var echo_depth := .47
@export_range(0.,1.,.01) var paper_depth := .57
@onready var plate: ShaderMaterial = $Plate.material
var _game
var _rays: ShaderMaterial
var _echo: Sprite2D
var _zone := -1
var _grade := 0
var _day := false
var street_sun := 1.0
var _dusk := false
var _time := 0.
var _room_id := 0
var _age := 0.
var _blurring := 0.
var _cue := 0.
var _origin := Vector2.ZERO
var _tracking := false
var _proof := ""
var _lamp: Node
var _scale := 0.
var _sensitivity := -1.
var _dry := -1.
var _reduced := false
var _transfer := Vector2(.5,.72)
var _glint := 0.
var _close := 0.


func _ready() -> void:
    if Engine.is_editor_hint():
        # 2D 편집기에서 이 씬을 단독으로 열었을 때만 예시를 준비한다.
        var standalone := owner == null
        set_process(standalone)
        # 에디터용 원화와 밉맵은 저장할 리소스에 섞지 않는다.
        RenderingServer.canvas_item_set_visible($Capture.get_canvas_item(),false)
        RenderingServer.canvas_item_set_visible($Plate.get_canvas_item(),standalone)
        if standalone:
            plate = plate.duplicate()
            RenderingServer.canvas_item_set_material($Plate.get_canvas_item(),plate.get_rid())
            plate.set_shader_parameter("preview",true)
        return
    hide()
    set_process(false)


func configure(game, district: int, grade: int, progress) -> void:
    if _zone != district:
        _cue = 0.
    _game = game
    _zone = district
    _rays = game.get_node("Effects/Rays").material if district>=0 else null
    _echo = game.get_node("Echo") if district>=0 else null
    _grade = grade
    _day = progress != null and progress.research.proved("sun")
    _dusk = progress != null and progress.rank() >= 12 and progress.settings.get("dusk",false)
    _lamp = null
    visible = grade >= 3
    set_process(visible)
    if visible:
        _process(0.)
    else:
        _cue = 0.
        $Reel.stop()


func inspect(point: Vector2) -> void:
    if not visible: return
    _origin = point
    _cue = inspection_time


func handoff(uv: Vector2, distance: float, gleam: float) -> void:
    _transfer = uv
    _close = distance
    _glint = gleam


func _set_light(index: int, inside: bool, rain: float, reduced: bool, gentle: bool) -> void:
    var lamp := $Skylights.get_child(index)
    var shade := 1. - rain
    var sensitivity := .33 if gentle else 1.
    var exposure := clampf((_grade-2.)/5.,0.,1.) * (.58 if _dusk and not inside else 1.)
    if not inside:
        exposure *= street_sun
    if not Engine.is_editor_hint() and lamp == _lamp and _scale == exposure and _dry == shade \
            and _sensitivity == sensitivity and _reduced == reduced:
        return
    _dry = shade
    _reduced = reduced
    _lamp = lamp
    _scale = exposure
    _sensitivity = sensitivity
    var sunlight := (.68 if inside else 1.) * exposure if _grade >= 4 else 0.
    plate.set_shader_parameter("source",lamp.position/$Plate.size)
    plate.set_shader_parameter("lean",lamp.lean)
    plate.set_shader_parameter("warmth",lamp.tint)
    plate.set_shader_parameter("sensitivity",sensitivity)
    plate.set_shader_parameter("daylight",float(_day))
    plate.set_shader_parameter("light",sunlight*lamp.sun)
    plate.set_shader_parameter("glass",lamp.greenhouse if _grade>=6 else 0.)
    plate.set_shader_parameter("heat",0. if inside or reduced or _grade<6 else lamp.furnace)
    plate.set_shader_parameter("water",lamp.canal*exposure*shade)
    plate.set_shader_parameter("wet",rain*clampf((_grade-2.)/3.,0.,1.))


func _project(t: float, weight: float, start: float, holes: bool, reduced: bool) -> void:
    plate.set_shader_parameter("print_weight",weight*(.32 if reduced else 1.))
    plate.set_shader_parameter("leader",0. if reduced else start)
    plate.set_shader_parameter("reel_time",0. if reduced else t)
    plate.set_shader_parameter("perforation",float(holes))


func _process(delta: float) -> void:
    if Engine.is_editor_hint():
        _preview()
        return
    var prefs = _game.hud.preferences
    var reduced: bool = prefs != null and prefs.values.motion != 0
    var city := _zone>=0
    var gentle: bool = (prefs != null and prefs.values.soft_light != 0) or (city and _game.survey.quiet)
    var scene = _game.reconstruction if city else null
    var inside: bool = scene != null and scene.active and is_instance_valid(scene.room)
    var projection: bool = inside and scene.part == scene.Part.GLIMPSE
    # 열 감지의 청색 바탕과 읽을 신호에 따뜻한 햇빛이 묻지 않게 한다.
    visible = inside or not city or not _game.thermal
    var room: Node = scene.room if inside else null
    var echo: bool = city and not inside and _game.echo_left > 0.
    var key := room.get_instance_id() if room else 0
    if key != _room_id or echo != _tracking:
        $Reel.stop()
        if echo or projection or (inside and scene.replaying):
            if _game.state.rank()>=5 or _game.state.has("ECO_TOWN"):
                $Reel.play()
        _tracking = echo
        _room_id = key
        _lamp = null
        _age = 0.
        _cue = 0.
        _blurring = 0.
    var ray := maxi(0,_zone)
    var rain := 0.
    var film := 0.
    var strip := false
    var paper := false
    var opening := false
    if projection:
        ray = room.text.district
        film = trace_density
    elif inside:
        ray = room_lights[scene.episode]
        if room.memory:
            rain = room.memory.modulate.a
            opening = _grade>=6 and not reduced and rain>0. and rain<1.
            room.memory.material.set_shader_parameter("opening",opening)
            if opening:
                var lens: Marker2D = room.get_node("Instruments/Meeting/Lens")
                var source: Vector2 = lens.get_global_transform_with_canvas().origin/$Plate.size
                room.memory.material.set_shader_parameter("projector",source)
                plate.set_shader_parameter("projector",source)
            # 빗물 속 반사상은 카메라가 아니라 무대의 발밑을 기준으로 한다.
            var ground: Marker2D = room.get_node("Start")
            plate.set_shader_parameter("ground",ground.get_global_transform_with_canvas().origin.y/$Plate.size.y)
        paper = scene.still.visible
        strip = scene.replaying
        film = archive_density if strip else maxf(rain*.72,.48 if paper else .0)
    elif echo:
        if _game.film_paused and $Reel.playing: $Reel.stop()
        film = echo_density * smoothstep(0.,.14,_game.echo_left)
    _time += delta
    _age += delta
    var head: float = _game.replay_seconds-_game.echo_left if echo else _age
    var rolling: float = head if echo else _time
    var atmospheric := 0. if reduced else rolling
    if _rays:
        _rays.set_shader_parameter("shaft_time",atmospheric if _day else 0.)
        _rays.set_shader_parameter("strength_scale",.24 if gentle or echo else .74)
    _set_light(ray,inside,rain,reduced,gentle)
    plate.set_shader_parameter("opening",opening)
    _project(head,film*minf(1.,(_grade-2.)*.38),1.-smoothstep(.0,wind_time,head),strip,reduced)
    plate.set_shader_parameter("clock",atmospheric)
    plate.set_shader_parameter("playback",film if echo and not reduced else 0.)
    _blurring = move_toward(_blurring,paper_depth if paper else 0.,delta*3.)
    plate.set_shader_parameter("softness",0. if reduced else _blurring)
    _cue = maxf(0.,_cue-delta)
    var fresh := 1.-_cue/inspection_time
    var pulse := smoothstep(.0,.22,fresh)*(1.-smoothstep(.37,1.,fresh))
    var point := _transfer
    if _cue>0.:
        point = (get_viewport().canvas_transform*_origin)/$Plate.size
    var transfer: bool = inside and not projection and room.exchange != null and room.exchange.visible
    var depth := _close if transfer else pulse*.67
    if echo:
        var subject: Node2D = _game.projection
        if is_instance_valid(_game.impressions) and _game.impressions.is_visible_in_tree():
            subject=_game.impressions
        if is_instance_valid(subject) and subject.is_visible_in_tree():
            var exhibit: Marker2D = subject.get_node("Focus")
            point = exhibit.get_global_transform_with_canvas().origin/$Plate.size
            # The tableau spans two props and, at the station, a trail on
            # the pavement. Leave that whole plane sharp when inspecting it.
            depth = 0.0 if _game.film_paused else .14 * echo_depth * film
            plate.set_shader_parameter("playback",0.0 if _game.film_paused or reduced else film*.28)
        else:
            var middle := _echo.get_rect().get_center()
            point = _echo.get_global_transform_with_canvas()*middle/$Plate.size
            depth = echo_depth * film * smoothstep(0.,.26,head)
    plate.set_shader_parameter("focus",point)
    plate.set_shader_parameter("pull",0. if reduced else depth*_scale)
    plate.set_shader_parameter("contact",_glint if transfer and not reduced and not gentle else 0.)
    plate.set_shader_parameter("reflected",0. if reduced or gentle or echo else pulse)


func _preview() -> void:
    # 원본 재질은 인스펙터가 편집한다. 촬영용 복제본에 손으로 조절하는 값만 옮긴다.
    # 셰이더의 개별 파라미터를 고치거나 되돌릴 때는 changed 신호가 오지 않을 수 있다.
    var original: ShaderMaterial = $Plate.material
    for key in [&"bloom", &"cast", &"droplets", &"puddles", &"halide"]:
        var value = original.get_shader_parameter(key)
        if plate.get_shader_parameter(key) != value:
            plate.set_shader_parameter(key,value)
    var index: int = example if example<7 else [5,1,4][example-7]
    var path: String = $Skylights.get_child(index).example
    if example==7: path = "res://art/inquiry/rooms/doorstep.webp"
    if _proof != path:
        _proof = path
        var tex: Texture2D = load(path)
        if not tex: return
        var img := tex.get_image()
        if img.is_compressed():img.decompress()
        img.generate_mipmaps()
        plate.set_shader_parameter("proof",ImageTexture.create_from_image(img))
        var ratio: float = tex.get_size().aspect()/$Plate.size.aspect()
        plate.set_shader_parameter("proof_size",Vector2(minf(1.,1./ratio),minf(1.,ratio)))
    _grade = preview_grade
    _day = preview_clear
    _set_light(index,example==7,float(example==7),false,false)
    var density: float = [archive_density,echo_density][example-8] if example>=8 else 0.
    if example==7: density = .72
    density *= clampf((_grade-2.)*.38,0.,1.)
    _project(preview_time,density,1.-smoothstep(.0,wind_time,preview_time),example==8,false)
    plate.set_shader_parameter("playback",density if example==9 else 0.)
    plate.set_shader_parameter("pull",echo_depth*density if example==9 else 0.)
    plate.set_shader_parameter("clock",preview_time)
