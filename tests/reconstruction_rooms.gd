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


func fits(label:Label,caption:String) -> void:
    var font:=label.get_theme_font("font")
    var width:=font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x
    check(width<=label.size.x,"wayfinding text exceeds its column: "+caption)


func _test() -> void:
    var scene_guide:=preload("res://reconstruction/Reconstruction.tscn").instantiate()
    root.add_child(scene_guide)
    var title:Label=scene_guide.get_node("Field/Way/Label")
    var metres:Label=scene_guide.get_node("Field/Way/Distance")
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
        fits(metres,"%d m"%ceili(room.stage_width/preload("res://growth/catalog.gd").METRE))
        for k in 3:
            stations+=1
            fits(title,file.stations[k])
            var node=room.station.get_child(k)
            var offset:float=node.get_node("Icon").position.x
            check(absf(offset)>=140.0 and absf(offset)<=room.reach,file.place+" separate stand and prop")
            for child in node.get_children():
                if child.name in [&"Shade",&"Bench"]:
                    check(is_equal_approx(child.position.x,offset),file.place+" contact shadow")
            check(node.position.y==goal and node.position.x<room.stage_width-200,file.place+" anchors")
            for j in range(k+1,3):
                check(absf(node.position.x-room.station.get_child(j).position.x)>2.0*room.reach,file.place+" collision")
            node.wind()
        for point in room.stages.get_children():
            parts+=1
            fits(title,point.caption)
            check(point.caption.length()>0 and point.position.y==goal,file.place+" route")
        if i in [4,5]:
            var feed:Node2D=room.feed
            check(not feed.visible,file.place+" no premature overprint")
            for n in 3:
                room.arrange(true,n,true)
                check(feed.phase==float(n),file.place+" direct checkpoint")
                var overprint:Sprite2D=feed.get_node("Plate/Slip/Print")
                check(feed.get_node("Plate/Old").visible==(i==5 and n>0),"Old impression kept on second feed")
                var marked:bool=n==2 if i==4 else n==0
                check((overprint.modulate.a>.5)==marked, file.place+" ink order")
            room.arrange(false,2,true)
            check(not feed.visible,file.place+" no extra handout")
        if i==6:
            room.arrange(false,0,true)
            check(not room.get_node("Tracks").visible and not room.station.get_child(2).visible, "No early tracks or belt")
            room.arrange(true,2,true)
            check(room.get_node("Tracks").get_child_count()==10 and room.station.get_child(2).visible, "One torn belt")
        if i==7:
            var glimpse:Node2D=room.get_node("Reflections")
            glimpse.mark(3,true)
            check(glimpse.clock<0.0 and not glimpse.crossing,"No blink when reloading")
            glimpse.mark(0,false)
            glimpse.mark(3,false)
            check(glimpse.clock==0.0 and glimpse.crossing,"Blink at the threshold")
            check(room.memory.material!=room.get_node("Horizon").material and room.memory.material.get_shader_parameter("rainfall")>0,"Rain inside the print")
        if i in [3,8]:
            check(room.projectors.size()==4,file.place+" four shutters")
            for k in 4:
                var aperture:Node2D=room.projectors[k]
                check(not aperture.visible,file.place+" no early reveal")
                check(aperture.fragment!=null and aperture.comparison==(i==3),file.place+" order")
            for n in room.stages.get_child_count()+1:
                room.arrange(true,n,true)
                if i==8:
                    check(room.awning.visible==(n==0) and room.awning.lifted==(n>0),file.place+" pulley")
                    check(room.awning.z_index>room.projectors[0].z_index,file.place+" paper behind cloth")
                for k in 4:
                    var aperture:Node2D=room.projectors[k]
                    var showing:bool=n>k+int(i==8)
                    check(aperture.visible==(i==3 or n>0),file.place+" stage "+str(n))
                    check(aperture.lifted==showing and aperture.get_node("Blind").visible!=showing,file.place+" shutter "+str(k))
            room.arrange(false,room.stages.get_child_count(),true)
            for aperture in room.projectors:check(not aperture.visible,file.place+" no dangling films")
        for left in [0,room.stage_width*.5-800,room.stage_width-1600]:
            room.eye(left)
            var sky:Sprite2D=room.get_node("Horizon")
            check(sky.position.x<=left+.1 and sky.position.x+sky.texture.get_width()*sky.scale.x>=left+1599.9,file.place+" horizon")
        room.queue_free()
        await process_frame
    scene_guide.free()
    print("Investigation rooms · %d stations, %d steps, %d failures"%[stations,parts,faults])
    quit(1 if faults else 0)
