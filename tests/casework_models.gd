extends SceneTree
## 모든 수사 자료를 버튼 조작으로 풀고, 흔들어 본 뒤 중간 데이터를 불러와 이어 푼다.
const FILES = preload("res://casework/files.tres")
const State = preload("res://growth/state.gd")
const Lab = preload("res://casework/models/bench.gd")
const Steps=preload("res://tests/observation_steps.gd")
var studies:=0
const Board = preload("res://casework/models/board.gd")
var errors := 0
var count := 0
var kinds := {}
var state := State.new()
var samples := 0
var prefix := ""


func check(ok: bool, label: String) -> void:
    if not ok:
        errors+=1
        printerr("FAIL ",prefix," ",label)


func replay(model) -> void:
    var data: Dictionary = model.snapshot()
    var from_disk = JSON.parse_string(JSON.stringify(data))
    var fresh := Lab.new()
    fresh.configure(model.page,model.slot)
    check(fresh.resume(from_disk),"resume")
    check(JSON.stringify(fresh.snapshot())==JSON.stringify(data),"exact restoration")
    var bad := data.duplicate(true)
    bad.values[0] = "3"
    check(not fresh.resume(bad),"malformed saved dial")
    check(JSON.stringify(fresh.snapshot())==JSON.stringify(data),"bad input erased a measurement")
    samples+=1


## 네 조각의 순서와 뒤집기, 한 시료의 대기·좌·우를 각각 모두 확인한다.
func count_arrangements(s, index:=0, used:=0) -> int:
    if index==s.parts.size():
        return int(s.solved())
    var total:=0
    if s.sample.kind=="clock":
        for piece in 4:
            if used&(1<<piece): continue
            for flip in [0,4]:
                s.parts[index]=piece|flip
                total+=count_arrangements(s,index+1,used|(1<<piece))
    else:
        for side in 3:
            if s.sample.rule[1]==1 and side==1: continue
            s.parts[index]=side
            total+=count_arrangements(s,index+1)
    return total


