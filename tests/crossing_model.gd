extends SceneTree
const Ledger=preload("res://reconstruction/crossings/ledger.gd")
const Test=preload("res://reconstruction/crossings/proof.gd")
const Research=preload("res://casework/progress.gd")
const KEYS:={"a":KEY_A,"s":KEY_S,"d":KEY_D,"w":KEY_W,"f":KEY_F,"e":KEY_E}
const INPUT:=[["dddede","ddede"],["dedwe","esee"],["ssdwwdssse","ffddddwe"],["ddsaaasae","aasasae"],["dde","deddededde"]]
var n:=0
var failures:=0


func check(value:bool,what:String) -> void:
    if value:return
    failures+=1
    push_error(what)


func _initialize() -> void:
    var journal=Research.new()
    journal.inherit_until(7)
    var legacy=journal.snapshot()
    legacy.erase("crossings")
    check(journal.restore(legacy) and journal.sealed==127,"legacy ending")
    for i in Ledger.SLUGS.size():
        var ch:int=Ledger.CHAPTERS[i]
        check(journal.crossings.route(ch)==Ledger.OLD,"old pages stay closed")
        check(journal.crossings.ready(ch,journal.negatives),"available")
        var page:Resource=load("res://reconstruction/crossings/%s.tres"%Ledger.SLUGS[i])
        for side in 2:
            var model=Test.new()
            model.open(i,side)
            model.input(KEY_E)
            check(not model.won,"no blind confirmation")
            model.input(KEY_R)
            var fresh:Array=model.snapshot()
            model.input(KEY_D)
            model.input(KEY_X)
            check(fresh==model.snapshot(),"undo")
            for k in INPUT[i][side]:
                check(not model.won,"route ended early")
                model.input(KEYS[k])
                if not model.won:
                    var values:=model.snapshot()
                    var row:Dictionary={"a" if not side else "b":values,"side":side}
                    journal.crossings.remember(ch,row)
                    check(journal.restore(JSON.parse_string(JSON.stringify(journal.snapshot()))),"interrupted "+page.title+" "+str(row))
                    var snapshot:Array=journal.crossings.progress(ch)["ab"[side]]
                    model.open(i,side,snapshot)
                    check(snapshot==model.snapshot(),"same geometry")
                    model.input(KEY_X)
                    check(snapshot==model.snapshot() and not model.moved, "undo with no history preserves the save")
                    if snapshot!=fresh:
                        model.input(KEY_R)
                        check(model.snapshot()==fresh, "explicit reset still clears the board")
                        model.input(KEY_X)
                        check(snapshot==model.snapshot(),"undo reset on the same open board")
                    n+=1
            check(model.won,"solve "+page.title+str(side)+str(model.snapshot())+model.warning)
            journal.crossings.file(ch,side)
            if not side:
                check(journal.crossings.won(ch,1),"reopening a legacy page preserves both abilities")
            check(not journal.crossings.needed(ch) and journal.crossings.won(ch,side),"retained")
        var copy=Research.new()
        check(copy.restore(journal.snapshot()) and copy.crossings.route(ch)==1 and copy.crossings.won(ch,0),"both routes")
    var bad:=journal.snapshot()
    bad.crossings["3"].progress={"a":[9,88]}
    check(not journal.restore(bad) and journal.sealed==127,"bad save safely rejected")
    # The tower's first exposure used to hold three cloud strips. Those pages must not reject a whole save.
    for old in [[0,0,0,0,0,1,2,2,1],[1,1,0,2,0,1,0,2,1]]:
        var aged:=journal.snapshot()
        aged.crossings["6"].progress={"a":old}
        var kept=Research.new()
        check(kept.restore(aged) and kept.sealed==127,"an older tower page keeps the save")
    print("Street evidence · 10 paths, %d interruptions, %d failures"%[n,failures])
    quit(int(failures>0))
