extends Control
## 시각적인 금빛 길이와 실제 판정이 동일한 시간 비율을 쓴다. 1회 전송에 결과는 한 번만 낸다.
signal struck(caught: bool)
signal sound(id: StringName)
const Data = preload("res://growth/press/editions.tres")
@export_range(0.0,30.0) var arc := 11.0
@export_range(0.12,0.5) var impact_seconds := 0.23
@onready var start := Vector2($Rail.points[0])
@onready var end := Vector2($Rail.points[1])
@onready var instruction: String = $Prompt.text
var flying := false
var flight := 1.0
var window := 0.2
var left := 0.0
var wait := 0.0
var _penalty := 0.0
var _gold := false
var _impact: Tween


func _ready() -> void:
    $Hit.pressed.connect(strike)


func _gui_input(event: InputEvent) -> void:
    # Match key-down timing on both the moving stamp and the full paper strip.
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
        accept_event()
        strike()


func clear() -> void:
    flying = false
    if _impact: _impact.kill()
    $Fly.hide()
    $Seal.hide()
    $Hit.modulate = Color.WHITE
    $Gold.modulate.a = 0.71


func launch(duration: float, success: float, gap: float) -> void:
    clear()
    _penalty = 0
    _gold = false
    flight = maxf(duration,0.12)
    window = clampf(success,0.06,flight * 0.82)
    left = flight
    wait = gap
    flying = true
    $Gold.size.x = (end.x - start.x) * window / flight
    $Gold.position.x = end.x - $Gold.size.x
    $Fly.position = start - $Fly.size * 0.5
    $Fly.rotation = -0.13
    $Fly.show()
    $Hit/Guide.caption = "대기"
    $Hit.accessibility_name = $Hit/Guide.caption
    $Prompt.text = instruction


func tick(delta: float) -> void:
    if not flying:
        return
    if wait > 0:
        wait -= delta
        if wait > 0:
            return
        delta = -wait
    if _penalty > 0:
        _penalty -= delta
        if _penalty <= 0:
            $Hit.modulate = Color.WHITE
            $Prompt.text = instruction
    left = maxf(0,left-delta)
    var progress := 1 - left / flight
    $Fly.position = start.lerp(end,progress) - $Fly.size*0.5 - Vector2(0,arc*sin(PI*progress))
    $Fly.rotation = lerpf(-0.13,0.11,progress)
    if left <= 0:
        _land(false)
        return
    if not _gold and left <= window and _penalty <= 0.0:
        _gold = true
        $Hit/Guide.caption = "반사하기"
        $Hit.accessibility_name = $Hit/Guide.caption
        $Hit.modulate = Color(1.35,1.22,0.70)
        $Gold.modulate.a = 1.0
        $Prompt.text = "지금 받아친다."
        sound.emit(&"reveal")


func strike() -> void:
    if not flying or wait > 0 or _penalty > 0:
        return
    if not _gold:
        _penalty = Data.early_lock
        $Hit.modulate = Color(1.0,0.6,0.48)
        $Prompt.text = "조금 빠르다. 금빛 구간까지 기다린다."
        sound.emit(&"select")
        return
    _land(true)


func _land(caught: bool) -> void:
    flying = false
    $Fly.hide()
    $Hit/Guide.caption = "대기"
    $Hit.accessibility_name = $Hit/Guide.caption
    $Hit.modulate = Color.WHITE
    $Gold.modulate.a = 0.71
    $Seal.rotation = -0.1 if caught else 0.36
    $Seal.show()
    _impact = create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    _impact.tween_property($Seal,"scale",Vector2.ONE,impact_seconds).from(Vector2.ONE * 1.7)
    _impact.tween_property($Seal,"modulate:a",1.0,impact_seconds*0.6).from(0.0)
    struck.emit(caught)
