extends Label
## Use the shaped glyphs after wrapping, including English and enlarged text.
## Line breaks selected by the scrapbook replace word spaces.
@export var graphite := Color("804328bd")
@export_range(1,4,.25) var thickness := 2.2
var _start := -1
var _end := -1


func compare(words: String) -> bool:
    _start = -1 if words.is_empty() else text.replace("\n"," ").find(words)
    _end = _start + words.length()
    queue_redraw()
    return _start >= 0


func strokes() -> Array[Rect2]:
    var strips: Array[Rect2] = []
    if _start < 0:
        return strips
    for i in range(_start,mini(_end,text.length())):
        var bounds := get_character_bounds(i)
        if not bounds.has_area() or text[i] in [" ","\n"]:
            continue
        if strips.is_empty() or absf(strips[-1].get_center().y - bounds.get_center().y) > bounds.size.y * .54:
            strips.append(bounds)
        else:
            strips[-1] = strips[-1].merge(bounds)
    return strips


func _draw() -> void:
    for strip in strokes():
        var y := strip.position.y + strip.size.y * .92
        var start := Vector2(strip.position.x-1,y)
        var end := Vector2(strip.end.x+1,y-.8)
        draw_polyline(PackedVector2Array([start, start.lerp(end,.61)+Vector2.DOWN, end]),graphite,thickness,true)
