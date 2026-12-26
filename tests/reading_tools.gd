extends "res://tests/automation.gd"
## Exercise the type setting inside an open investigation. Never re-enter a
## witness, clear an instrument or repurchase an item just to refit its copy.
const Kit = preload("res://reconstruction/devices/kit.gd")
const Debate = preload("res://reconstruction/argument.gd")
var prefs := preload("res://interface/front/preferences.gd").new()
var checks := 0
var shots := 0
var topic := ""
var hangul := RegEx.create_from_string("[가-힣]")


func inspect(area: Node) -> void:
    for label: Label in area.find_children("*","Label",true,false):
        if not label.is_visible_in_tree() or label.text.is_empty(): continue
        if not label.has_meta(&"reading_step") and label.get_parent().get_parent().name != &"Choices": continue
        var center := label.tr(label.text) if label.can_auto_translate() else label.text
        if prefs.values.locale == 1:
            check(hangul.search(center)==null,topic+" untranslated "+str(label.get_path())+" "+center)
        var face := label.get_theme_font("font")
        var px := label.get_theme_font_size("font_size")
        var n := label.get_line_count()
        var h := n * label.get_line_height() + (n-1) * label.get_theme_constant("line_spacing")
        var w := 0.0
        for row in center.split("\n"):
            w = maxf(w,face.get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)
        var ok := w <= label.size.x+1 and h <= label.size.y+1 and label.get_visible_line_count() == n
        check(ok,"%s %s @%d needs %.0f×%d within %s [%s]"%[topic,label.get_path(),px,w,h,label.size,center])
        checks += 1


func grow(label: Control) -> void:
    var prop := "normal_font_size" if label is RichTextLabel else "font_size"
    var points := PackedInt32Array()
    for step in [0,1,2,0,2]:
        prefs.change("type_size",step,false)
        var point := label.get_theme_font_size(prop)
        points.append(point)
        if label is RichTextLabel:
            check(label.get_content_height()<=label.size.y+1 and point==label.get_theme_font_size("bold_font_size"),"question fits")
    check(points[2]>points[0] and points[1]>=points[0] and points[2]>=points[1] and points[3]==points[0]
            and points[4]==points[2],"reversible growth "+str(label.get_path())+" "+str(points))


func picture(tag: String) -> void:
    if evidence_dir.is_empty(): return
    await frames(18)
    await snap("type_%d_%s"%[prefs.values.locale,tag])
    shots += 1


func tools() -> void:
    var sheet = city.growth.dossier
    sheet.open()
    sheet._unfold(sheet.View.LAB)
    var count := 0
    for folder in sheet.FILES.files:
        for card in folder.pages:
            for i in card.instruments.size():
                sheet.page = card
                var bench = sheet.Lab.new()
                bench.configure(card,i)
                sheet.model = bench
                sheet.spread.experiment(bench,0)
                var lab: Control = sheet.spread.lab
                if count == 0:
                    bench.adjust(1,0)
                    var partial: Dictionary = bench.snapshot()
                    grow(lab.get_node("Question"))
                    check(bench.snapshot() == partial, "setting does not move the apparatus")
                var notes := PackedStringArray()
                for level in (3 if bench.study else 4):
                    topic = "%s#%d help%d"%[card.id,i,level]
                    sheet.spread.update_device(bench,level)
                    inspect(lab)
                    if prefs.values.locale==1:
                        for command in sheet.spread.commands.get_children():
                            var action: Label=command.get_node("Caption")
                            if action.is_visible_in_tree():
                                check(not hangul.search(action.tr(action.text)),topic+" command "+action.text)
                    var note: String = lab.get_node("Memo").text
                    if not bench.study:
                        check(not note.is_empty() and note not in notes and note!=lab.get_node("Rule").text,topic+" new observation "+note)
                        notes.append(note)
                        if bench.network and level==1:
                            var tile: int=bench.network.inspect_cell()
                            check(tile in bench.network.travelled and bench.network.period(tile)>1,topic+" highlight live joint")
                    if level==1 and card.id=="ink" and i==1: await picture("lens")
                count += 1
    check(count==52,"all notebook stages")
    sheet._return_field()


