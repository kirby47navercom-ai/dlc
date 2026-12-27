extends RefCounted
## Keep a hand-sized window separate from the last chosen preset. Fitting it
## to a smaller monitor never overwrites the player's original dimensions.
var bounds := Rect2i()
var maximized := false
var _applied := Rect2i()
const MIN_CLIENT := Vector2i(960,540)


static func decode(value: Variant) -> Rect2i:
    if not value is Array or value.size() != 4:
        return Rect2i()
    for n in value:
        if typeof(n) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(n) or n != int(n) or absf(n)>131072:
            return Rect2i()
    if value[2] < 320 or value[3] < 180 or value[2] > 32768 or value[3] > 32768:
        return Rect2i()
    return Rect2i(Vector2i(int(value[0]), int(value[1])), Vector2i(int(value[2]), int(value[3])).max(MIN_CLIENT))


func encode() -> Array:
    if not bounds.has_area(): return []
    return [bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y]


func remember(window: Window) -> bool:
    if window.mode not in [Window.MODE_MAXIMIZED,Window.MODE_WINDOWED]:
        return false
    var actual := Rect2i(window.position,window.size)
    var changed := maximized != (window.mode == Window.MODE_MAXIMIZED)
    maximized = window.mode == Window.MODE_MAXIMIZED
    if maximized or actual == _applied or actual.size.x < 320 or actual.size.y < 180:
        return changed
    # A move alone on the smaller monitor keeps a larger preferred size.
    if bounds.has_area() and actual.size == _applied.size:
        bounds.position = actual.position
    else:
        bounds = Rect2i(actual.position,actual.size.max(MIN_CLIENT))
    _applied = actual
    return true


func screen(fallback: int) -> int:
    if not bounds.has_area(): return fallback
    var best := 0
    var picked := fallback
    for i in DisplayServer.get_screen_count():
        var overlap := bounds.intersection(DisplayServer.screen_get_usable_rect(i)).get_area()
        if overlap > best:
            picked = i
            best = overlap
    return picked


static func minimum(area: Rect2i, decorated: bool) -> Vector2i:
    var space := area.size - (Vector2i(16,44) if decorated else Vector2i.ZERO)
    var scale := minf(1.0, minf(float(space.x)/MIN_CLIENT.x, float(space.y)/MIN_CLIENT.y))
    return Vector2i(Vector2(MIN_CLIENT)*scale).max(Vector2i.ONE)


static func fit(area: Rect2i, requested: Rect2i, decorated: bool) -> Rect2i:
    # Window.position is the client origin. Leave room for the Windows caption.
    var inner := area.grow_individual(-8,-36,-8,-8) if decorated else area
    var size := requested.size
    var factor := minf(1.0,minf(float(inner.size.x)/size.x,float(inner.size.y)/size.y))
    size = Vector2i(Vector2(size)*factor).max(minimum(area,decorated))
    var point := requested.position
    if not area.intersects(requested):
        point = area.position + (area.size - size)/2
    return Rect2i(point.clamp(inner.position,inner.end-size),size)


func apply(window: Window, mode: int, preset: Vector2i) -> void:
    var monitor := screen(window.current_screen)
    if mode == 2:
        window.min_size = Vector2i.ZERO
        if window.current_screen != monitor:
            window.current_screen = monitor
        window.mode = Window.MODE_FULLSCREEN
        return
    var area := DisplayServer.screen_get_usable_rect(monitor)
    window.mode = Window.MODE_WINDOWED
    window.borderless = mode == 1
    window.min_size = minimum(area,mode == 0)
    var target := bounds if bounds.has_area() else Rect2i(area.position+(area.size-preset)/2,preset)
    target = fit(area,target,mode==0)
    window.size = target.size
    window.position = target.position
    _applied = Rect2i(window.position,window.size)
    if maximized:
        window.mode = Window.MODE_MAXIMIZED