func inspect(lab) -> void:
    studies+=1
    var s=lab.study
    var source: String=s.sample.source
    if source.is_empty():
        check([lab.page.id,s.sample.kind] in [["hat","magnet"],["strap","overlay"]],"only the two physical finds require no earlier proof")
    else:
        check(state.research.proved(source) and (FILES.district(source)<FILES.district(lab.page.id) or source in lab.page.prior),"unrestored sense")
    if lab.page.id=="bridge":
        var probe=lab.study.get_script().new(s.sample)
        var untouched=probe.snapshot(lab.slot)
        if lab.kind=="pipe":
            for mask in 32:
                for i in 5:
                    if mask & (1<<i):
                        probe.focus=i
                        probe.mark()
                check(not probe.solved(),"compare both layers before submitting")
                probe.move(0,1)
                check(probe.solved()==(mask==11),"two steps and the long span %d"%mask)
                check(probe.restore(untouched),"fresh tracing paper")
        else:
            for choice in 4:
                for i in 2:
                    if choice & (1<<i):
                        probe.focus=i
                        probe.mark()
                check(not probe.solved() and probe.send(),"send the letter by hand")
                check(probe.rests()==[2,3,2,5][choice] and probe.solved()==(choice==3),"first obstruction %d"%choice)
                check(probe.restore(untouched),"relay reset")
        if lab.kind!="pipe":
            var older:Dictionary=untouched.duplicate(true)
            older.values=[1,0]
            check(probe.restore(older) and probe.stop()==5 and not probe.solved() and probe.send() and probe.solved(),"an older save keeps its relays")
            check(probe.restore(untouched),"relay reset")
        var invalid:Dictionary=untouched.duplicate(true)
        invalid.values[1]=32 if lab.kind=="pipe" else 2
        check(not probe.restore(invalid) and probe.snapshot(lab.slot)==untouched,"ignore corrupt canal mask")
    if lab.kind=="film":
        check(s.sample.labels.size()==14 and s.sample.frames.size()==6 and not s.sample.frames.has(null),"six illustrated moments on both strips")
    var legacy=Lab.new()
    legacy.configure(lab.page,lab.slot,true)
    legacy.adjust(1,0)
    var original: Dictionary=legacy.snapshot()
    var loaded=Lab.new()
    loaded.configure(lab.page,lab.slot)
    check(loaded.resume(JSON.parse_string(JSON.stringify(original))) and not loaded.study,"old experiment in progress")
    check(loaded.snapshot()==original,"do not change the old dials")
    if s.sample.previous:
        var plate=Lab.new()
        plate.configure(lab.page,lab.slot)
        plate.study=Lab.Inspection.new(s.sample.previous)
        plate.adjust(1,0)
        plate.action()
        var current=Lab.new()
        current.configure(lab.page,lab.slot)
        var broken: Dictionary=plate.snapshot()
        broken.values[1]=63
        check(not current.resume(broken) and current.study.sample==s.sample,"a bad saved plate cannot replace the new tool")
        check(current.resume(plate.snapshot()) and current.snapshot()==plate.snapshot(),"old plate settings survive upgrading")
        check(current.resume(lab.snapshot()) and current.snapshot()==lab.snapshot(),"a different slot can resume the new tool")
    check(not s.feedback().is_empty(),"concrete retry hint")
    if lab.kind=="film" and lab.page.id in ["loop","reverse"]:
        var duplicate_lab=Lab.new()
        duplicate_lab.configure(lab.page,lab.slot)
        var other: String = "cart_film" if lab.page.id=="loop" else "boots_film"
        for letter in Steps.STEPS[other]:
            Steps.press(duplicate_lab,letter.unicode_at(0) as Key)
        check(not duplicate_lab.solved(),"another case cannot solve this film "+lab.page.id)
        if lab.page.id=="loop":
            duplicate_lab.study.seek(5)
            duplicate_lab.action()
            check(duplicate_lab.study.parts[1]==0,"the splice wraps at the end of the reel")
    for key in Steps.keys(lab):
        var old: Dictionary=lab.snapshot()
        var n:int=s.history.size()
        Steps.press(lab,key)
        if n<s.history.size():
            lab.undo()
            check(lab.snapshot()==old,"undo")
            Steps.press(lab,key)
        replay(lab)
    check(lab.solved(),"no physical solution")
    var full: Dictionary=lab.snapshot()
    var bad:=full.duplicate(true)
    bad.values[0]=63 if lab.kind!="stamp" else 3
    check(not lab.resume(bad) and lab.snapshot()==full,"reject out of range samples")
    bad=full.duplicate(true)
    bad.focus=s.rows()
    check(not lab.resume(bad) and lab.snapshot()==full,"reject out of bounds focus")
    bad=full.duplicate(true)
    bad.sample="wrong"
    check(not lab.resume(bad) and lab.snapshot()==full,"reject another instrument")
    if lab.page.id=="strap":
        var matches:=0
        for x in 5:
            for y in 3:
                for nick in 2:
                    s.parts=PackedInt32Array([x,y,nick])
                    matches+=int(lab.solved())
        check(matches==1 and lab.resume(full),"unique pitch, height and cut corner")
    elif lab.page.id=="weight":
        if lab.kind=="balance":
            var older:=full.duplicate(true)
            older.values=[5,3]
            check(lab.resume(older) and s.predicted(0)==1 and s.predicted(1)==0 and s.predicted(2)==2,"an older save keeps its tested loads")
            check(lab.resume(full),"restore the finished comparison")
        for mask in (1<<s.rows()):
            s.parts[0]=mask
            check(lab.solved()==(mask==(1<<s.rows())-1),"comparison needs every control")
        check(lab.resume(full),"restore completed load comparison")
    elif lab.page.id=="mold":
        var matches:=0
        for probe in 3:
            for at in 3:
                for flipped in 2:
                    s.parts=PackedInt32Array([probe,1,at,flipped,0])
                    if s._valid(s.parts,at):
                        check(s.sample.rule[probe]==5,"take the casting from the hot groove")
                        matches+=int(lab.solved())
        check(matches==1 and lab.resume(full),"only the inverted tracing fits")
    elif lab.page.id=="cool":
        var matches:=0
        for a in 4:
            for b in 4:
                for c in 4:
                    for d in 4:
                        s.parts=PackedInt32Array([a,b,c,d,4])
                        if s._valid(s.parts,0) and lab.solved():
                            check([a,b,c,d]==[1,3,0,2],"cooling, trough, reheating and residual heat")
                            matches+=1
        check(matches==1 and lab.resume(full),"one uninterrupted temperature chart")
    elif lab.page.id=="replace":
        var matches:=0
        for id in 3:
            for caption in 4:
                s.parts=PackedInt32Array([id,caption])
                matches+=int(lab.solved())
        check(matches==1 and lab.resume(full) and s.load_on(1)==8 and s.load_on(2)==8,"one audit at 8kg")
    elif lab.page.id=="rails":
        var matches:=0
        for line in 3:
            for tags in 8:
                s.parts=PackedInt32Array([line,1,tags,0])
                if s._valid(s.parts,0):
                    check(s.sample.rule[line]==0,"only a continuous track opens the slip")
                    matches+=int(lab.solved())
        check(matches==1 and lab.resume(full),"one handwriting comparison")
    elif lab.kind=="order":
        var matches:=0
        for a in 4:
            for b in 4:
                for c in 4:
                    for d in 4:
                        s.parts=PackedInt32Array([a,b,c,d])
                        if s._valid(s.parts,0): matches+=int(lab.solved())
        check(matches==1 and lab.resume(full),"a single causal sequence")
    elif s.sample.kind in Lab.Postal.KINDS:
        var matches:=0
        match s.sample.kind:
            "magnet","address":
                for spot in 3:
                    s.focus=spot
                    s.parts=PackedInt32Array([0,0])
                    check(not s.solved(),"reading requires contact, not cursor position")
                    s.mark()
                    matches+=int(lab.solved())
                var phantom:=full.duplicate(true)
                phantom.values=[1,0]
                check(not lab.resume(phantom),"cannot magnify an unexamined spot")
            "lamps":
                for a in 5:
                    for b in 5:
                        s.parts=PackedInt32Array([a,b])
                        matches+=int(lab.solved())
            "joints":
                for mask in 8:
                    s.parts=PackedInt32Array([mask&1,(mask>>1)&1,(mask>>2)&1])
                    check(lab.solved()==(s.pressure()==2),"gauge agrees with air reaching outlet")
                    matches+=int(lab.solved())
            "pulse":
                for live in 2:
                    for wire in 2:
                        s.parts=PackedInt32Array([live,0])
                        s.contact(wire)
                        matches+=int(lab.solved())
                var phantom:=full.duplicate(true)
                phantom.values=[0,2]
                check(not lab.resume(phantom),"cannot choose a live contact without sending the capsule")
        check(matches==1,"one physical observation consistent with the proof")
        check(lab.resume(full),"restore after testing the manifold")
    elif s.sample.kind=="watch":
        var matches:=0
        for hand in s.watch_choices(0):
            for why in s.watch_choices(1):
                s.parts=PackedInt32Array([hand,why,0])
                check(not lab.solved(),"cannot guess before checking the winding")
                s.parts[2]=1
                matches+=int(lab.solved())
        check(matches==1,"one time and cause consistent with the evidence")
        check(lab.resume(full),"restore after inspecting both sides")
    elif s.sample.kind=="stencil":
        var matches:=0
        for stencil in 2:
            for pos in 3:
                for printed in 2:
                    s.parts=PackedInt32Array([stencil,pos,printed])
                    matches+=int(lab.solved())
        check(matches==1 and s.sample.marks[2]==lab.page.samples[0].rule[0],"one print matches the recovered writing")
        check(lab.resume(full),"restore after enumerating proofs")
    elif s.sample.kind=="sextant":
        var matches:=0
        for vent in s.sample.rule[0]:
            for dome in s.sample.rule[0]:
                for locks in 4:
                    s.parts=PackedInt32Array([vent,dome,locks])
                    matches+=int(lab.solved())
        check(matches==1 and s.sample.marks[0]!=s.sample.marks[1],"only one pair of locked sights follows the rays")
        check(lab.resume(full),"restore after sighting both beams")
    elif lab.kind=="spectrum":
        var matches:=0
        for a in s.travel(0)+1:
            for b in s.travel(1)+1:
                for flip in 4:
                    s.parts=PackedInt32Array([a,b,flip])
                    matches+=int(lab.solved())
        check(matches==1,"unique light projection")
        check(lab.resume(full),"restore after enumerating light")
    elif lab.kind in ["balance","clock"]:
        var count_allowed:=2 if lab.kind=="balance" and s.sample.rule[1]==2 else 1
        check(count_arrangements(s)==count_allowed,"unambiguous reconstruction except mirrored cups")
        check(lab.resume(full),"restore after enumerating combinations")
    elif lab.kind=="stamp":
        var valid:=0
        for lamps in [0,1,2,3]:
            for pin_mask in 64:
                s.parts=PackedInt32Array([1 if lamps==3 else lamps,pin_mask,lamps])
                valid+=int(lab.solved())
        check(valid==1,"no rubbing without both lamp directions")
        if lab.page.id in ["lead","ticket"]:
            for i in 6:
                var match_value:=1 if lab.page.id=="lead" else 3
                check((s.sample.marks[i]==match_value)==bool(s.sample.rule[0]&(1<<i)),"all and only visibly supported choices")
        if lab.page.id=="iron":
            for i in 6:
                check((s.sample.marks[i]==3)==bool(s.sample.rule[0]&(1<<i)),"new filings and long grooves required together")
        if s.sample.face=="punch":
            var light := 0
            for i in 6:
                if s.sample.marks[i]==5: light |= 1<<i
            check(light==41 and s.sample.rule[0]==light,"the cut upper tips pass light, the ink does not")
            var item: Resource = lab.page
            for exact in ["의뢰장","턱끈","초고","윗귀"]:
                check(exact not in item.question+item.opening+" ".join(item.captions),"no list of matching margins")
        if s.sample.face=="notches":
            var mask := 0
            for index in 6:
                if s.sample.marks[index]==1 and s.sample.rule[index+1]>=0:
                    mask |= 1 << index
            check(mask==s.sample.rule[0] and mask==37,"take only double arcs with a wedge, including old pin sets")
            check(preload("res://casework/observations/rubbing.gd").angles()==PackedInt32Array([1,2,3]),"rubbing preserves old terrace stops")
        check(lab.resume(full),"restore after enumerating rubbings")
    elif lab.kind=="film":
        var valid:=0
        for top in 7:
            for bottom in 7:
                s.parts=PackedInt32Array([top,bottom,0])
                valid+=int(lab.solved())
        check(valid==1,"unique frame pair independent of playback")
        check(lab.resume(full),"restore after enumerating film pins")
        if s.sample.face=="handoff":
            var old_film := full.duplicate(true)
            old_film.focus=1
            old_film.values=[2,4,1]
            check(lab.resume(old_film) and s.slip()==0 and lab.solved(),"resume correct pins from the old chase")
            old_film.values=[5,4,0]
            check(lab.resume(old_film) and s.slip()==1 and not lab.solved(),"10:27 did not coincide")
            check(lab.resume(full) and lab.solved(),"restore relay recording")


