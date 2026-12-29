extends "res://tests/automation.gd"
const Mouse := preload("res://tests/pointer_input.gd")
## Read every scrap at its real width, then replay the same correction through the archive.
var sheet
var paper


func readable(root_node: Node) -> void:
    if root_node is Label and root_node.is_visible_in_tree():
        check(root_node.get_visible_line_count()==root_node.get_line_count(),"clipped note "+root_node.text)
        var size: int=root_node.get_theme_font_size("font_size")
        var font: Font=root_node.get_theme_font("font")
        var w: float=font.get_string_size(root_node.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
        if root_node.autowrap_mode==TextServer.AUTOWRAP_OFF:
            check(w<=root_node.size.x+1,"wide note "+root_node.text)
        else:
            var max_width: float=552.0 if root_node.get_parent()==paper else 419.0
            check(root_node.size.x<=max_width and root_node.get_line_count()<=2,"oversized "+root_node.text)
    for item in root_node.get_children():
        readable(item)


func click_at(control: Control) -> void:
    var event:=InputEventMouseButton.new()
    event.position=control.get_global_rect().get_center()
    event.button_index=MOUSE_BUTTON_LEFT
    event.pressed=true
    sheet.handle(event)
    await frames(3)


func drag_pin(source: Control, to: Vector2, lose_button := false) -> void:
    var press := InputEventMouseButton.new()
    press.button_index = MOUSE_BUTTON_LEFT
    press.pressed = true
    press.position = Mouse.center(source)
    root.push_input(press,true)
    await frames(2)
    var drag := InputEventMouseMotion.new()
    drag.button_mask = MOUSE_BUTTON_MASK_LEFT
    drag.position = press.position.lerp(to,0.5)
    root.push_input(drag,true)
    await frames(1)
    drag.position = to
    if lose_button:
        drag.button_mask = 0
    root.push_input(drag,true)
    await frames(1)
    press.pressed = false
    press.position = to
    root.push_input(press,true)
    await frames(2)


func pin_selection() -> void:
    var data=city.state.research
    for page in sheet.FILES.files[0].pages:
        data.prove(page.id)
    data.sealed&=~1
    sheet.ch=0
    sheet.choice=6
    sheet._entry()
    await frames(27)
    var board=sheet.board
    var theory: int = board.theory
    var corner := Vector2(1580,15)
    await Mouse.send(self,corner)
    check(board.theory == theory,"the margin cannot switch hypotheses")
    await Mouse.hit(sheet.spread.panel.get_node("Version"))
    check(board.theory == (theory+1)%3,"switch on the hypothesis itself")
    await tap(KEY_A)
    await tap(KEY_H)
    var help: Label = sheet.spread.panel.get_node("Help")
    check("1/3" in help.text and not "번째 카드" in help.text, "first hint is a question")
    await snap("board_first_hint")
    await tap()
    check("1/3" in help.text,"hint remains while choosing the evidence")
    await tap(KEY_H)
    check("2/3" in help.text,"narrow the type of evidence")
    await tap(KEY_R)
    check("2/3" in help.text,"R never gives the answer away")
    await tap(KEY_H)
    check("3/3" in help.text,"the third hint names the card")
    await tap()
    await tap()
    check(board.inking and board.target==0,"R1 is stable after the first wire")
    await tap()
    check(board.inking and board.wire(0)==0 and board.linked()==1,"one tap cannot steal a pin")
    await tap(KEY_S)
    await tap()
    check(board.wire(1)==1 and board.linked()==2,"movement cancels transfer")
    var rows: Control=sheet.spread.panel.get_node("Findings")
    await click_at(rows.get_child(0))
    check(board.inking and board.wire(0)==0,"first click previews a transfer")
    await click_at(rows.get_child(0))
    check(board.wire(2)==0 and board.wire(0)==-1,"second click deliberately moves the pin")
    await tap(KEY_X)
    check(board.wire(0)==0 and board.wire(2)==-1,"undo restores the displaced wire")
    var source: Control = sheet.spread.panel.get_node("Claims/Row2/Pin")
    var target := Mouse.center(rows.get_node("Row4/Pin"))
    await drag_pin(source,target,true)
    check(board.wire(2)==-1 and not sheet._drag.is_finite(),"outside release drops no pin")
    await drag_pin(source,corner)
    check(not board.inking and board.linked()==2,"empty drop cancels just this thread")
    await drag_pin(source,Mouse.center(rows.get_node("Row0/Pin")))
    check(board.replacing and board.wire(0)==0,"drag still needs consent to move an occupied pin")
    await Mouse.send(self,corner,MOUSE_BUTTON_RIGHT)
    check(sheet.view==sheet.View.BOARD and not board.inking and board.wire(0)==0,
            "right click keeps the board and cancels the preview")
    await drag_pin(source,target)
    check(board.wire(2)==4 and board.linked()==3,"drag between the two pins")
    await tap(KEY_ESCAPE)
    await frames(24)
    await tap()
    await frames(24)
    board = sheet.board
    check(board and board.linked()==3,"reopening the board restores the three threads")
    await tap(KEY_X)
    check(board.wire(2)==-1 and board.linked()==2,"drag undo leaves the first two threads intact")
    await tap(KEY_ESCAPE)
    await frames(20)
    await Mouse.send(self,Vector2(1490,12))
    check(sheet.visible and sheet.view==sheet.View.INDEX,"margin does not open a page")


func assemble(chapter: int) -> void:
    var data=city.state.research
    var title=sheet.FILES.files[chapter]
    for page in title.pages:
        data.prove(page.id)
    data.crossings.inherit(chapter)
    data.sealed&=~(1<<chapter)
    var solved=sheet.Board.new()
    solved.configure(title)
    solved.select_theory(solved.versions.find(title.supported))
    for i in 6:
        solved.anchor(i)
        solved.connect_to(solved.findings.find(solved.claims[i]))
    data.boards[str(chapter)]=solved.snapshot()
    sheet.ch=chapter
    sheet.choice=6
    sheet._entry()
    await frames(2)
    await tap(KEY_F)
    await frames(31)
    var edit=sheet.board.revision
    check(edit.stage==edit.Stage.OLD and not data.closed(chapter),"memory before correction")
    readable(paper)
    if chapter in [0,4]:
        await snap("reopen_"+str(chapter))
    await click_at(paper.get_node("Assumption"))
    check(edit.stage==edit.Stage.CUT,"cut with mouse")
    if chapter==4:
        await frames(3)
        await snap("reopen_snap")
    await tap(KEY_H)
    await frames(22)
    readable(paper)
    if chapter in [2,4]:
        await snap("reopen_hint_"+str(chapter))
    var first: int=edit.left.find(title.origin)
    var second: int=edit.right.find(title.evidence)
    await click_at(paper.papers[0].get_child(first))
    await tap(KEY_ESCAPE)
    check(sheet.view==sheet.View.INDEX,"put away")
    sheet._entry()
    await frames(23)
    edit=sheet.board.revision
    check(edit.stage==edit.Stage.CUT and edit.first==first and edit.side==1,"reopen to prior pin")
    await click_at(paper.papers[1].get_child(second))
    await frames(26)
    check(edit.stage==edit.Stage.PAIRED and not data.closed(chapter),"matched correction")
    await Mouse.send(self,Vector2(17,27))
    check(sheet.view==sheet.View.CORRECTION and not data.closed(chapter),"margin cannot report the case")
    readable(paper)
    if chapter in [0,4,6]:
        await snap("reopen_answer_"+str(chapter))
    await tap(KEY_ESCAPE)
    sheet._entry()
    check(sheet.board.revision.stage==edit.Stage.PAIRED,"restore revised sentence")
    await tap()
    check(data.closed(chapter),"reported after reading")
    for i in 18:
        if city.mode!=city.Mode.TALK:
            break
        await tap()
    await tap(KEY_N)
    sheet.ch=chapter
    sheet.choice=6
    sheet._entry()
    if chapter == 0:
        await frames(25)
        await Mouse.send(self,Vector2(1562,774))
        check(sheet.view==sheet.View.BOARD,"archive margin leaves the finished board open")
        await Mouse.hit(sheet.spread.panel.get_node("Help"))
    else:
        await tap(KEY_F)
    check(sheet.view==sheet.View.CORRECTION and sheet.board.revision.supported(),"archive")
    await tap()
    check(sheet.view==sheet.View.INDEX,"from archive to list")


func play() -> void:
    file="user://correction_%d_%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
    await station()
    sheet=city.growth.dossier
    paper=sheet.spread.revision
    await tap(KEY_N)
    await pin_selection()
    for i in 7:
        await assemble(i)
    await tap(KEY_ESCAPE)
    await unload()
    Slot.clear(file+".city")
    await drain_audio()
    print("Correction · 7 original notes, mouse pairing, save and archive · %d failures"%failures)
    quit(int(failures>0))
