@tool
extends Control
## An insert lives in the tray only for the duration of a single experiment.
## The visible elements and their hit targets share the scene's coordinates.
const Typeset := preload("res://interface/language/typeset.gd")
@export var brass := Color("f9ce86")
@export var blue := Color("92eff2")
@export var black := Color("172f40")
@export var cream := Color("fff2d4")
@export var red := Color("a23d24")
@export var light := preload("res://art/shine.tres")
@export var face := preload("res://interface/press/body.tres")
@export var note := preload("res://interface/press/tag.tres")
@onready var ink: Control = $Ink
@onready var _prefs := get_tree().get_first_node_in_group(&"player_preferences")
var study
var sample: Resource
var impulse := 0.0


func _ready() -> void:
    ink.draw.connect(_draw_ink)


func display(current, stroke: float) -> void:
    study = current
    sample = study.sample
    _refresh()
    animate(stroke)


func animate(stroke: float) -> void:
    impulse = 0.0 if _prefs and _prefs.values.motion else stroke
    ink.queue_redraw()


func _notification(what: int) -> void:
    if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and study:
        _refresh()
        ink.queue_redraw()


func _draw_ink() -> void:
    if study: _paint()


func _refresh() -> void:
    pass


func _paint() -> void:
    pass


func hit(_at: Vector2) -> int:
    return KEY_NONE


func center(path: NodePath) -> Vector2:
    var node: Control = get_node(path)
    return rect(node).get_center()


func rect(node: Control) -> Rect2:
    return get_global_transform().affine_inverse() * node.get_global_transform() * Rect2(Vector2.ZERO,node.size)


func over(node: Control, at: Vector2) -> bool:
    return node.visible and rect(node).has_point(at)


func focus_box(area: Rect2, tint: Color, width := 3.0) -> void:
    ink.draw_rect(area,tint,false,width,true)
    ink.draw_line(area.position + Vector2(width,0),area.position + Vector2(width,area.size.y),tint,width,true)


func bolt(at: Vector2, radius := 5.0) -> void:
    ink.draw_circle(at+Vector2(0,2),radius+1,black,true,-1,true)
    ink.draw_circle(at,radius,brass,true,-1,true)
    ink.draw_line(at+Vector2(-.55,.55)*radius,at+Vector2(.55,-.55)*radius,black,1.5,true)


func glow(at: Vector2, radius: float, tint: Color) -> void:
    ink.draw_texture_rect(light,Rect2(at-Vector2.ONE*radius,Vector2.ONE*radius*2),false,tint)


func caption(copy: String, at: Vector2, width: float, px: int, tint: Color, font: Font = null) -> void:
    var letters := tr(copy,&"dial")
    if not font: font = face
    if _prefs:
        px += 2 * int(_prefs.values.type_size)
    px = Typeset.point_size(font,letters,width,px)
    var y := (font.get_ascent(px)-font.get_descent(px))*.5
    ink.draw_string(font,at+Vector2(-width*.5,y),letters,HORIZONTAL_ALIGNMENT_CENTER,width,px,tint)


func lamps(left: Control, right: Control, active: int) -> void:
    var a := rect(left)
    var b := rect(right)
    var start := Vector2(a.end.x,a.get_center().y)
    var end := Vector2(b.position.x,b.get_center().y)
    ink.draw_line(start,end,Color(cream,.65),2.0,true)
    var pos := start.lerp(end,[.5,.08,.92][active])
    glow(pos,33,brass)
    bolt(pos,8)
    if active:
        var chosen := a if active==1 else b
        var underline := chosen.get_center() + Vector2(0,chosen.size.y*.44)
        ink.draw_line(underline-Vector2(39,0),underline+Vector2(39,0),brass,2.5,true)