func solve(lab) -> void:
    if lab.study:
        inspect(lab)
    elif lab.network:
        var board = lab.network
        for i in board.path.size():
            var cell: int = board.path[i]
            var into: int = board._side(board.path[i-1],cell) if i>0 else 0
            var out: int = board._side(cell,board.path[i+1]) if i+1<board.path.size() else 0
            check(into>=0 and out>=0,"pipe gap")
            for step in 9:
                var from: Vector2i = board.cell(lab.focus)
                var aim: Vector2i = board.cell(cell)
                if from==aim:
                    break
                lab.adjust(signi(aim.x-from.x),signi(aim.y-from.y))
            for attempt in 4:
                if board.turn(cell,into)==out:
                    break
                lab.action()
            if i==4:
                replay(lab)
        check(board.lit==3 and board.exit_side==0,"three registers and the correct outlet")
    elif lab.kind=="overlay":
        for layer in range(lab.values.size()/3):
            for axis in 2:
                var start: int = lab.values[3*layer+axis]
                for tick in absi(4-start):
                    var step := signi(4-start)
                    lab.adjust(step if axis==0 else 0,step if axis==1 else 0)
            for turn in 4:
                if lab.layer_ready():
                    break
                lab.action()
            check(lab.layer_ready(),"alignment")
            if lab.next_layer():
                check(not lab.solved(),"one layer left")
                replay(lab)
    elif lab.kind=="order":
        for i in 4:
            while lab.focus!=lab.values.find(i):
                lab.adjust(0,1)
            for step in lab.focus-i:
                lab.adjust(-1,0)
            if i==1:
                replay(lab)
    else:
        if lab.kind=="film":
            lab.action()
            check(lab.paused,"pause reel")
            lab.cursor = 8
        var masses := PackedInt32Array()
        if lab.kind=="balance" and lab.page.difficulty>2:
            masses.append(lab.reading(0,true)-lab.reading(2,true))
            for j in range(1,4):
                masses.append(lab.reading(j,true)-masses[j-1])
        for i in 4:
            for step in lab.period:
                if masses.size() and lab.values[i]==masses[i]:
                    break
                if not masses.size() and lab.reading(i)==lab.reading(i,true):
                    break
                lab.adjust(1,0)
            if lab.kind=="stamp":
                var signatures := {}
                for n in lab.period:
                    signatures[lab.impression(i,n)] = true
                check(signatures.size()==lab.period,"distinct stamps")
            lab.adjust(0,1)
            if i==2:
                replay(lab)
    check(lab.solved(),"did not reach solution")
    if not lab.history.is_empty():
        lab.undo()
    replay(lab)


