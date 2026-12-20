extends RefCounted
## AtlasTexture.get_image() cannot blit a padded cell straight from a block-
## compressed sheet. Read the imported pixels once per sheet, then crop. The
## scene's margin and offset are applied by the measurement that needs them.
var _atlas: Texture2D
var _pixels: Image


func cell(texture: AtlasTexture) -> Image:
    if texture.atlas != _atlas:
        _atlas = texture.atlas
        _pixels = _atlas.get_image()
        if _pixels.is_compressed():
            var decoded := _pixels.decompress()
            assert(decoded == OK, "Could not read " + _atlas.resource_path)
        _pixels.convert(Image.FORMAT_RGBA8)
    return _pixels.get_region(texture.region)
