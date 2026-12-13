extends SceneTree
const Drawer=preload("res://reconstruction/view/Drawer.tscn")
const Kit=preload("res://reconstruction/devices/kit.gd")
const Debate=preload("res://reconstruction/argument.gd")
const Logbook=preload("res://reconstruction/log.gd")
const Actions=preload("res://tests/reconstruction_inputs.gd")
var folder:=""
var drawer
var count:=0
var faults:=0


func _initialize() -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture-dir="):folder=arg.trim_prefix("--capture-dir=")
    _test.call_deferred()


func fail(why:String) -> void:
    faults+=1
    push_error("FAIL "+why)


func _bounds(id:String) -> void:
    for node in drawer.find_children("*","Label"):
        if not node.is_visible_in_tree(): continue
        var r:Rect2=node.get_global_rect()
        if not Rect2(0,0,1600,900).encloses(r):
            fail(id+" outside "+str(node.get_path()))
        if node.get_parent().get_parent().name==&"Choices" and r.end.x>922:
            fail(id+" choice overflow "+node.text)
        if node.get_parent().name==&"Page" or node.get_parent().name==&"Archive":
            if r.end.x>1519 or r.end.y>803:
                fail(id+" too long "+node.text)
            var f:Font=node.get_theme_font("font")
            var size:int=node.get_theme_font_size("font_size")
            if node.autowrap_mode==0 and f.get_string_size(node.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>r.size.x+2:
                fail(id+" clipped "+node.text)
    var keys:Control=drawer.get_node("Commands")
    if keys.get_global_rect().end.x>948:
        fail("keycaps "+id)


func snap(name:String) -> void:
    for j in 3:await process_frame
    _bounds(name)
    if not folder.is_empty():
        await RenderingServer.frame_post_draw
        var img:=root.get_texture().get_image()
        if img==null or img.save_png(folder.path_join("apparatus_"+name+".png"))!=OK:
            fail(name+" capture")
    count+=1


func _test() -> void:
    drawer=Drawer.instantiate()
    root.add_child(drawer)
    await process_frame
    drawer.appear(true)
    var logbook=Logbook.new()
    for i in 9:
        var account:Resource=Kit.file(i)
        drawer.invest(account,i,logbook,i%2)
        if i in [0,3,7]:await snap("choice"+str(i))
        for j in 3:
            var model=Kit.instrument(i,j)
            var route:=Actions.route(i,j)
            for step in range(0,route.size()-1):
                model.input(route[step])
            drawer.measure(model)
            await snap("%02d_%s"%[i,account.devices[j]])
            for h in 2:
                model.input(KEY_H)
                drawer.measure(model)
                _bounds(account.devices[j]+" hint")
        var debate=Debate.new()
        debate.open(account,i)
        for n in 3:
            drawer.debate(debate)
            if i==0 or (i in [2,5,8] and n==2):await snap("argument%d_%d"%[i,n])
            else:_bounds(account.headline)
            debate.move(debate.choices().find([0,0,1][n])-debate.cursor)
            debate.submit()
        drawer.debate(debate)
        if i in [1,6]:await snap("review"+str(i))
        if debate.challenge():
            drawer.debate(debate)
            await snap("cross"+str(i))
        logbook.inherit({Logbook.PAGES[i]:true})
    drawer.queue_free()
    await process_frame
    await process_frame
    print("Investigation kit · %d compositions, %d failures"%[count,faults])
    quit(1 if faults else 0)
