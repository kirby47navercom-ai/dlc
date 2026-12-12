extends Resource
## 대화지와 필름 판독기에서 같은 원화, 같은 잘림 범위를 참조한다.
@export var expressions: Array[Texture2D]
@export var guests: Dictionary
@export var wide_poses: Array[Texture2D]


func sticker_for(pose: Texture2D, source: ShaderMaterial, painted: bool) -> ShaderMaterial:
    var paper := source.duplicate() as ShaderMaterial
    if pose is AtlasTexture:
        var atlas := pose as AtlasTexture
        var rect := atlas.region
        var size := atlas.atlas.get_size()
        paper.set_shader_parameter("crop", Vector4(rect.position.x / size.x, rect.position.y / size.y,
                rect.size.x / size.x, rect.size.y / size.y))
    paper.set_shader_parameter("soft", pose in wide_poses)
    paper.set_shader_parameter("painted", painted)
    return paper
