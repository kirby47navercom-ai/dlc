extends SubViewport
## Keep the compiled aperture available after a single offscreen draw.
## The one-shot mode can still read as UPDATE_ONCE after the render pass.


func _ready() -> void:
    if DisplayServer.get_name()=="headless":
        _finish()
    else:
        RenderingServer.frame_post_draw.connect(_finish, CONNECT_ONE_SHOT)


func _finish() -> void:
    render_target_update_mode = UPDATE_DISABLED