func link_case(book: Resource, chapter: int) -> void:
    var b := Board.new()
    b.configure(book)
    check(not b.solved(),"empty board")
    b.anchor(0)
    b.connect_to(0)
    b.anchor(1)
    check(b.target==0,"right cursor starts on the first pin even if occupied")
    b.connect_to(1)
    b.anchor(2)
    var old_pins := b.pins.duplicate()
    check(not b.confirm_pin() and b.replacing, "occupied pin requires a second press")
    b.target=1
    check(not b.replacing and not b.confirm_pin() and b.pins==old_pins,
            "a different occupied pin cannot inherit confirmation")
    b.undo()
    b.anchor(0)
    b.connect_to(4)
    b.anchor(0)
    check(b.target==0,"rewiring starts from the same origin")
    b.configure(book)
    for i in 6:
        b.anchor(i)
        b.connect_to(b.findings.find((b.claims[i]+1)%6))
    check(b.linked()==6 and b.matches()==0,"six wrong pins")
    b.undo()
    check(b.linked()==5,"undo")
    state.research.boards[str(chapter)] = b.snapshot()
    var copy := State.new()
    check(copy.restore(JSON.parse_string(JSON.stringify(state.snapshot()))),"save incomplete board")
    b.configure(book,copy.research.boards[str(chapter)])
    check(b.linked()==5,"keep incomplete board")
    var saved_pins := b.pins.duplicate()
    b.undo()
    check(b.linked()==4 and b.wire(4)==-1 and b.wire(0)>=0, "undo follows save order, not cursor")
    b.configure(book,{"pins":Array(saved_pins)})
    b.undo()
    check(b.pins==saved_pins,"no history in an older save cannot remove a thread")
    b.anchor(0)
    b.connect_to(b.wire(1))
    b.configure(book,b.snapshot())
    b.undo()
    check(b.pins==saved_pins,"undo a swap after reopening")
    for page in book.pages:
        check(page.thread_clues.size()==2 and page.thread_clues[0]!=page.thread_clues[1]
                and not "번째 카드" in "".join(page.thread_clues),"two independent hints "+page.id)
    for i in 6:
        b.anchor(i)
        b.connect_to(b.findings.find(b.claims[i]))
    b.select_theory(b.versions.find((book.supported+1)%3))
    check(b.linked()==6 and not b.solved(),"a plausible theory still needs checking")
    b.select_theory(b.versions.find(book.supported))
    check(b.solved(),"correct connections")
    var edit=b.revision
    check(edit.left.size()==3 and edit.right.size()==3,"two hands")
    for card in edit.left:
        check(FILES.district(card)>=0 and FILES.district(card)<=maxi(0,chapter-1) and state.research.proved(card),"prior "+card)
    for card in edit.right:
        check(FILES.district(card)==chapter and state.research.proved(card),"present "+card)
    var possible:=0
    for i in 3:
        edit.first=i
        for j in 3:
            edit.second=j
            possible+=int(edit.supported())
    check(possible==1,"unambiguous source")
    edit.stage=edit.Stage.CUT
    edit.first=edit.left.find(book.origin)
    edit.side=1
    state.research.boards[str(chapter)]=b.snapshot()
    check(copy.restore(JSON.parse_string(JSON.stringify(state.snapshot()))),"cut memo snapshot")
    b.configure(book,copy.research.boards[str(chapter)])
    edit=b.revision
    check(edit.side==1 and edit.stage==edit.Stage.CUT and edit.left[edit.first]==book.origin,"preserve selected source")
    edit.second=edit.right.find(book.evidence)
    edit.compare()
    check(edit.stage==edit.Stage.PAIRED and edit.supported(),"new explanation")
    if state.research.crossings.needed(chapter):
        check(not state.research.close(chapter),"cross-reading required before sealing")
        state.research.crossings.file(chapter,chapter%2)
    check(state.research.close(chapter) and not state.research.close(chapter),"seal once")
    print("Proved ",book.title," · ",b.versions)


