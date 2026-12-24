extends Panel
## 배달 영수증에는 실제로 지급된 금액과 농담용 체면 점수를 구분해 적는다.
const Data = preload("res://growth/press/editions.tres")
const Paragraph := preload("res://interface/press/paragraph.gd")
@export_range(2.2,6.0) var hold_seconds := 3.3
@export_range(0.05,0.44) var fold_seconds := 0.18
var _fold: Tween
var _owner_game: Node
@onready var _home: Vector2 = position


func _ready() -> void:
    close()


func open(game: Node, grade: bool, elapsed: float, line: String) -> void:
    close()
    _owner_game = game
    $Time.text = "%.2f초" % elapsed
    $Cost.text = line
    game.hud.fit($Cost,815,24)
    _banter(grade)
    _score(100)
    game.hud.fit($Pride,281,28)
    show()
    set_process(true)
    _fold = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    var above: bool = game.hero.get_global_transform_with_canvas().origin.y < 448.0
    var anchor: Vector2 = _home if not above else Vector2(_home.x,900.0-_home.y-size.y)
    position = anchor
    _fold.tween_property(self,"position",anchor,fold_seconds).from(anchor + Vector2(0,60 if above else -60))
    _fold.tween_property(self,"modulate:a",1.0,fold_seconds).from(0.0)
    _fold.tween_property($Seal,"scale",Vector2.ONE,fold_seconds).from(Vector2.ONE * 1.6).set_delay(fold_seconds)
    if not grade:
        _fold.tween_method(_score,100,97,0.38).set_delay(0.45)
    _fold.chain().tween_interval(hold_seconds)
    _fold.chain().tween_property(self,"modulate:a",0.0,fold_seconds)
    _fold.chain().tween_callback(close)
    # Godot refuses new steps once a tween has started, so skip the entrance last.
    if game.hud.preferences and game.hud.preferences.values.motion:
        _fold.custom_step(fold_seconds*2)


func _banter(grade: bool) -> void:
    var remarks: String = Data.perfect if grade else Data.normal
    $Owl.text = Paragraph.balance($Owl,Data.short_line(remarks.get_slice("\n",0)),0.0,true)
    $Detective.text = Paragraph.balance($Detective,Data.short_line(remarks.get_slice("\n",1)),0.0,true)


func _score(value: int) -> void:
    $Pride.text = "부엉이 체면    %d / 100" % value


func _process(_delta: float) -> void:
    var feet: Vector2 = _owner_game.hero.get_global_transform_with_canvas().origin
    var in_way := get_rect().intersects(Rect2(feet - Vector2(94,179),Vector2(188,179)))
    if _owner_game.mode != _owner_game.Mode.FIELD or _owner_game.hud.notice.visible or in_way:
        close()


func close() -> void:
    if _fold:
        _fold.kill()
        _fold = null
    set_process(false)
    hide()
