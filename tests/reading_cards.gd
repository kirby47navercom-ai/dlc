extends SceneTree
## Changing type size cannot alter the chosen pair or reread the case.
var prefs := preload("res://interface/front/preferences.gd").new()
var book := preload("res://city/book/Book.tscn").instantiate()
var story := preload("res://city/story/Story.tscn").instantiate()
var record := preload("res://city/record.gd").new()
var panel := preload("res://growth/redaction/Redaction.tscn").instantiate()
var folder := "user://cards_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
const PRINT := {"Number":19,"Code":27,"Time":25,"Memo":20}
var shots := 0
var checks := 0
var failures := 0


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        printerr("FAIL ",message)


func capture(tag: String) -> void:
    if DisplayServer.get_name()=="headless": return
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture-dir="):
            await RenderingServer.frame_post_draw
            var path := arg.trim_prefix("--capture-dir=").path_join("reading_"+tag+".png")
            check(root.get_texture().get_image().save_png(path)==OK,"capture "+tag)
            shots += 1


func line(label: Label, minimum := 16) -> void:
    var point := label.get_theme_font_size("font_size")
    var font := label.get_theme_font("font")
    var width := font.get_string_size(label.tr(label.text),HORIZONTAL_ALIGNMENT_LEFT,-1,point).x
    check(point>=minimum and width<=label.size.x+1 and font.get_height(point)<=label.size.y+1,
            "%s / %s at %d, %.1f in %s" % [label.get_path(),label.tr(label.text),point,width,label.size])


func thread_clear(slips: Control) -> void:
    for i in 2:
        var pin: Control = slips.get_node("Pin%d"%i)
        var title := "Memo" if i==0 else "Number"
        for col in 3:
            var slip: Control = slips._card(i,col)
            var label: Label = slip.get_node(title)
            var area: Rect2 = slip.get_transform() * label.get_rect()
            area.position += slip.get_parent().position
            check(not pin.get_rect().intersects(area),"no pin across "+title)
        var thread: Line2D = slips.get_node("Thread")
        check(thread.get_point_position(i*3).is_equal_approx(pin.get_rect().get_center()),"thread stays on pin")


func mail() -> void:
    panel.open(record.growth,1)
    check(panel.visible and panel.index==1,"mail opened after the first recovery")
    var slips := panel.get_node("Sheet/Slips")
    var order: Array = slips.orders.duplicate(true)
    slips._pick(0,1)
    slips._pick(1,2)
    panel.key(KEY_Q)
    for locale in [0,1]:
        prefs.change("locale",locale,false)
        for step in [0,1,2,0]:
            prefs.change("type_size",step,false)
            await process_frame
            check(slips.orders==order and slips.columns==Vector2i(1,2) and slips.row==1 and slips.magnify,
                    "no shuffled mail or lost inspection on resize")
            for label in ["Objective","Count","Reward"]:
                line(panel.get_node("Sheet/"+label))
            for i in 2:
                for j in 3:
                    var slip: Control = slips._card(i,j)
                    var number: int = slip.get_node("Code").text.to_int()
                    check(number in [1,2,3] and slip.get_node("Stamp/Print/Tube").text == str(number), "Tube mark matches printed code")
                    check(slip.get_node("Stamp/Tick").visible == (j == slips.columns[i]), "Only the pair has bookmarks")
                    var ref_code: String = slips._card(1,2).get_node("Code").text
                    var linked: bool = (j == 2 if i == 1 else slip.get_node("Code").text == ref_code)
                    check(slip.get_node("Stamp/Match").visible == linked, "Tracking follows the active tube only")
                    for part in PRINT:
                        line(slip.get_node(part),PRINT[part]+step)
                    check(slip.get_node("Code").get_rect().end.x <= slip.get_node("Stamp").position.x,"stamp clear")
                    check(slip.get_node("Memo").get_rect().end.y <= slip.size.y,"text remains inside slip")
            thread_clear(slips)
            if step==2: await capture("mail_"+str(locale))
    check(not slips._shift or not slips._shift.is_running(),"snap pins under reduced motion")
    prefs.change("motion",0,false)
    for destination in [0,2,1]:
        slips._pick(0,destination)
        slips._pick(1,destination)
        for tick in 16:
            await process_frame
            thread_clear(slips)
        for row in 2:
            var pin: Control = slips.get_node("Pin%d"%row)
            var card: Control = slips._card(row,destination)
            check(card.get_rect().grow_individual(0,32,0,32).has_point(pin.get_rect().get_center()),"attached to selected card")
    prefs.change("motion",1,false)
    panel.key(KEY_ESCAPE)


