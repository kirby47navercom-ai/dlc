extends "res://casework/onsite/surface.gd"
## Only an actual hole transmits light. The gilt slit stays visible in monochrome.
@export_range(14,40,1) var radius := 31.0
@export_range(.25,.65,.01) var clip := .47
@export var original_pair := PackedInt32Array([0,3])
@export var pencil := Color("70eae5")
var tracing := false
var _flips: Array[Tween] = []
@onready var cards := $Cards


func _ready() -> void:
    $Sketch.draw.connect(_paint)
    _flips.resize(cards.get_child_count())
    for card in cards.get_children():
        card.set_meta("base",card.position.y)


func bind(instrument, research, calm: bool) -> void:
    super(instrument,research,calm)
    linked = progress.proved("strap")
    for i in cards.get_child_count():
        var card = cards.get_child(i)
        card.get_node("Item").texture = tool.sample.specimens[i]
        card.get_node("Name").write(tool.sample.labels[i])
        card.position.y = card.get_meta("base")
        card.get_node("Pin").visible = false


func link_caption() -> String:
    return "골목 두 장"


func replay_caption() -> String:
    return "앞빛" if tool.parts[0] == 2 else "뒷빛"


func action(code: int, dx: int, dy: int) -> bool:
    if code == KEY_Q and linked:
        tool.overlay_pair(original_pair)
        return true
    if code == KEY_R:
        tool.move(0,-1 if tool.parts[0] == 2 else 1)
        return true
    return super(code,dx,dy)


func press(at: Vector2) -> int:
    var chosen := slot_at(cards,at)
    if chosen < 0:
        return 0
    tool.focus = chosen
    tool.mark()
    return KEY_F


func refresh() -> void:
    for i in cards.get_child_count():
        var slip: Control = cards.get_child(i)
        var pin: TextureRect = slip.get_node("Pin")
        var checked := bool(tool.parts[1] & (1 << i))
        if pin.visible != checked:
            pin.visible = checked
            var y := float(slip.get_meta("base")) - (23 if checked else 0)
            if _flips[i]:
                _flips[i].kill()
            if still:
                slip.position.y = y
            else:
                _flips[i] = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
                _flips[i].tween_property(slip,"position:y",y,response)
                _flips[i].parallel().tween_method(_repaint,0.0,1.0,response)
        slip.get_node("Paper").modulate = Color("ffe19f") if i==tool.focus else Color.WHITE
    $Sketch.queue_redraw()


func close() -> void:
    for tween in _flips:
        if tween:
            tween.kill()
    super()


func _repaint(_amount: float) -> void:
    $Sketch.queue_redraw()


func notice() -> String:
    if not tool.parts[0]:
        return "의뢰장과 턱끈은 골목에서 맞춰 봤다. 두 장을 한꺼번에 가져올 수 있다."
    if tool.parts[2] != 3:
        return "앞빛으로 모서리를 살피고, 뒷빛으로 구멍을 가린다." if tool.parts[0]==1 else "앞에서도 비춰 잘린 모서리를 대조한다."
    if tool.pins() == 3:
        return "고른 세 장의 빛과 모서리가 모두 겹치는지 검증한다."
    return tr("포갠 여백   %d / 3    ·    빈 구멍으로 빛이 통한다.") % tool.pins()


func can_trace() -> bool:
    if not tracing or not tool or tool.parts[2] != 3 or tool.parts[0] != 2:
        return false
    for i in original_pair:
        if not tool.parts[1] & (1 << i):
            return false
    return true


func _paint() -> void:
    if not tool:
        return
    var canvas: Control = $Sketch
    var lamp: int = tool.parts[0]
    var overlap := can_trace()
    for i in cards.get_child_count():
        var slip := cards.get_child(i)
        canvas.draw_set_transform_matrix(slip.get_transform())
        var mark: int = tool.sample.marks[i]
        if i==tool.focus:
            canvas.draw_rect(Rect2(Vector2(8,8),slip.size-Vector2(16,16)),red,false,2.2,true)
        var back := lamp == 2
        var cut := -1 if mark==2 or not lamp else 1 if mark==6 else 0
        var midpoint := Vector2(slip.size.x*.5,186)
        if back:
            canvas.draw_rect(Rect2(midpoint-Vector2(89,38),Vector2(178,76)),dark)
        for side in [-1,1]:
            var p: Vector2 = midpoint+Vector2(side*radius*1.33,0)
            var path := PackedVector2Array()
            for n in 4:
                var ray := Vector2.UP.rotated(n*PI*.5)
                if n == cut and side == 1:
                    for d in [-1,1]:
                        path.append(p + ray.lerp(ray.rotated(d*PI*.5),clip)*radius)
                else:
                    path.append(p + ray*radius)
            if back and mark != 4:
                canvas.draw_colored_polygon(path, gold)
            path.append(path[0])
            canvas.draw_polyline(path, paper if back else dark if lamp else Color("987457"),3,true)
            # Project the cut on the request onto pinned paper. Never reveal
            # how a loose, unexamined slip compares to the original.
            if side == 1 and overlap and (tool.parts[1] & (1 << i)):
                var corner := p - Vector2(0,radius * (1.0 - clip))
                var d := Vector2(radius * clip + 8,0)
                canvas.draw_line(corner-d,corner+d,dark,7.0,true)
                canvas.draw_dashed_line(corner-d,corner+d,pencil,3.7,6.0)
    canvas.draw_set_transform(Vector2.ZERO)
