extends Node
## 간이 인쇄에서 정식 인쇄로 돌아오는 시점. 아래 레벨 이전이라도 관련 기능을 사면 먼저 복원된다.
@export_range(2, 8) var icon_level := 3
@export_range(2, 8) var frame_level := 4
@export_range(2, 8) var color_level := 4
@export_range(2, 8) var scene_level := 5
@export var graphite: Material
@export var stencil: Material
@export var colored: Material
@export var draft_page: StyleBox
@export var draft_cover: StyleBox

@onready var _heading_x: float = $"../Desk/Heading".position.x

var illustrated := false
var _clear := false
var _vivid := false
var _framed := true
var _styles: Array[Dictionary] = []
var _controls: Array[Control] = []
var _icons: Dictionary[Control, Material] = {}
var _last_print := -1


func _ready() -> void:
    register_sheet(get_parent())


func register_sheet(sheet: Node) -> void:
    # 편집기 원본과 흑백 시안을 한 번만 준비한다. 공유 스타일의 복제도 한 번이면 된다.
    _last_print = -1
    var plain := {}
    for control: Control in sheet.find_children("*", "Control"):
        if control.get_viewport() != get_viewport():
            continue # 비교용 현장에는 각자 복원 단계에 맞는 재질이 있다.
        if control is TextureRect:
            if control.name in [&"Icon", &"Postage", &"Otto"]:
                _icons[control] = control.material
            elif not control.material:
                _controls.append(control)
            continue
        _controls.append(control)
        for key in [&"panel", &"normal", &"pressed", &"hover", &"hover_pressed", &"disabled", &"fill", &"background"]:
            if not control.has_theme_stylebox_override(key):
                continue
            var original := control.get_theme_stylebox(key)
            if original is StyleBoxTexture and key == &"panel":
                plain[original] = draft_cover if control.name == &"Frame" else draft_page
            elif not original is StyleBoxFlat:
                continue
            elif not plain.has(original):
                var square := original.duplicate() as StyleBoxFlat
                square.set_corner_radius_all(0)
                square.shadow_size = 0
                square.anti_aliasing = false
                plain[original] = square
            _styles.append({"control": control, "key": key, "full": original, "plain": plain[original]})


func apply(state: RefCounted) -> void:
    var level: int = state.rank()
    var framed: bool = level >= frame_level or state.has("UI_GUIDE")
    var postage: bool = level >= icon_level or state.has("ECO_STAMP")
    var clear: bool = level >= icon_level or state.has("UI_LENS") or state.has("GFX_02")
    var vivid: bool = level >= color_level or state.has("GFX_01") or state.has("UI_GUIDE")
    illustrated = level >= scene_level or state.has("GFX_03")
    var map_art: bool = illustrated or state.has("UI_MAP")
    var quality := int(framed) + 2 * int(postage) + 4 * int(clear) + 8 * int(vivid) + 16 * int(illustrated) + 32 * int(map_art)
    if _last_print == quality:
        return
    if _framed != framed or (_last_print < 0 and not framed):
        for style in _styles:
            style.control.add_theme_stylebox_override(style.key, style.full if framed else style.plain)
    _last_print = quality
    _framed = framed
    _clear = clear
    _vivid = vivid
    for control in _controls:
        control.material = null if vivid else graphite
    for icon in _icons:
        icon.material = art_material(_icons[icon])
        if icon.name == &"Postage":
            icon.visible = postage
    $"../Desk/Crest".visible = framed
    $"../Desk/Heading".position.x = _heading_x if framed else $"../Desk/Crest".position.x + 18
    $"../Desk/Rivet0".visible = framed
    if has_node("../Desk/Invest"):
        $"../Desk/Invest/Tape".visible = framed
        $"../Desk/Invest/Tape2".visible = framed
        $"../Desk/Invest/Choice/Tape".visible = framed
        $"../Desk/Invest/Choice/Mount".visible = framed
    if has_node("../Desk/Badges"):
        $"../Desk/Badges/Reward/Mount".visible = framed
        $"../Desk/Badges/Reward/Illustration".visible = map_art
        $"../Desk/Badges/Reward/Draft".visible = not map_art


func art_material(original: Material) -> Material:
    if _clear:
        return original if _vivid else graphite
    return colored if _vivid else stencil
