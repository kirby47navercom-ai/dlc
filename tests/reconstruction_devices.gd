extends SceneTree
const Kit = preload("res://reconstruction/devices/kit.gd")
const Logbook = preload("res://reconstruction/log.gd")
const Actions = preload("res://tests/reconstruction_inputs.gd")
var faults:=0
var steps:=0


func _fail(msg:String) -> void:
    faults+=1
    push_error("FAIL "+msg)


func _proof_sheets() -> void:
    var item=Kit.instrument(5,1)
    var plate: Dictionary=item.chart()
    if plate.kind!="correction" or plate.voice==Kit.file(4).original or plate["print"]==Kit.file(4).edited:
        _fail("correction must differ from the earlier obituary")
    for i in 6:
        var was_changed:bool=Kit.file(4).original[i]!=Kit.file(4).edited[i]
        var older={"page":1,"cursor":i,"visited":1<<i,"round":0,"values":[]}
        var copy=Kit.instrument(5,1,older)
        var row:Array=copy.rows()[copy.cursor]
        if copy.mark!=1<<copy.cursor or was_changed!=(row[0]!=row[1].trim_suffix("    ◆")):
            _fail("correction moved a pin onto the wrong kind of line")
        if Kit.instrument(5,1,copy.snapshot()).snapshot()!=copy.snapshot():
            _fail("correction mapped the same pin twice")
    var ready=Kit.instrument(5,1,{"page":1,"visited":0b010101,"round":0,"values":[]})
    if not ready.input(KEY_E): _fail("old finished proof rejected")


func _platform_sound(cue: String) -> void:
    var note := preload("res://reconstruction/resonance.gd").new()
    if cue != "wet_boots" or not note.prepare_sample(cue):
        _fail("missing platform recording")
    else:
        var sample: AudioStreamWAV = note.cache[cue]
        var bytes := sample.data
        var second := sample.mix_rate * 2
        var wheels := int(second * 0.38)
        var after := int(second * 1.20)
        if bytes.slice(0, wheels) != bytes.slice(after, after+wheels):
            _fail("the second wagon must have the same wheels")
        for start in [0.0, 0.49, 0.85]:
            var first := int(start * sample.mix_rate) * 2
            var peak := 0
            for n in range(first, first + int(0.22 * second), 2):
                peak = maxi(peak, absi(bytes.decode_s16(n)))
            if peak < 2000 or peak >= 32000:
                _fail("inaudible or clipped platform sound at " + str(start))
    note.free()


func _initialize() -> void:
    _proof_sheets()
    # 기준 음을 두 번째에 수집하고 긴 시행착오를 거친 상태도 빈 통을 다시 요구하지 않는다.
    var cart=Kit.instrument(0,0)
    cart.input(KEY_D)
    cart.input(KEY_E)
    cart.input(KEY_D)
    cart.input(KEY_E)
    cart.input(KEY_D)
    for n in 65:cart.input(KEY_E)
    var again=Kit.instrument(0,0,cart.snapshot())
    if again.phase!=1 or again.samples.size()!=32 or again.weight()!=2:
        _fail("lost empty control in a long test")
    for i in 9:
        var book=Kit.file(i)
        if book.instructions.size()!=3 or book.landmarks.size()!=3 or book.hints.size()!=6:
            _fail(book.place+" directions")
        for excuse in [book]+book.further:
            if book.deep and (not excuse.challenge or not excuse.reply or excuse.options.size()!=3 or excuse.remarks.size()!=2):
                _fail(book.place+" objection")
        if book.further.size()!=(2 if i==8 else 0):_fail(book.place+" excuses")
        for slot in 3:
            var id: String=book.devices[slot]
            var item=Kit.instrument(i,slot)
            if item.input(KEY_E):
                _fail("free pass "+id)
            item.input(KEY_R)
            var unused=item.snapshot()
            var shown: Array=[item.instruction()]
            for level in range(1,4):
                item.input(KEY_H)
                var line: String=item.clue()
                if item.hint!=level or not line or line in shown:
                    _fail(id+" repeated hint")
                shown.append(line)
                var saved: Dictionary=item.snapshot()
                if Kit.instrument(i,slot,saved).clue()!=line:
                    _fail(id+" lost hint")
                if level>1 and (saved.ink!=level-1 or line!=book.hints[slot*2+level-2]):
                    _fail(id+" changed legacy bookmark")
            item.input(KEY_H)
            if item.snapshot()!=unused:
                _fail(id+" hint changes solution")
            var keys:=Actions.route(i,slot)
            var logbook:=Logbook.new()
            logbook.choose(i,0)
            for prev in slot:
                logbook.step(i,prev)
            for n in keys.size():
                var before=item.snapshot()
                var experiment=Kit.instrument(i,slot,before)
                experiment.input(KEY_R)
                if experiment.can_restore():
                    experiment.input(KEY_H)
                    experiment.input(KEY_R)
                    if experiment.can_restore() or experiment.snapshot()!=before:
                        _fail("undo reset changed a reading "+id+" at "+str(n))
                logbook.remember(i,slot,before)
                var copy=Logbook.new()
                if not copy.restore(JSON.parse_string(JSON.stringify(logbook.entries)),{}):
                    _fail(id+" archive")
                item=Kit.instrument(i,slot,copy.recalled(i))
                if item.snapshot()!=before:
                    _fail(id+" lost measure "+str(n))
                var chart:Dictionary=item.chart()
                if not chart.has("kind") or not chart.has("footer") or item.rows().is_empty() or item.instruction().is_empty():
                    _fail(id+" display")
                var correct:bool=item.input(keys[n])
                steps+=1
                if correct!=(n==keys.size()-1):
                    _fail("%s key #%d %s %s"%[id,n,item.message,item.snapshot()])
            if not item.solved:
                _fail(book.place+" "+id)
            if i==0 and slot==1:
                _platform_sound(item.sound)
            if item.input(KEY_E):
                _fail(id+" duplicate")
            var bad=Kit.instrument(i,slot,{"page":slot,"cursor":900,"values":unused.values.map(func(_n):return 65535),
                    "visited":65535,"samples":[555],"round":3,"focus":5000})
            if bad.cursor>=bad.rows().size() or bad.chart().is_empty():
                _fail("unsafe bookmark "+id)
    print("Field devices · 27 instruments, %d restored actions, %d failures"%[steps,faults])
    quit(1 if faults else 0)
