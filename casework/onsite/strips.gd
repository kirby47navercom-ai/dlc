extends "res://casework/onsite/surface.gd"
## The distance between the evidence pins is measured on a single time axis.
var _linked_print := false
var _spool: Tween
@onready var film := $Film
@onready var _home: Vector2 = $Sketch.position


func _ready() -> void:
    $Needle.draw.connect(_paint)


func bind(instrument, research, calm: bool) -> void:
    super(instrument,research,calm)
    _linked_print = progress.proved("roller")
    linked = progress.proved("cups") or _linked_print
    for j in 2:
        var strip := film.get_child(j)
        strip.get_node("Name").write(tool.sample.labels[j])
        for i in tool.FRAMES:
            var cell := strip.get_node("Slots").get_child(i)
            cell.get_node("Name").write(tool.sample.labels[2+j*tool.FRAMES+i])
            cell.get_node("Art").texture = tool.sample.frames[i] if (j == 0) == (i < 3) else $Printer.texture if j else tool.sample.frames[0]
    $Sketch.position = _home


func link_caption() -> String:
    return "시쇄 대조" if _linked_print else "두 순간 엮기"


func action(code: int, dx: int, dy: int) -> bool:
    if code == KEY_Q and linked:
        # Use the already tested impression as a reference. The player still
        # has to identify the dispatch rather than the arrival at the roof.
        if _linked_print:
            var change: int = tool.sample.marks[1]
            if tool.parts[1] != change:
                tool.pin_sound(1,change)
            tool.focus = 0
        else:
            tool.pin_interval()
        return true
    return super(code,dx,dy)


func press(at: Vector2) -> int:
    for j in 2:
        var strip := film.get_child(j)
        var i := slot_at(strip.get_node("Slots"),at)
        if i >= 0:
            tool.pin_sound(j,i)
            return KEY_F
        if Pointer.contains(strip,at):
            tool.focus = j
            return KEY_W
    return 0


func refresh() -> void:
    for j in 2:
        var strip := film.get_child(j)
        strip.get_node("Name").add_theme_color_override("font_color", gold if tool.focus==j else paper)
        for i in tool.FRAMES:
            var cell := strip.get_node("Slots").get_child(i)
            cell.get_node("Frame").modulate = Color("ffd492") if i==tool.parts[2] else Color.WHITE
            cell.get_node("Pin").visible = tool.parts[j]==i
    if _spool:
        _spool.kill()
    var point := _home + Vector2(0,[32,32,4,-18,-37,-37][tool.parts[2]])
    if still:
        $Sketch.position = point
    else:
        _spool = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
        _spool.tween_property($Sketch,"position",point,response)
    $Needle.queue_redraw()


func close() -> void:
    if _spool:
        _spool.kill()
    super()


func notice() -> String:
    if tool.parts[0] < tool.FRAMES and tool.parts[1] < tool.FRAMES:
        var span: int = tool.parts[1] - tool.parts[0]
        if not span:
            return "두 핀이 같은 칸에 있다. 두 장치가 정말 동시에 움직였을까?"
        var line := "기송관이 %d칸 앞선다." if span > 0 else "윤전기가 %d칸 앞선다."
        return tr(line) % absi(span)
    if _linked_print:
        return "먼저 얻은 시쇄를 대면 활자가 바뀌기 시작한 순간에 핀이 꽂힌다."
    return "온실에서 배운 대조로 위쪽 한 칸과 바로 다음 아래 칸을 한 번에 묶는다." if linked else task


func objection() -> String:
    if tool.parts.has(tool.FRAMES):
        return "기송관과 윤전기에 핀을 하나씩 꽂는다."
    if tool.parts[0] >= tool.parts[1]:
        return "두 장면이 겹치거나 순서가 뒤집혔다. 도착과 발송을 구별한다."
    if tool.parts[0] != tool.sample.marks[0]:
        return "봉투가 관을 떠나는 순간을 다시 짚는다."
    return "호외가 나올 때는 이미 활자가 바뀌어 있었다."


func _paint() -> void:
    if not tool:
        return
    var canvas: Control = $Needle
    var ends := PackedVector2Array()
    for j in 2:
        var strip := film.get_child(j)
        var slots := strip.get_node("Slots")
        var cell: Control = slots.get_child(tool.parts[2])
        var base: Vector2 = strip.position + slots.position
        var focus := Rect2(base + cell.position,cell.size)
        if j==tool.focus:
            canvas.draw_rect(focus.grow(-4),red,false,3,true)
        if tool.parts[j] < tool.FRAMES:
            ends.append(base + slots.get_child(tool.parts[j]).position + Vector2(cell.size.x*.5,cell.size.y if j==0 else 0.))
    if ends.size()==2:
        canvas.draw_line(ends[0],ends[1],dark,6,true)
        canvas.draw_line(ends[0],ends[1],gold,3,true)
        for p in ends:
            canvas.draw_circle(p,6,red,true,-1,true)
            canvas.draw_circle(p,3,gold,true,-1,true)
