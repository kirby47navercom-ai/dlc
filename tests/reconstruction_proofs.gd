extends SceneTree
## 3 × 5 × 5 가설/근거 조합. 같은 기록을 두 근거로 쓰는 길도 별도로 막는다.
const Logbook = preload("res://reconstruction/log.gd")
const Debate = preload("res://reconstruction/argument.gd")
var failures := 0
var total := 0


func check(value: bool, context: String) -> void:
    if not value:
        failures += 1
        push_error("FAIL "+context)


func _initialize() -> void:
    var deep := 0
    var devices := {}
    for index in Logbook.PAGES.size():
        var id: String = Logbook.PAGES[index]
        var file: Resource = load("res://reconstruction/files/"+id+".tres")
        if id == "punch":
            var narration := "\n".join([file.start, file.a, file.b, file.c, file.finish, file.comparison, " ".join(file.cards)])
            check("윗귀" not in narration and "턱끈" not in narration and "의뢰장" not in narration,
                    "the archive leaves the three scraps to the reader")
            check("인쇄 전" not in file.stations[1], "do not title the tool with the conclusion")
        deep += int(file.deep)
        check(file.channels.size()==2 and file.effects.size()==2,id+" benefits")
        check(file.findings.size()==3 and file.exhibits.size()==3 and file.stations.size()==3,id+" observations")
        check(file.focus_line<file.finish.split("\n").size() and ResourceLoader.exists(file.film),id+" shot")
        check(file.cards.size()==5 and file.claims.size()==3 and file.asks.size()==2 and file.tips.size()==2 and file.why.size()==2,id+" options")
        for key in file.devices:
            check(not devices.has(key),id+" tool "+key)
            devices[key]=true
        var wins := 0
        for theory in 3:
            for first in 5:
                for second in 5:
                    var model = Debate.new()
                    model.open(file,index)
                    for choice in [theory,first,second]:
                        var order:Array = model.choices()
                        model.move(order.find(choice)-model.cursor)
                        check(not model.submit(),id+" no early verdict")
                        var step:int = model.question
                        var paper:Dictionary = JSON.parse_string(JSON.stringify(model.snapshot()))
                        model.open(file,index,paper)
                        check(model.question==step,id+" bookmark")
                    total += 1
                    if first==second:
                        check(model.question==2 and not model.submit() and model.question==2 and not model.message.is_empty(),id+" duplicate evidence")
                        continue
                    check(model.question==3,id+" review")
                    var valid:bool = model.submit()
                    check(valid==(theory==0 and first==0 and second==1),id+" outcome")
                    if valid:
                        wins+=1
                        check(model.challenge()==file.deep,id+" no extra objection")
                        for turn in (1+file.further.size() if file.deep else 0):
                            check(model.round==turn+1 and not model.objection().is_empty(),id+" excuse %d"%(turn+1))
                            for answer in [1,2,0]:
                                model.move(model.responses.find(answer)-model.cursor)
                                var renewed:Dictionary=JSON.parse_string(JSON.stringify(model.snapshot()))
                                model.open(file,index,renewed)
                                check(model.cross and model.submit()==(answer==0),id+" cross-examination")
                                if answer>0:
                                    check(not model.message.is_empty(),id+" incomplete response")
                            check(model.challenge()==(turn<file.further.size()),id+" one more excuse")
                        if file.deep:model.back()
                    else:
                        check(not model.message.is_empty() and model.question==model.error,id+" contradiction")
                    model.back()
                    check(model.question<3,id+" editable")
        check(wins==1,id+" unique proof")
    check(deep==4 and devices.size()==27,"chapters")
    print("Reconstruction · %d arguments, %d devices, %d failures"%[total,devices.size(),failures])
    quit(1 if failures else 0)
