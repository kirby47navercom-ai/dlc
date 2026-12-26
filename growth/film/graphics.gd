extends Control
## 실제 배경 원화와 복원 전후의 같은 구도를 비교한다. 비활성일 때 두 뷰포트 모두 멈춘다.
@export_range(.15,.7,.01) var ink_seconds := .45
@export_range(.1,.5,.01) var first_color := .31
@export var backdrop: Texture2D = preload("res://art/skyline.png")
@export var shade := Color("527fb1")
@export var sun := Color("ffe0a6")
@export var exposure: PackedScene
@onready var sheet: ShaderMaterial = $Window.material
var _before: SubViewport
var _after: SubViewport
var petals := true
var _age := 0.0
var _settle := false
var _waiting := false
var _color := false


func _ready() -> void:
    visibility_changed.connect(_on_visible)
    stop()


func _make_view(label: StringName) -> SubViewport:
    var view: SubViewport = exposure.instantiate()
    view.name = label
    add_child(view)
    return view


func _on_visible() -> void:
    if is_processing() and not is_visible_in_tree():
        stop()


func stop() -> void:
    set_process(false)
    for screen: SubViewport in [_before,_after]:
        if screen:
            screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
            screen.get_node("Study").stop()
    hide()


func show_change(shot: int, state, pair: bool, just_bought: bool, portrait: bool) -> void:
    var current: int = state.count_branch("GFX")
    var next := shot if pair else current
    var metal: bool = state.rank() >= 11
    var block: int = state.pixels()
    var target: int = state.CATALOG.pixels[next] if pair else block
    _age = 0.0
    _waiting = just_bought
    _settle = just_bought
    _color = pair and shot == 1
    if not _after:
        _after = _make_view(&"After")
        $Window.texture = _after.get_texture()
    if pair:
        if not _before:
            _before = _make_view(&"Before")
            sheet.set_shader_parameter("draft",_before.get_texture())
        # Without the street or a dialogue portrait the left print would be bare paper.
        var reference := 1 if current < 3 and not portrait and shot in [3,4,6] else shot
        $Before/Study.compose(reference,current,block,backdrop,shade,sun,metal,petals)
        # Before the corresponding upgrade, only the overlaid portraits can move.
        _before.render_target_update_mode = SubViewport.UPDATE_ONCE if current < shot else SubViewport.UPDATE_ALWAYS
    elif _before:
        $Before/Study.stop()
        _before.render_target_update_mode = SubViewport.UPDATE_DISABLED
    $After/Study.compose(shot,next,target,backdrop,shade,sun,metal,petals)
    _after.render_target_update_mode = SubViewport.UPDATE_ONCE if just_bought else SubViewport.UPDATE_ALWAYS
    sheet.set_shader_parameter("paired",pair)
    sheet.set_shader_parameter("spread",0.0 if just_bought else 1.0)
    sheet.set_shader_parameter("appear",0.0 if _color else 1.0)
    show()
    set_process(true)


## 오토가 대답하는 동안에는 첫 장만 찍는다. 대답을 건너뛰어도
## 작업대가 다시 보이는 순간부터 열차와 인쇄광이 함께 움직인다.
func develop() -> void:
    if not _waiting or not is_visible_in_tree():
        return
    _waiting = false
    _after.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _process(delta: float) -> void:
    if _waiting:
        return
    _age += delta
    $After/Study.pose(_age)
    if _color:
        sheet.set_shader_parameter("appear",minf(_age/first_color,1.0))
        _color = _age < first_color
    if _settle:
        var phase := minf(_age/ink_seconds,1.)
        sheet.set_shader_parameter("spread",phase)
        if phase >= 1.0:
            _settle = false
