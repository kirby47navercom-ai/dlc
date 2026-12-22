extends Node2D
## 책등을 따라 휘는 한 장. 앞면은 마지막으로 그린 지면, 뒷면은 실제 다음 지면이다.
signal motion_changed
@export_group("종이")
@export var print_size := Vector2i(1600, 900)
@export var extent := Vector2(679,760)
@export_range(0,16,.5) var gutter := 6.0
@export_range(0,2.4,.01) var curl := 1.58
@export_range(0,.92,.01) var twist := .45
@export_range(0,.55,.01) var opacity := .28
@export_group("넘김 시간")
@export_range(.12,.65,.01,"suffix:s") var normal := .32
@export_range(.14,.72,.01,"suffix:s") var index_time := .38
@export_range(.09,.25,.01,"suffix:s") var quick := .17
# Each surface renders only its owner's CanvasLayer. The curled page on layer 2
# never samples its own render target. Neither surface receives input.
@onready var cache: SubViewport = $LastSpread
@onready var _writer: SubViewport = $NextPrint
var _animation: Tween
var _last := -1
var _phase := 0.0
var _opening := -1
var _changed := -1
var reduced := false
var _preferences: Node


func _ready() -> void:
    hide()
    for surface in [cache,_writer]:
        RenderingServer.viewport_attach_canvas(surface.get_viewport_rid(),get_canvas())
    $Release.timeout.connect(_shrink)
    _preferences = get_tree().get_first_node_in_group(&"player_preferences")
    if _preferences:
        _preferences.changed.connect(_motion_setting)
        _motion_setting()


func _motion_setting() -> void:
    var next: bool = _preferences.values.motion != 0
    if reduced == next:
        return
    reduced = next
    if reduced:
        cancel()
        _shrink()
    elif _opening >= 0:
        prime()
    motion_changed.emit()


func _exit_tree() -> void:
    for surface in [cache,_writer]:
        RenderingServer.viewport_remove_canvas(surface.get_viewport_rid(),get_canvas())


func prime() -> void:
    # Enable only with an open, restored book. Keep the latest visible illustration.
    $Release.stop()
    _opening = Engine.get_frames_drawn()
    _changed = -1
    refresh()


func refresh() -> void:
    # Only ink changes need another draw, even with a 144 Hz display.
    if reduced or _opening < 0 or _writer.render_target_update_mode == SubViewport.UPDATE_ONCE:
        return
    if _writer.size != print_size:
        _writer.size = print_size
    _writer.render_target_update_mode = SubViewport.UPDATE_ONCE
    if not RenderingServer.frame_post_draw.is_connected(_dry):
        RenderingServer.frame_post_draw.connect(_dry, CONNECT_ONE_SHOT)


func _dry() -> void:
    # The server consumes UPDATE_ONCE. Keep the scene node's mode in sync.
    _writer.render_target_update_mode = SubViewport.UPDATE_DISABLED


func release() -> void:
    cancel()
    _writer.render_target_update_mode = SubViewport.UPDATE_DISABLED
    _opening = -1
    # Allow quick reopen and route changes to reuse the same pages.
    if _writer.size == print_size and $Release.is_stopped():
        $Release.start()


func _shrink() -> void:
    # Each 1600 x 900 target reserves color and depth even when disabled.
    # The next visible print restores the original resolution before drawing.
    for surface in [cache, _writer]:
        surface.render_target_update_mode = SubViewport.UPDATE_DISABLED
        surface.size = Vector2i(2, 2)


func _freeze() -> Texture2D:
    var frame := Engine.get_frames_drawn()
    if frame == _opening:
        # A command on the same frame as opening has no prior page to show yet.
        refresh()
        return _writer.get_texture()
    if frame != _changed:
        # Several keys in one frame must keep the same last *drawn* spread.
        _changed = frame
        var previous := cache
        cache = _writer
        _writer = previous
        cache.render_target_update_mode = SubViewport.UPDATE_DISABLED
        refresh()
    return cache.get_texture()


func cancel() -> void:
    if _animation:
        _animation.kill()
    _finish()
    $Rustle.stop()


func _finish() -> void:
    hide()
    for face in [$Leaf,$Reverse,$Under]:
        face.material.set_shader_parameter("previous", null)


func _bend(value: float) -> void:
    _phase = value
    for face in [$Leaf,$Reverse,$Under]:
        face.material.set_shader_parameter("phase",value)


func begin(direction: int, index: bool) -> void:
    if reduced:
        return
    var rapid := visible
    var frame := Engine.get_process_frames()
    if _animation:
        _animation.kill()
    _finish()
    var spread := _freeze()
    var seconds := quick if rapid else (index_time if index else normal)
    for surface in [$Leaf,$Reverse,$Under]:
        var ink: ShaderMaterial = surface.material
        ink.set_shader_parameter("spine",position)
        ink.set_shader_parameter("extent",extent)
        ink.set_shader_parameter("gutter",gutter)
        ink.set_shader_parameter("curl",curl * (.8 if index else 1.0))
        ink.set_shader_parameter("twist",twist)
        ink.set_shader_parameter("direction",float(signi(direction)))
        ink.set_shader_parameter("previous",spread)
    $Under.material.set_shader_parameter("opacity",opacity)
    _bend(0)
    show()
    if _last != frame:
        $Rustle.pitch_scale = 1.23 if rapid else (.88 if index else (1.014 if direction < 0 else 1.0))
        $Rustle.play()
    _last = frame
    _animation = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _animation.tween_method(_bend,0.0,1.0,seconds)
    _animation.tween_callback(_finish)