func requires_evidence(page: Resource, id: String, seen: Dictionary) -> bool:
    if seen.has(page.id):
        return false
    seen[page.id] = true
    for prior in page.prior:
        if id==prior or requires_evidence(FILES.page(prior),id,seen):
            return true
    return false


func interrogate(page: Resource, chapter: int) -> int:
    const Argument = preload("res://casework/models/argument.gd")
    if page.observation.is_empty():
        check(page.follow_up==null,"no orphan question")
        return 0
    var turn := Argument.new()
    turn.prepare(page,{"claim":0,"prior":0})
    check(turn.reading==page and turn.row == 0,"legacy save keeps the highlighted answer")
    turn.prepare(page,{})
    for i in 2:
        var reading: Resource = turn.reading
        check(turn.row == -1 and not turn.valid() and turn.warning != reading.contradiction,
            "no automatic claim on either question")
        var empty: Dictionary = JSON.parse_string(JSON.stringify(turn.snapshot()))
        for direction in [-1,1]:
            turn.prepare(page,empty)
            turn.move(1,0)
            check(turn.reading == reading and turn.row == -1, "evidence alone does not select an answer")
            turn.move(0,direction)
            check(turn.row == int(direction > 0) and turn.warning.is_empty(), "explicit choice by direction")
        check(reading.hint.begins_with("부엉이|") and not reading.question.is_empty(),"contextual help")
        check(reading.consistent!=reading.alternative and not reading.contradiction.is_empty(),"distinct answers")
        for id in turn.proofs:
            check(FILES.page(id)!=null and (FILES.district(id)<chapter or requires_evidence(page,id,{})),"prior evidence "+id)
        if not reading.objections.is_empty():
            check(reading.objections.size()==turn.proofs.size(),"one objection slot per card")
        var solutions := 0
        if not turn.proofs.is_empty():
            var keep := turn.proofs.find(reading.basis[0])
            turn.selected = keep
            turn.row = 1 - turn.correct
            check(not turn.valid() and turn.rejected_claim and turn.set_aside.is_empty(),
                "a weak explanation never crosses off a valid source")
            turn.move(0,1)
            check(turn.warning.is_empty(), "the strong explanation has a clean page")
            turn.move(1,0)
            check(not turn.valid() and turn.set_aside.size() == 1, "only mark the record presented")
            var objection: String = turn.warning
            turn.move(-1,0)
            check(turn.warning.is_empty(), "other records stay clean")
            turn.move(1,0)
            check(turn.warning == objection, "revisit the reason for setting a record aside")
        for row in 2:
            for index in maxi(turn.proofs.size(),1):
                turn.row=row
                turn.selected=index
                if turn.valid():
                    solutions+=1
                else:
                    check(not turn.warning.is_empty(),"explain incorrect combination")
        check(solutions==1,"one supported combination")
        var save: Dictionary=JSON.parse_string(JSON.stringify(turn.snapshot()))
        var copy:=Argument.new()
        copy.prepare(page,save)
        check(copy.reading==reading and copy.snapshot()==turn.snapshot() and copy.proofs==turn.proofs and copy.correct==turn.correct, "same question and card after reload")
        turn.row=turn.correct
        if not turn.proofs.is_empty():
            turn.selected=turn.proofs.find(reading.basis[0])
        check(turn.valid(),"supported combination accepted")
        if not turn.next_question():
            return i+1
        check(turn.proofs!=copy.proofs and turn.warning.is_empty() and turn.set_aside.is_empty() and not turn.rejected_claim,
              "new context after first proof")
    check(false,"unexpected extra question")
    return 0


