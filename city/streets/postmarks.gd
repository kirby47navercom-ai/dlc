extends Node2D
## The post office exercise leaves a postmark beside unclaimed street
## records while the thermal lens is up. No persistent labels or new input.
@export_range(20, 58, 1) var radius := 39.0
@export var paper := Color("fff3d2")
@export var ink := Color("963022")
@export var shadow := Color("392e2b")
@export var seal: Texture2D
var locations := {}


func update_sites(game: Node) -> void:
    locations.clear()
    if game.thermal and game.state.PENCIL.learned(game.state.runs,"post"):
        for tag in game.record.RARE:
            if not tag.begins_with("%d:" % game.zone) or game.record.has(tag):
                continue
            var id: String = tag.get_slice(":",1)
            # Echoes are district-wide. There is no object at which to stamp them.
            if id == "echo":
                continue
            var point := game.points.get_node_or_null(NodePath(id)) as Node2D
            if point and point.visible:
                var image := point.get_node("Icon") as Node2D
                locations[id] = to_local(image.global_position) + $Offset.position
    visible = not locations.is_empty()
    queue_redraw()


func _draw() -> void:
    for point in locations.values():
        var center: Vector2 = point
        draw_set_transform(center,-.23)
        draw_circle(Vector2(2,3),radius+2,shadow,true,-1,true)
        draw_circle(Vector2.ZERO,radius,paper,true,-1,true)
        draw_texture_rect(seal,Rect2(-Vector2.ONE*radius,Vector2.ONE*radius*2),false,ink)
        var box := Rect2(Vector2(-.44,-.265)*radius,Vector2(.88,.53)*radius)
        draw_rect(box,ink,false,2.5,true)
        draw_polyline(PackedVector2Array([box.position,Vector2(0,.08)*radius,Vector2(box.end.x,box.position.y)]),ink,2.5,true)
        draw_set_transform(Vector2.ZERO)
