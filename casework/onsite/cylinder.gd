extends "res://casework/onsite/surface.gd"
## A physical proof is kept beside the rotating press. The player can step
## backwards freely. Slower playback is a convenience, never a timing gate.
@export var stages := PackedStringArray(["인주 묻음","급지","원본 인쇄","덧인쇄","압착","배출"])
@export var original := PackedStringArray(["배달부","생존","수로로 탈출"])
@export var altered := PackedStringArray(["신원 미상","사고사","단순 사고 종결"])
@export var change_at := 3
@export_range(.04,.3,.01,"suffix:s") var impression := .12
var _sent := -1
var _last := -1
var _paper: Tween
var _turn: Tween
@onready var _home: Vector2 = $Print.position


func _ready() -> void:
    $Bolts.draw.connect(_draw_marks)
    var press: Sprite2D = $Wheel/Machine
    var frame: Vector2 = press.texture.get_size() / Vector2(press.hframes,press.vframes)
    press.scale = Vector2.ONE * minf($Wheel.size.x / frame.x,$Wheel.size.y / frame.y)


func bind(instrument, research, calm: bool) -> void:
    super(instrument,research,calm)
    linked = progress.proved("draft")
    _last = -1
    _sent = -1


func link_caption() -> String:
    return "교체 시점"


func action(code: int, dx: int, dy: int) -> bool:
    if code == KEY_Q and linked:
        tool.seek(change_at)
        return true
    return super(code,dx,dy)


func press(at: Vector2) -> int:
    var i := slot_at($Bed/Ticks,at)
    if i >= 0:
        tool.seek(i)
        return KEY_D
    if Pointer.contains($Wheel,at) or Pointer.contains($Print,at):
        tool.mark()
        return KEY_F
    if Pointer.contains($Bed/Speed,at):
        tool.focus = int(not tool.focus)
        return KEY_S
    if Pointer.contains($Bed,at):
        tool.running = not tool.running
        return KEY_R
    return 0


func refresh() -> void:
    var head: int = tool.parts[2]
    var pin: int = tool.parts[0]
    if _last != head:
        if _turn:
            _turn.kill()
        var frame := head*4
        if still or _last < 0:
            $Wheel/Machine.frame = frame
        else:
            _turn = create_tween().set_trans(Tween.TRANS_LINEAR)
            var from: int = $Wheel/Machine.frame
            var step := wrapi(frame-from,-12,12)
            _turn.tween_method(_turn_cylinder,from,from+step,response)
        _last = head
    var blank: bool = pin >= tool.FRAMES or tool.parts[1]!=pin
    $Bed/Speed.write("느리게" if tool.focus else "보통")
    $Bed/Stage.write(stages[head])
    $Bed/Counter.write("시쇄 대기" if blank else tr("시쇄    %02d") % (pin+1))
    $Print/Serial.write("시쇄 대기" if blank else stages[pin])
    for i in 3:
        var row: Label = $Print.get_node("Word%d" % i)
        var word := ""
        if not blank:
            if pin == 2 or (pin==1 and i==0) or (pin==3 and i<2):
                word = original[i]
            elif pin >= 4:
                word = altered[i]
        row.write(word)
        row.add_theme_color_override("font_color", red if pin>=4 else dark)
    if not still and pin != _sent and _sent >= 0 and not blank:
        if _paper:
            _paper.kill()
        _paper = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
        _paper.tween_property($Print,"position:y",_home.y,impression).from(_home.y-26)
    _sent = pin
    $Bolts.queue_redraw()


func _turn_cylinder(index: int) -> void:
    $Wheel/Machine.frame = posmod(index,24)


func close() -> void:
    if _paper:
        _paper.kill()
    if _turn:
        _turn.kill()
    $Print.position = _home
    super()


func notice() -> String:
    if tool.parts[0] < tool.FRAMES:
        if tool.solved():
            return "시쇄에 원문 세 칸이 남았다. 인쇄된 내용과 실제 생사는 따로 확인한다."
        return objection()
    if linked:
        return "초고에서 짚은 활자 교체 순간으로 곧장 돌려 볼 수 있다."
    return "두 겹으로 찍히기 직전, 활자 관찰로 선명한 순간이 길어진다."


func objection() -> String:
    match tool.parts[0]:
        6: return "손잡이를 당겨 지금 판면을 한 장 찍는다."
        0, 1: return "아직 찍히지 않은 칸이 있다. 급지 다음을 살핀다."
        3: return "마지막 칸에 두 번째 인주가 닿았다."
    return "바뀐 기사가 찍혔다. 원문이 남은 쪽으로 돌린다."


func _draw_marks() -> void:
    if not tool:
        return
    var canvas := $Bolts
    var active: int = tool.parts[2]
    for i in tool.FRAMES:
        var piece: Control = $Bed/Ticks.get_child(i)
        var c: Vector2 = $Bed.position + $Bed/Ticks.position + piece.position + piece.size*.5
        canvas.draw_arc(c,31,0,TAU,40,gold if i==active else Color(paper,.63),5 if i==active else 1.6,true)
        if i==active:
            canvas.draw_colored_polygon(PackedVector2Array([c+Vector2(-9,-43),c+Vector2(9,-43),c+Vector2(0,-31)]),gold)
        if i==tool.parts[0]:
            canvas.draw_circle(c + Vector2(0,31),7,red)
            canvas.draw_circle(c + Vector2(0,31),3,paper)
    canvas.draw_set_transform_matrix($Print.get_transform())
    for i in 3:
        var word: Label = $Print.get_node("Word%d" % i)
        var p := word.position + Vector2(0,word.size.y-3)
        canvas.draw_dashed_line(p,p+Vector2(word.size.x,0),Color(dark,.51),1.6,7.0)
        if word.text.is_empty():
            canvas.draw_dashed_line(p+Vector2(88,-21),p+Vector2(232,-21),Color(dark,.52),3,18)
        elif progress.proved("type") and _sent >= 4:
            canvas.draw_rect(word.get_rect().grow(-3),red,false,2,true)
            canvas.draw_rect(word.get_rect().grow(-7),Color(red,.5),false,1,true)
    canvas.draw_set_transform(Vector2.ZERO)