func rooms() -> void:
    var drawer = city.reconstruction.bag
    drawer.appear(true)
    for i in 9:
        for j in 3:
            topic = "room%d.%d"%[i,j]
            var device = Kit.instrument(i,j)
            for level in 4:
                drawer.measure(device)
                if i==0 and j==0 and level==0:
                    grow(drawer.get_node("Choices/Pick1/Subject"))
                    grow(drawer.get_node("Page/Observation"))
                    await picture("room")
                inspect(drawer)
                if i==5 and j==1 and level==1:
                    device.input(KEY_S)
                    device.input(KEY_D)
                    drawer.measure(device)
                    await picture("correction")
                device.input(KEY_H)
        var debate = Debate.new()
        debate.open(Kit.file(i),i)
        for j in 3:
            topic = "debate%d.%d"%[i,j]
            drawer.debate(debate)
            inspect(drawer)
            debate.move(debate.choices().find([0,0,1][j])-debate.cursor)
            debate.submit()
    drawer.dismiss(true)


func desk() -> void:
    var board = city.growth.shop
    for item in city.state.upgrades:
        topic = item.id
        board.open(city.state,item.id)
        if item.id=="ANI_02":
            grow(board.get_node("Desk/Invest/Choice/Cost"))
            check(board._recommended==item.id,"settings preserve selection")
            await picture("desk")
        inspect(board.get_node("Desk"))
        if item.id == "SYS_OWL":
            check(item.response.is_empty(), "Otto does not speak before the winding")
        else:
            board._write_note(item.id,item.title)
            board.get_node("Banner").show()
            check(not item.response.is_empty() and board.get_node("Banner/Otto").visible,
                "a reply for " + item.id)
            inspect(board.get_node("Banner"))
    for item in city.state.badges:
        topic = item.id
        board.open(city.state,item.id,true)
        inspect(board.get_node("Desk"))
    board.hide()


func finale() -> void:
    var shot = city.last_proof
    shot.open(city,Callable())
    for i in 3:
        topic = "final%d"%i
        shot.book._load(i)
        shot._print()
        if i==0:
            grow(shot.get_node("Question"))
            grow(shot.get_node("Console/Print"))
            await picture("final")
        for point in shot._note.names.size():
            shot.book.point=point
            shot._refresh(shot.Result.MOVED)
            inspect(shot)
            if point<shot._note.wrong.size():
                shot._refresh(shot.Result.TRY_AGAIN)
                inspect(shot)
        for h in shot._note.hints.size():
            shot.book.hint=h+1
            shot._refresh(shot.Result.EXPLAIN)
            inspect(shot)
    shot._release()


func play() -> void:
    prefs.storage=file+".settings"
    prefs.use_window=false
    root.add_child(prefs)
    prefs.change("motion",1,false)
    for lang in 2:
        prefs.change("locale",lang,false)
        await station()
        for action in ["턱끈 대조","복원 조건","송장 판독"]:
            var cmd := tr("A / D   넘기기      F   의뢰장      E   "+action+"      Tab   닫기       B   업적")
            check((hangul.search(cmd)!=null)==(lang==0),"invoice action "+cmd)
        city.state.earn(500,2500)
        city.state.unlock_old(["GFX_01","GFX_02","UI_GUIDE","UI_LENS","SYS_INTER"])
        city.state.research.inherit_until(7)
        city.mark("asked")
        city.apply_growth()
        city._ask()
        var body: RichTextLabel = city.hud.card.get_node("Body")
        grow(body)
        check(city.hud._question_count==3,"witness card with followup")
        await picture("questions")
        city._field()
        await tools()
        await frames(24)
        await rooms()
        await desk()
        await finale()
        await unload()
        Slot.clear(file+".city")
    await drain_audio()
    prefs.free()
    print("Investigation text · %d labels, %d captures, %d failures"%[checks,shots,failures])
    quit(int(failures>0))
