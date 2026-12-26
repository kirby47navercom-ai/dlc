extends Panel
## 심문 중에만 물증 고리의 네 종이를 맡아 둔다. 취소, 재시도, 구역 변경 때 원래 물증을 돌려준다.
const Paragraph := preload("res://interface/press/paragraph.gd")
@export_range(.05,.45,.01,"suffix:s") var unfold := .21
@onready var _rest := position
@onready var _item_pos: Vector2 = $Specimen.position
var _ring: Control
var _episode: Node
var _mount: Tween
var _swap: Tween
var _art: Array[Texture2D] = []
var _strap: Material
var _slip: Control
var _commands: Vector2
var _moving := false
var _at := -1


func pinboard() -> Vector2:
    return _rest+$Pinboard.position


func present(episode: Node, ring: Control, moving: bool) -> void:
    put_away()
    _ring = ring
    _episode = episode
    var panel: Panel = _ring.get_node("RingKeys")
    _commands = panel.position
    var move: Vector2 = $Actions.position-$Pinboard.position+ring.pivot_offset-panel.get_rect().get_center()
    panel.position += move
    _ring.get_node("Instruction").position += move
    _moving = moving
    _at = -1
    $Header/Witness.write(episode.speaker)
    $Words.text = Paragraph.balance($Words,episode.challenge_claim.get_slice("|",1))
    _strap = ring.get_node("Slot1/Icon").material
    for i in 4:
        var frame: TextureRect = ring.get_node("Slot%d/Icon"%i)
        var id: String = episode.challenge_pages[i]
        _art.append(frame.texture)
        frame.material = ring.get_node("Slot0/Icon").material
        frame.texture = episode.files.page(id).art
        if id in ["time","cool"]:
            frame.texture = null
            _slip = ring.get_node("Slip")
            _slip.paper = id
            _slip.reparent(frame,false)
            _slip.show()
    show()
    if moving:
        _mount = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
        _mount.tween_property(self,"position",_rest,unfold).from(_rest+Vector2(-28,40))
        _mount.tween_property(self,"modulate:a",1.,unfold).from(.1)


func inspect(index: int) -> void:
    if _at==index:
        return
    _at = index
    var frame: TextureRect = _ring.get_node("Slot%d/Icon"%index)
    $Name.write(_episode.challenge_names[index])
    $Note.text = Paragraph.balance($Note,_episode.challenge_notes[index])
    $Specimen/Item.texture = frame.texture
    $Specimen/Paper.visible = not frame.texture
    if not frame.texture:
        $Specimen/Paper.paper = _episode.challenge_pages[index]
    if _swap:
        _swap.kill()
    if _moving:
        _swap = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
        _swap.tween_property($Specimen,"position",_item_pos,.15).from(_item_pos+Vector2(0,-13))


func put_away() -> void:
    if not _ring:
        return
    for tween in [_mount,_swap]:
        if tween:
            tween.kill()
    for i in _art.size():
        _ring.get_node("Slot%d/Icon"%i).texture = _art[i]
    _ring.get_node("Slot1/Icon").material = _strap
    _art.clear()
    if _slip:
        _slip.hide()
        _slip.reparent(_ring,false)
        _slip = null
    var panel: Panel = _ring.get_node("RingKeys")
    _ring.get_node("Instruction").position += _commands-panel.position
    panel.position = _commands
    _ring = null
    _episode = null
    position = _rest
    modulate.a = 1.0
    $Specimen.position = _item_pos
    hide()
