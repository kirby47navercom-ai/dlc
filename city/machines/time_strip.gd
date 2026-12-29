extends Control
## Ten minutes at the platform, one card per event. A card slides along the
## strip; the timetable and the stamped slip beside it decide where it belongs.
signal picked(card: int, minute: int)

const Pointer := preload("res://interface/keys/pointer.gd")
const Typeset := preload("res://interface/language/typeset.gd")
const LAST := 10
@export var numerals: Font
@export var face: Font
@export var cream := Color("fff9e9")
@export var brass := Color("e6b865")
@export var ink := Color("36261e")
@export var mint := Color("7af0d3")
@export_range(120.0,260.0,1.0) var card_width := 212.0
@export_range(30.0,60.0,1.0) var axis_height := 40.0
@export_range(20.0,90.0,1.0) var inset := 40.0
@export_range(14,30,1) var point_size := 23
var minutes := PackedInt32Array()
var names := PackedStringArray()
var selected := 0
## Set by the finishing tween: the matched cards light up and the wait is bracketed.
var matched := 0.0:
    set(value):
        matched = value
        queue_redraw()
## A step slides the selected card in from its last minute.
var slide := 0.0:
    set(value):
        slide = value
        queue_redraw()


func _ready() -> void:
    Pointer.enable(self, true)


func show_cards(labels: PackedStringArray, places: PackedInt32Array, focus: int) -> void:
    names = labels
    minutes = places
    selected = focus
    slide = 0.0
    queue_redraw()


func at(minute: float) -> float:
    return inset + (size.x - inset * 2.0) * minute / LAST


func card(index: int) -> Rect2:
    var height := (size.y - axis_height) / 4.0
    var x := at(minutes[index] + (slide if index == selected else 0.0)) - card_width * 0.5
    return Rect2(clampf(x, 0.0, size.x - card_width), axis_height + height * index + 5.0, card_width, height - 12.0)


func _notification(what: int) -> void:
    if what == NOTIFICATION_TRANSLATION_CHANGED:
        queue_redraw()


## A card is only picked up. Bare paper on its row also moves it to that minute.
func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and minutes.size() == 4:
        accept_event()
        var row := selected
        if event.position.y > axis_height:
            row = clampi(int((event.position.y - axis_height) / (size.y - axis_height) * 4.0), 0, 3)
        var held := card(row).has_point(event.position)
        picked.emit(row, minutes[row] if held else clampi(roundi((event.position.x - inset) / (size.x - inset * 2.0) * LAST), 0, LAST))


func _write(font: Font, copy: String, center: Vector2, width: float, px: int, tint: Color) -> void:
    px = Typeset.point_size(font, copy, width, px)
    var y := (font.get_ascent(px) - font.get_descent(px)) * 0.5
    draw_string(font, center + Vector2(-width * 0.5, y), copy, HORIZONTAL_ALIGNMENT_CENTER, width, px, tint)


func _draw() -> void:
    if minutes.size() != 4:
        return
    draw_line(Vector2(at(0) - 14, axis_height), Vector2(at(LAST) + 14, axis_height), brass, 3.0, true)
    for i in LAST + 1:
        var x := at(i)
        var major := i % 5 == 0
        draw_line(Vector2(x, axis_height - (9 if major else 5)), Vector2(x, size.y), Color(brass, 0.42 if major else 0.17), 1.6, true)
        _write(numerals, "10:%d" % (20 + i) if major else str(20 + i), Vector2(x, 15), 70 if major else 36, 21 if major else 17, cream if major else Color(cream, 0.72))
    for i in 4:
        var x := at(minutes[i] + (slide if i == selected else 0.0))
        draw_line(Vector2(x, axis_height), Vector2(x, card(i).position.y), Color(mint if matched > 0.0 else brass, 0.9 if i == selected else 0.5), 2.4, true)
    for i in 4:
        var box := card(i)
        var x := at(minutes[i] + (slide if i == selected else 0.0))
        var focused := i == selected
        var paper := cream if focused else Color("cbb58e")
        paper = paper.lerp(mint, matched * 0.72)
        draw_rect(Rect2(box.position + Vector2(3, 4), box.size), Color(0, 0, 0, 0.3))
        draw_rect(box, paper)
        if focused:
            draw_rect(box, brass, false, 3.0, true)
        # The brass notch stays on the exact minute when a card is held at the edge.
        draw_colored_polygon(PackedVector2Array([Vector2(x - 8, box.position.y), Vector2(x + 8, box.position.y), Vector2(x, box.position.y + 9)]), Color("a33829"))
        _write(face, tr(names[i]), box.get_center() + Vector2(0, 1), box.size.x - 16.0, point_size, ink)
    if matched > 0.0:
        var y := axis_height + 1
        draw_line(Vector2(at(minutes[0]), y), Vector2(lerpf(at(minutes[0]), at(minutes[2]), matched), y), mint, 6.0, true)