func _initialize() -> void:
    var decisions:=0
    var seen := {}
    var tools := {}
    var restorations := {}
    check(FILES.files.size()==7,"district count")
    var slip: Resource = FILES.page("rails")
    var cooling: Resource = preload("res://reconstruction/files/replace.tres")
    var conclusion: String = cooling.finish.get_slice("\n",1)
    check("화로" in conclusion and "저울" in conclusion and "안의 짐" not in conclusion,
            "the empty case and the added weight go to separate workstations")
    var bank: Resource = FILES.page("boots")
    var order: Resource = FILES.page("order")
    check(FILES.page("time").observation.is_empty(), "no second answer about the stop")
    for fact in ["10:21","10:27","빈 케이스","추가","필체","결재인"]:
        check(fact in slip.finding, "readable station evidence: "+fact)
    check("베르너" not in slip.finding + slip.result and "8kg" not in slip.result, "weight and authority still open")
    check(bank.basis[0] == "rails" and "10:21" in bank.observation, "canal alibi uses simultaneous records")
    check("교대" in bank.consistent and "10:27" in bank.joint, "handoff precedes the second load")
    check("rails" not in order.basis and order.follow_up.basis[0]=="rails",
            "read the correction first, then compare the seal on the station slip")
    check("베르너" not in order.follow_up.observation+order.follow_up.question+order.follow_up.hint,
            "do not identify the signer in the question")
    for fact in ["중앙역","결재인","베르너"]:
        check(fact in order.joint, "signed order resolves the station slip: "+fact)
    for c in FILES.files.size():
        var file: Resource = FILES.files[c]
        check(file.pages.size()==6 and file.hypotheses.size()==3,"case size")
        if file.title_proof:
            check(FILES.district(file.title_proof)==c and file.title_before!=file.title and
                    file.heading(state.research)==file.title_before,"no chapter answer at the entrance")
        check(not state.research.close(c),"no early closure")
        for page in file.pages:
            prefix = page.id
            decisions+=interrogate(page,c)
            check(page.captions.size()==4 and page.readings.size()==4 and page.instruments.size()>0,"instrument content")
            # 시간순 재구성과 같은 쪽의 시계는 그 순서대로 '나중'을 가리켜야 한다.
            if "order" in page.instruments and "clock" in page.instruments:
                for i in range(1,4):
                    check(page.readings[i]>=page.readings[i-1],"clock contradicts order")
            check(not page.question.is_empty() and not page.opening.is_empty() and not page.result.is_empty(),"story")
            check(page.art!=null and page.other!=null and page.reel!=null,"art")
            check(not seen.has(page.id) and FILES.page(page.id)==page,"unique")
            check(FILES.district(page.id)==state.research.chapter(page.id),"same journal order")
            check(page.rooftop<=c,"future location")
            for prior in page.prior:
                check(seen.has(prior),"prior "+prior)
            for id in page.tools:
                check(state.entry(id)!=null,"unknown workshop tool")
                tools[id]=true
            seen[page.id]=true
            restorations[page.restoration]=true
            var lab := Lab.new()
            for s in page.instruments.size():
                prefix = page.id + " " + page.instruments[s]
                lab.configure(page,s)
                count+=1
                kinds[lab.kind]=true
                check(not lab.solved(),"starts finished")
                if lab.kind=="order":
                    check(page.relationship.length()>25,"chronology evidence")
                replay(lab)
                solve(lab)
            check(state.research.prove(page.id) and not state.research.prove(page.id),"commit once")
            if file.title_proof:
                var revealed: bool = state.research.proved(file.title_proof)
                check(file.heading(state.research)==(file.title if revealed else file.title_before),
                        "only the relevant proof can restore the title")
        check(file.heading(state.research)==file.title,"case title restored")
        link_case(file,c)
    # 거리 단서 a·b는 이름이 가리키는 물증 쪽을 열어야 한다. 반대 글자의 질문에 단서 이름이 나오면 뒤바뀐 것이다.
    var story: Node = load("res://city/story/Story.tscn").instantiate()
    var station := story.get_node("Station")
    var watch: Resource = FILES.page("watch")
    var early: String = station.title + station.clues[0] + station.notes[0] + station.bonus + station.journal + station.journal_known + station.quiet_journal + watch.opening + " ".join(watch.captions)
    for answer in ["10시 20분","10:20","십 분","10분"]:
        check(answer not in early,"no time before inspecting the watch: "+answer)
    for c in FILES.files.size():
        for page in FILES.files[c].pages:
            if page.corroboration:
                prefix = page.id
                check(c>0 and page.rooftop<0 and page.source in ["a","b","asked"],"primary field evidence")
                check(page.corroboration in ["a","b"] and page.corroboration!=page.source,"additional field evidence")
            for i in 2:
                if page.source==["b","a"][i] and page.corroboration!=["a","b"][i]:
                    prefix = page.id
                    check(not page.question.contains(story.get_child(c).clue_names[i]),"clue source swapped")
    story.free()
    # 저울 칸의 값은 기록이 그 물건에 붙인 무게와 같아야 한다. "8kg 원본 태엽심"을 0으로 달면 안 된다.
    var weight := RegEx.create_from_string("(\\d+)kg (\\S+ ?\\S*)")
    for file in FILES.files:
        for page in file.pages:
            if not page.instruments.has("balance"):
                continue
            prefix = page.id
            for found in weight.search_all(page.observation+" "+page.finding):
                for i in 4:
                    if found.get_string(2).begins_with(page.captions[i]):
                        check(page.readings[i]==found.get_string(1).to_int(),"balance weight "+page.captions[i])
    # 시계 칸이 "10시 20분" 같은 실제 시각을 달면, 앞 칸과의 차이가 그 분 차이와 같아야 한다.
    var minute := RegEx.create_from_string("^(\\d+)시 (\\d+)분$")
    for file in FILES.files:
        for page in file.pages:
            if not page.instruments.has("clock"):
                continue
            prefix = page.id
            var lab := Lab.new()
            lab.configure(page,page.instruments.find("clock"))
            var clock := -1
            for i in 4:
                var found := minute.search(page.captions[i])
                if found:
                    var at := found.get_string(1).to_int()*60+found.get_string(2).to_int()
                    if clock>=0:
                        check(lab.reading(i,true)==at-clock,"clock gap "+page.captions[i])
                    clock = at
                elif clock>=0 and page.captions[i].contains("십 분"):
                    check(absi(lab.reading(i,true))==10,"missing minutes "+page.captions[i])
    check(kinds.size()==9 and count==51 and seen.size()==42,"activity count")
    check(decisions==25,"25 evidence decisions in seven cases")
    check(studies==46 and Steps.STEPS.size()==studies,"46 physical observations")
    check(restorations.size()==42,"unique rules")
    check(tools.size()==32 and not tools.has("SYS_OWL"),"all tools except final repair")
    for gear in state.upgrades:
        check(tools.has(gear.id) or gear.id=="SYS_OWL","unused "+gear.id)
    var final := State.new()
    check(final.restore(JSON.parse_string(JSON.stringify(state.snapshot()))) and final.research.sealed==127,"completed journal persistence")
    print("Casework models · %d experiments · %d interactions restored · %d failures" % [count,samples,errors])
    quit(int(errors>0))
