@tool
extends AnimatedSprite2D
## 해상도가 다른 원화를 섞어 쓸 때만 적용한다. AtlasTexture의 ink_scale은
## 원화 1px의 월드 크기다. 포즈의 너비나 포니테일이 차지하는 영역은 무관하다.

@onready var _base_scale := scale


func _ready() -> void:
    frame_changed.connect(_apply_scale)
    animation_changed.connect(_apply_scale)
    _apply_scale()


func _apply_scale() -> void:
    if not sprite_frames or not sprite_frames.has_animation(animation) or frame >= sprite_frames.get_frame_count(animation):
        return
    var drawing := sprite_frames.get_frame_texture(animation, frame)
    if not drawing or not drawing.has_meta(&"ink_scale"):
        scale = _base_scale
        return
    var unit: float = drawing.get_meta(&"ink_scale")
    scale = Vector2(unit, unit)