func cases() -> void:
    for locale in [0,1]:
        prefs.change("locale",locale,false)
        var larger := 0
        for district in 7:
            record.zone = district
            book.open(false,story,record,"M   노선도에서 유리 온실 선택")
            book._pair = 3
            book._focus_slots()
            for step in [0,1,2,0]:
                prefs.change("type_size",step,false)
                await process_frame
                check(book._pair==3 and book._at==district,"the pair stays on the same page")
                for slot in book._slots:
                    line(slot.get_node("Heading"))
                    var note: RichTextLabel = slot.get_node("Note")
                    var point := note.get_theme_font_size("normal_font_size")
                    check(note.get_content_height()<=note.size.y and note.get_content_width()<=note.size.x+1
                            and point==note.get_theme_font_size("bold_font_size"),"fit both weights "+note.text)
                    if step==0: check(point==22,"return to the scene size "+note.text)
                    if step==2 and point>22: larger+=1
                var connection: Label = book.get_node("Notes/Case/Connection")
                check(connection.get_visible_line_count()>=connection.get_line_count(),"fit joint "+connection.text)
                if step==2 and district in [1,5]:
                    await capture("notes_%d_%d"%[locale,district])
        check(larger>=8,"enlarge the majority of notes "+str(larger))


func transfer_slip() -> void:
    # Match live language switching, including labels on the hidden pages.
    var review := preload("res://casework/views/Review.tscn").instantiate()
    var reason := preload("res://casework/views/Reason.tscn").instantiate()
    for page in [review,reason]:
        page.hide()
        root.add_child(page)
    for locale in [0,1,0]:
        prefs.change("locale",locale,false)
        for slip in [review.get_node("Card/Transfer"),reason.get_node("Source/Transfer")]:
            for label in ["Destination","FirstTime","FirstLoad","SecondTime","SecondLoad"]:
                line(slip.get_node(label))
        line(review.get_node("Card/Signed/By"))
        for i in 3:
            line(reason.get_node("Directive/Order%d" % i))
    review.free()
    reason.free()


func run() -> void:
    if DirAccess.make_dir_absolute(folder)!=OK:
        quit(1)
        return
    prefs.storage = folder.path_join("testing.json")
    prefs.use_window = false
    root.add_child(prefs)
    transfer_slip()
    prefs.change("motion",1,false)
    record.level = 7
    for i in range(1,7):
        for flag in ["a","b","npc","won"]:
            record.mark("%d:%s"%[i,flag])
    record.growth.migrate_city(7,record.flags,0,0,1700)
    record.growth.claim_case(0)
    root.add_child(panel)
    await mail()
    var cipher = panel.get_node("Sheet/Cipher")
    cipher.start(record.growth,true)
    cipher.key(KEY_Q)
    cipher.key(KEY_R)
    cipher.key(KEY_UP)
    check(cipher.shown == [true,true] and cipher.get_node("Slip1/Fact0").visible and cipher._frames == [null,null],
            "Reduced motion reveals both clues without pending tweens")
    check(cipher._turns == [null,null,null] and cipher.get_node("Dial0/Value").position.y == cipher._digit_y,
            "Reduced motion keeps the digit on its baseline")
    panel.free()
    root.add_child(book)
    await cases()
    book.free()
    story.free()
    record.free()
    prefs.free()
    DirAccess.remove_absolute(folder)
    print("Reading cards · %d checks, %d captures, %d failures"%[checks,shots,failures])
    quit(int(failures>0))
