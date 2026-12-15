extends Node2D
## 배우와 펀치의 그림 크기는 그대로 두고 한 대의 카메라와 배경의 초점만 바꾼다.
@export_range(0.,1.,.01) var far_blur := .85
@export var restored := PackedFloat32Array([0.,.36,.60,.83,1.])
@onready var horizon: ShaderMaterial = $"../../Horizon".material
@onready var shots := [$Listen,$Coat,$Punch,$Reply]
var _camera: Camera2D
var _optics: Node
var _preferences: Node
var _wide := Vector2.ZERO
var _start := Vector2.ZERO
var _zoom := 1.
var _elapsed := 0.
var _depth := 0.
var _from_depth := 0.
var _gain := 0.
var _moving := false
var _focus := Vector2.ZERO
var _from_focus := Vector2.ZERO


func prepare(game, level: int) -> void:
    _camera = game.hero.get_node("Follow")
    _preferences = game.hud.preferences
    _optics = game.get_node("PixelLayer/Optics")
    _wide = _camera.get_screen_center_position()
    _gain = restored[level]
    _focus = $Listen.global_position


func _place(centre: Vector2, zoom: float) -> void:
    var half := get_viewport_rect().size * .5 / zoom
    var left := Vector2(_camera.limit_left,_camera.limit_top) + half
    var right := Vector2(_camera.limit_right,_camera.limit_bottom) - half
    # Camera2D는 한계에 닿은 뒤 offset을 더한다. 이전 줄의 이동량이 누적되지 않게 한다.
    _camera.zoom = Vector2.ONE * zoom
    _camera.offset = Vector2.ZERO
    _camera.force_update_scroll()
    _camera.offset = centre.clamp(left,right) - _camera.get_screen_center_position()
    _camera.force_update_scroll()


func follow(beat: int, changed: bool, delta: float, gleam: float) -> void:
    var moving: bool = _gain > 0. and (not _preferences or not _preferences.values.motion)
    if not moving:
        if _moving:
            _place(_wide,1.)
            horizon.set_shader_parameter("defocus",0.)
            _depth = 0.
        _optics.handoff(Vector2.ZERO,0.,0.)
        _moving = false
        return
    var target = shots[beat]
    if changed or not _moving:
        _elapsed = 0.
        _start = _camera.get_screen_center_position()
        _zoom = _camera.zoom.x
        _from_depth = _depth
        _from_focus = _focus
    _moving = true
    var end: float = target.linger + target.duration
    if _elapsed <= end:
        _elapsed += delta
        var u := smoothstep(target.linger,end,_elapsed)
        var lens := lerpf(1.,target.zoom,_gain)
        var half := get_viewport_rect().size * .5
        var frame_centre: Vector2 = target.global_position - Vector2(0,target.screen_y-half.y)/target.zoom
        _place(_start.lerp(_wide.lerp(frame_centre,_gain),u),lerpf(_zoom,lens,u))
        _focus = _from_focus.lerp(target.global_position,u)
        _depth = lerpf(_from_depth,target.depth*_gain,u)
        horizon.set_shader_parameter("defocus",_depth * far_blur if _optics.visible else 0.)
    var point: Vector2 = $Punch.global_position if gleam>0. else _focus
    _optics.handoff(get_canvas_transform()*point/get_viewport_rect().size,_depth,gleam*_gain)
