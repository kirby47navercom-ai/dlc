extends SceneTree
const Kit=preload("res://reconstruction/devices/kit.gd")
var faults:=0
var stations:=0
var parts:=0


func check(ok:bool,line:String) -> void:
    if not ok:
        faults+=1
        push_error("FAIL "+line)


func _initialize() -> void:
    _test.call_deferred()


func _test() -> void:
    for i in 9:
        var file:Resource=Kit.file(i)
        var scene:PackedScene=load(file.street)
        var room=scene.instantiate()
        root.add_child(room)
        await process_frame
        check(room.episode==i and room.stage_width>=3600,file.place)
        if room.resident:check(room.resident.poses!=null and room.resident.texture!=null,file.place+" actor")
        var goal:float=room.get_node("Start").position.y
        check(goal==room.get_node("Floor/Ground").position.y-75,file.place+" floor")
        for k in 3:
            stations+=1
            var node=room.station.get_child(k)
            check(node.position.y==goal and node.position.x<room.stage_width-200,file.place+" anchors")
            for j in range(k+1,3):
                check(absf(node.position.x-room.station.get_child(j).position.x)>2.0*room.reach,file.place+" collision")
            node.wind()
        for point in room.stages.get_children():
            parts+=1
            check(point.caption.length()>0 and point.position.y==goal,file.place+" route")
        for left in [0,room.stage_width*.5-800,room.stage_width-1600]:
            room.eye(left)
            var sky:Sprite2D=room.get_node("Horizon")
            check(sky.position.x<=left+.1 and sky.position.x+sky.texture.get_width()*sky.scale.x>=left+1599.9,file.place+" horizon")
        room.queue_free()
        await process_frame
    print("Investigation rooms · %d stations, %d steps, %d failures"%[stations,parts,faults])
    quit(1 if faults else 0)
