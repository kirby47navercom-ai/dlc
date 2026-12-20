extends Control
## 같은 종이와 펀치를 도입, 증거 제시, 수첩, 배달 완료 장면에서 공유한다.
## Letter는 대화 위에 뜨는 원위치다. Compare와 Archive로 다른 장면을 맞춘다.

enum Shot {NONE, OPEN, READ, CHOOSE, MATCH, DELIVER, RECEIPT, SIGNED}
@export_range(0.15, 1.0, 0.01) var unfold_seconds := 0.43
@export_range(0.15, 1.0, 0.01) var align_seconds := 0.60
@export_range(0.08, 0.4, 0.01) var ink_seconds := 0.17
@export var approach := Vector2(-187,-60)
@export var folded_at := Vector2(37, 74)
@onready var _normal: Transform2D = $Letter.transform
@onready var _pin: Transform2D = $Letter/Pin.transform
@onready var _paper: ShaderMaterial = $Letter/Sheet.material
@onready var _leather: ShaderMaterial = $Letter/Pin/Buckle.material
var shot := Shot.NONE
var _elapsed := 0.0
var _focus: Transform2D
var _sounded := false
var _moving := false
var _paint := true
var _printed_locale := ""


func _ready() -> void:
    # Print once per opening, including edits to the Writ scene. No viewport work between shots.
    $Print.render_target_update_mode = SubViewport.UPDATE_DISABLED
    $Letter/Shadow.material = _paper
    $Letter/Sheet.texture = $Print.get_texture()
    $Letter/Shadow.texture = $Letter/Sheet.texture
    cancel()


func _notification(what: int) -> void:
    if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and shot != Shot.NONE:
        if _printed_locale != TranslationServer.get_locale():
            _reprint()


func _reprint() -> void:
    # A visible sheet is a snapshot. Changing language while the game is
    # paused must update the ink without replaying the fold, sound or stamp.
    _printed_locale = TranslationServer.get_locale()
    $Print.render_target_update_mode = SubViewport.UPDATE_ONCE


func cancel() -> void:
    hide()
    set_process(false)
    shot = Shot.NONE
    $Print.render_target_update_mode = SubViewport.UPDATE_DISABLED
    for sound in [$Fold, $Click, $Stamp]:
        sound.stop()


func line(scene: StringName, number: int, state: RefCounted) -> void:
    var next := Shot.NONE
    match scene:
        &"arrival":
            if number in [2,3,4]:
                next = Shot.OPEN
        &"blank":
            if number == 3:
                next = Shot.OPEN
        &"press":
            if number in [2,3,4]:
                next = Shot.OPEN
        &"match":
            if number in [1,2]:
                next = Shot.MATCH
        &"receipt":
            if number in [1,2]:
                next = Shot.SIGNED
        &"repair":
            if number == 9:
                next = Shot.DELIVER
    if next != shot:
        present(next, state)


func archive(closed: bool, state: RefCounted) -> void:
    present(Shot.RECEIPT if closed else Shot.READ,state)


func choose(question: String, state: RefCounted) -> void:
    $Ask/Question.text = question
    present(Shot.CHOOSE, state)


func present(next: Shot, state: RefCounted) -> void:
    cancel()
    if next == Shot.NONE:
        return
    shot = next
    _elapsed = 0.0
    _sounded = false
    _moving = not state or state.has("UI_GUIDE")
    _paint = not state or state.has("GFX_01")
    _paper.set_shader_parameter("painted",_paint)
    _leather.set_shader_parameter("painted",_paint)
    _focus = _normal
    if shot == Shot.CHOOSE:
        _focus = $Compare.transform
    elif shot in [Shot.READ, Shot.RECEIPT]:
        _focus = $Archive.transform
    $Ask.visible = shot == Shot.CHOOSE or shot in [Shot.READ, Shot.RECEIPT]
    $Ask.position = Vector2(_focus.origin.x - 0.5*$Ask.size.x, 91 if shot == Shot.CHOOSE else 766)
    $Ask/Question.visible = shot == Shot.CHOOSE
    $Ask/Close.visible = shot in [Shot.READ, Shot.RECEIPT]
    $Letter/Backlight.hide()
    $Letter/Pin.visible = shot == Shot.MATCH
    $Letter/Imprint.visible = shot in [Shot.DELIVER, Shot.RECEIPT, Shot.SIGNED]
    $Letter/Imprint.modulate.a = 1
    $Letter/Imprint.scale = Vector2.ONE
    $Letter/Pin.transform = _pin
    _reprint()
    if _moving:
        $Fold.play()
    _sample(0.0 if _moving else 4.0)
    show()
    set_process(_moving)


func _sample(t: float) -> void:
    var fraction := clampf(t/unfold_seconds,0.0,1.0)
    var page := smoothstep(0.0,1.0,fraction)
    var weight := pow(1.0-fraction,3.0)
    $Letter.transform = _focus
    $Letter.position += folded_at * weight
    $Letter.rotation += 0.095 * weight
    $Letter.modulate.a = smoothstep(0.0,0.12,t)
    _paper.set_shader_parameter("opening",page)
    var glow := 0.0
    var end := unfold_seconds
    if shot == Shot.MATCH:
        end += align_seconds
        var phase := clampf((t-unfold_seconds)/align_seconds,0.0,1.0)
        var slide := 1.0-smoothstep(0.14,1.0,phase)
        $Letter/Pin.position = _pin.origin + approach * slide
        $Letter/Pin.rotation = _pin.get_rotation() - 0.285*slide
        $Letter/Pin.modulate.a = smoothstep(0.0,0.30,phase)
        if t >= end-0.162 and not _sounded and _moving:
            $Click.play()
            _sounded = true
        $Letter/Backlight.visible = phase >= 0.996
        glow = 1.0 - smoothstep(0.0,0.46,t-end) if phase >= 0.996 else 0.0
        end += 0.46
        _leather.set_shader_parameter("gleam",glow)
    elif shot == Shot.DELIVER:
        end += ink_seconds
        var press := smoothstep(unfold_seconds,end,t)
        $Letter/Imprint.modulate.a = press
        $Letter/Imprint.scale = Vector2.ONE*(lerpf(1.54,0.92,press)+0.08*smoothstep(end,end+0.09,t))
        if t >= end-0.02 and not _sounded and _moving:
            $Stamp.play()
            _sounded = true
        end += 0.10
    _paper.set_shader_parameter("gleam",glow)
    if t >= end:
        set_process(false)


func _process(delta: float) -> void:
    _elapsed += delta
    _sample(_elapsed)
