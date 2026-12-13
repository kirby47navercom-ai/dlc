extends SceneTree
## 입력 순서가 달라도 두 갈래의 결과를 모두 설명해야 한다. 선택과 진행은 저장을 경유한다.
const Logbook = preload("res://reconstruction/log.gd")
const Progress = preload("res://casework/progress.gd")
var errors:=0


func expect(ok:bool, detail:String) -> void:
    if not ok:
        errors+=1
        push_error("FAIL "+detail)


func _initialize() -> void:
    for first in 2:
        var progress:=Progress.new()
        var logbook=progress.negatives
        for index in Logbook.PAGES.size():
            var id:String=Logbook.PAGES[index]
            expect(logbook.pending(id),"required "+id)
            expect(not logbook.step(index,first),"no free channel")
            expect(logbook.choose(index,first),"first investment")
            expect(not logbook.choose(index,1-first),"no double investment")
            expect(not progress.prove(id),"active case must be resolved")
            expect(logbook.next_slot(index)==first,"first slot")
            expect(not logbook.step(index,1-first) and not logbook.step(index,2),"locked slot")
            for slot:int in [first,1-first,2,3]:
                logbook.remember(index,slot,{"cursor":3,"visited":14,"values":[5,6,1]})
                var copy:=Progress.new()
                expect(copy.restore(JSON.parse_string(JSON.stringify(progress.snapshot()))),"restore "+id)
                logbook=copy.negatives
                progress=copy
                expect(logbook.next_slot(index)==slot and logbook.recalled(index).cursor==3,"bookmark "+id)
                expect(not logbook.file(index),"no early archive")
                expect(logbook.step(index,slot) and not logbook.step(index,slot),"no duplicate")
                expect(logbook.recalled(index).is_empty(),"wipe scratch")
                if slot<3:
                    logbook.remember(index,logbook.next_slot(index),{"report":slot,"x":431})
                    var recovering=Logbook.new()
                    expect(recovering.restore(JSON.parse_string(JSON.stringify(logbook.entries)),{}),"recover observation")
                    expect(recovering.recalled(index).report==slot,"right observation")
                    logbook.remember(index,logbook.next_slot(index),{})
            expect(logbook.pending(id),"cinema must conclude")
            expect(logbook.file(index) and not logbook.pending(id),"record")
            expect(not logbook.file(index),"no double record")
            progress.prove(id)
            var bad:=progress.snapshot()
            bad.negatives[id].bits=Logbook.DECIDED
            expect(not Progress.new().restore(bad),"reject unfinished "+id)
        expect(logbook.rank(Logbook.LENS)==3 and logbook.rank(Logbook.VOICE)==3,"lens + speech")
        expect(logbook.rank(Logbook.TIME)==4 and logbook.rank(Logbook.SOUND)==4 and logbook.rank(Logbook.LAYER)==4,"timing, sound, scenery")
        var old=progress.snapshot()
        old.erase("negatives")
        var retro=Progress.new()
        expect(retro.restore(old),"load previous version")
        for i in Logbook.PAGES.size():
            expect(retro.negatives.closed(i),"grandfather proof")
    var partial=Progress.new()
    partial.inherit_until(3)
    expect(partial.negatives.closed(0) and partial.negatives.closed(1) and not partial.negatives.closed(2),"legacy chapter boundary")
    for damaged in [null, [], {"meg":{}},{"pause":{"first":0,"bits":2}},{"pause":{"first":2,"bits":15}},
            {"pause":{"first":0,"bits":0,"work":{"values":[2,-1]}}},{"pause":{"first":1,"bits":4}},
            {"pause":{"first":0,"bits":1,"work":{"report":1}}},{"pause":{"first":1,"bits":3,"work":{"report":4}}}]:
        expect(not Logbook.new().restore(damaged,{}),"invalid state")
    print("Restoration negatives · 18 orders, 72 checkpoints, legacy, bad data · ", errors," failures")
    quit(1 if errors else 0)
