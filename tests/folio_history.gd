extends "res://tests/automation.gd"
## Solved, unsubmitted experiments written by the prior version of the bench.
## Deliberately independent of the new solution tables and random seed.
const OLD := [
    ["hat","stamp",{"focus":2,"paused":true,"plate":0,"sample":"magnet","step":0,"values":[1,4]}],
    ["strap","overlay",{"focus":0,"plate":0,"step":0,"values":[4,4,0]}],
    ["ink","spectrum",{"focus":1,"paused":true,"plate":0,"sample":"lamps","step":0,"values":[2,2]}],
    ["ink","stamp",{"focus":1,"paused":true,"plate":0,"sample":"address","step":1,"values":[1,2]}],
    ["trail","order",{"focus":3,"plate":0,"step":0,"values":[0,1,2,3]}],
    ["tube","pipe",{"focus":2,"paused":true,"plate":0,"sample":"joints","step":0,"values":[1,0,1]}],
    ["tube","stamp",{"focus":1,"paused":true,"plate":0,"sample":"pulse","step":1,"values":[1,2]}],
    ["weight","balance",{"focus":0,"plate":0,"step":0,"values":[3,5,0,1]}],
    ["weight","pipe",{"focus":4,"plate":0,"step":1,"values":[0,0,1,0,0,3,1,1,0,2,0,2,3,2,3,2,1,3,2,2]}],
    ["watch","spectrum",{"focus":1,"paused":true,"plate":0,"sample":"watch","step":0,"values":[2,2,2]}],
    ["iron","stamp",{"focus":0,"plate":0,"step":0,"values":[4,1,5,5]}],
    ["iron","overlay",{"focus":0,"plate":0,"step":1,"values":[4,4,0]}],
    ["time","clock",{"focus":3,"paused":true,"plate":0,"sample":"clock","step":0,"values":[2,4,3,5]}],
    ["time","stamp",{"focus":3,"paused":true,"plate":0,"sample":"stamp","step":1,"values":[2,8,3]}],
    ["tape","order",{"focus":3,"plate":0,"step":0,"values":[0,1,2,3]}],
    ["tape","film",{"focus":1,"paused":true,"plate":0,"sample":"film","step":1,"values":[3,2,2]}],
    ["rails","pipe",{"focus":19,"plate":0,"step":0,"values":[1,1,0,0,1,0,0,2,0,2,2,0,0,2,1,2,3,0,0,0]}],
    ["pause","film",{"focus":0,"frame":8,"paused":true,"plate":0,"step":0,"values":[0,5,6,10]}],
    ["pause","clock",{"focus":0,"plate":0,"step":1,"values":[0,5,6,10]}],
    ["lead","balance",{"focus":0,"plate":0,"step":0,"values":[0,8,0,8]}],
    ["lead","stamp",{"focus":0,"plate":0,"step":1,"values":[0,2,0,2]}],
    ["mold","spectrum",{"focus":0,"plate":0,"step":0,"values":[4,7,11,5]}],
    ["mold","mirror",{"focus":9,"plate":0,"step":1,"values":[0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,0,1]}],
    ["cool","clock",{"focus":0,"plate":0,"step":0,"values":[0,8,4,11]}],
    ["cool","spectrum",{"focus":0,"plate":0,"step":1,"values":[0,8,4,11]}],
    ["ticket","overlay",{"focus":0,"plate":0,"step":0,"values":[4,4,0]}],
    ["ticket","stamp",{"focus":0,"plate":0,"step":1,"values":[4,5,1,3]}],
    ["replace","balance",{"focus":0,"plate":0,"step":0,"values":[8,8,1,8]}],
    ["replace","clock",{"focus":0,"plate":0,"step":1,"values":[8,8,1,8]}],
    ["cart","film",{"focus":0,"frame":8,"paused":true,"plate":0,"step":0,"values":[4,3,3,1]}],
    ["cart","pipe",{"focus":4,"plate":0,"step":1,"values":[3,1,1,3,0,0,0,0,1,1,1,0,0,2,1,2,3,0,0,2]}],
    ["loop","film",{"focus":1,"paused":true,"plate":0,"sample":"film","step":0,"values":[3,4,4]}],
    ["loop","clock",{"focus":3,"paused":true,"plate":0,"sample":"clock","step":1,"values":[2,7,0,1]}],
    ["key","spectrum",{"focus":1,"paused":true,"plate":0,"sample":"spectrum","step":0,"values":[2,1,0]}],
    ["key","stamp",{"focus":5,"paused":true,"plate":0,"sample":"stamp","step":1,"values":[2,37,3]}],
    ["glass","mirror",{"focus":23,"plate":0,"step":0,"values":[0,0,0,0,0,0,0,0,1,0,0,0,1,1,0,0,0,0,0,0,1,0,0,1,0,0,1,0,0,1]}],
    ["glass","spectrum",{"focus":1,"paused":true,"plate":0,"sample":"spectrum","step":1,"values":[2,1,1]}],
    ["wall","overlay",{"focus":0,"plate":0,"step":0,"values":[4,4,0]}],
    ["wall","mirror",{"focus":14,"plate":0,"step":1,"values":[1,0,0,0,0,0,0,0,0,0,1,1,0,0,1,1,0,0,0,1]}],
    ["cups","clock",{"focus":3,"paused":true,"plate":0,"sample":"clock","step":0,"values":[5,3,0,6]}],
    ["cups","balance",{"focus":3,"paused":true,"plate":0,"sample":"balance","step":1,"values":[1,0,0,2]}],
    ["flower","order",{"focus":3,"plate":0,"step":0,"values":[0,1,2,3]}],
    ["flower","film",{"focus":1,"paused":true,"plate":0,"sample":"film","step":1,"values":[1,5,5]}],
    ["type","stamp",{"focus":4,"paused":true,"plate":0,"sample":"stamp","step":0,"values":[2,26,3]}],
    ["type","spectrum",{"focus":1,"paused":true,"plate":0,"sample":"spectrum","step":1,"values":[2,1,1]}],
    ["draft","film",{"focus":1,"paused":true,"plate":0,"sample":"film","step":0,"values":[2,3,3]}],
    ["draft","overlay",{"focus":0,"plate":0,"step":1,"values":[4,4,0]}],
    ["roller","clock",{"focus":3,"paused":true,"plate":0,"sample":"clock","step":0,"values":[7,5,4,2]}],
    ["roller","film",{"focus":0,"paused":true,"plate":0,"sample":"film","step":1,"values":[2,2,2]}],
    ["punch","overlay",{"focus":0,"plate":1,"step":0,"values":[4,4,0,4,4,0]}],
    ["punch","stamp",{"focus":5,"paused":true,"plate":0,"sample":"stamp","step":1,"values":[2,41,3]}],
    ["punch","mirror",{"focus":23,"plate":0,"step":2,"values":[0,0,1,0,0,0,0,0,0,1,0,0,0,0,1,0,0,1,0,1,0,0,0,0]}],
    ["edit","spectrum",{"focus":1,"paused":true,"plate":0,"sample":"spectrum","step":0,"values":[2,2,3]}],
    ["edit","overlay",{"focus":0,"plate":0,"step":1,"values":[4,4,0]}],
    ["paper","order",{"focus":3,"plate":0,"step":0,"values":[0,1,2,3]}],
    ["paper","clock",{"focus":3,"paused":true,"plate":0,"sample":"clock","step":1,"values":[5,3,6,4]}],
    ["toby","overlay",{"focus":0,"plate":1,"step":0,"values":[4,4,0,4,4,0]}],
    ["toby","stamp",{"focus":4,"paused":true,"plate":0,"sample":"stamp","step":1,"values":[2,18,3]}],
    ["boots","film",{"focus":1,"paused":true,"plate":0,"sample":"film","step":0,"values":[2,4,4]}],
    ["boots","stamp",{"focus":4,"paused":true,"plate":0,"sample":"stamp","step":1,"values":[2,20,3]}],
    ["ledger","stamp",{"focus":4,"paused":true,"plate":0,"sample":"stamp","step":0,"values":[2,25,3]}],
    ["ledger","spectrum",{"focus":0,"paused":true,"plate":0,"sample":"stencil","step":1,"values":[1,1,1]}],
    ["bridge","pipe",{"focus":23,"plate":0,"step":0,"values":[0,1,0,0,1,0,1,3,1,1,3,1,3,1,3,2,0,1,1,1,0,3,0,3,3,2,0,1,0,0]}],
    ["bridge","mirror",{"focus":23,"plate":0,"step":1,"values":[1,0,0,1,0,0,0,0,0,0,0,0,0,0,0,1,1,0,0,0,1,0,0,0,0,1,0,0,0,0]}],
    ["diary","order",{"focus":3,"plate":0,"step":0,"values":[0,1,2,3]}],
    ["diary","overlay",{"focus":0,"plate":0,"step":1,"values":[4,4,0]}],
    ["wing","mirror",{"focus":27,"plate":0,"step":0,"values":[1,0,0,1,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,0,0,1,1,0,0,0,1,0,0,0,0,0,0,1,0,1,0,0,0]}],
    ["wing","film",{"focus":1,"paused":true,"plate":0,"sample":"film","step":1,"values":[3,3,3]}],
    ["sun","mirror",{"focus":29,"plate":0,"step":0,"values":[1,1,0,1,0,0,0,0,0,1,1,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0]}],
    ["sun","spectrum",{"focus":1,"paused":true,"plate":0,"sample":"sextant","step":1,"values":[1,4,3]}],
    ["order","order",{"focus":3,"plate":0,"step":0,"values":[0,1,2,3]}],
    ["order","pipe",{"focus":11,"plate":0,"step":1,"values":[3,0,0,0,1,0,3,3,0,1,3,0,0,1,1,1,1,2,2,3,1,3,1,1,0,2,3,0,2,3]}],
    ["consent","overlay",{"focus":0,"plate":1,"step":0,"values":[4,4,0,4,4,0]}],
    ["consent","stamp",{"focus":5,"paused":true,"plate":0,"sample":"stamp","step":1,"values":[2,34,3]}],
    ["consent","spectrum",{"focus":1,"paused":true,"plate":0,"sample":"spectrum","step":2,"values":[3,2,3]}],
    ["double","balance",{"focus":2,"paused":true,"plate":0,"sample":"balance","step":0,"values":[0,0,2,0]}],
    ["double","clock",{"focus":3,"paused":true,"plate":0,"sample":"clock","step":1,"values":[2,7,0,1]}],
    ["spare","pipe",{"focus":27,"plate":0,"step":0,"values":[1,0,1,0,0,0,0,0,2,3,0,0,0,1,3,1,1,1,1,0,2,0,3,1,1,2,3,0,1,0,1,0,0,1,2,3,0,2,3,0,1,0]}],
    ["spare","balance",{"focus":2,"paused":true,"plate":0,"sample":"balance","step":1,"values":[2,1,2]}],
    ["spare","mirror",{"focus":27,"plate":0,"step":2,"values":[0,1,0,0,0,1,0,1,1,0,0,0,0,0,0,0,0,1,0,1,1,0,0,0,0,0,0,0,0,0,0,0,1,1,0,0,0,1,0,0,0,0]}],
    ["reverse","film",{"focus":1,"paused":true,"plate":0,"sample":"film","step":0,"values":[4,4,4]}],
    ["reverse","mirror",{"focus":13,"plate":0,"step":1,"values":[0,0,0,1,0,1,0,1,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0]}],
    ["reverse","clock",{"focus":3,"paused":true,"plate":0,"sample":"clock","step":2,"values":[5,7,4,6]}],
]
const COUNTS:=[9,8,6,7,6,8,7]


func play() -> void:
    await station()
    var sheet=city.growth.dossier
    sheet.open()
    var journal=sheet.data
    sheet.data=preload("res://casework/progress.gd").new()
    var before:=Vector2i(city.state.xp,city.state.stamps)
    var resumed:=0
    var retired:=0
    var fresh:=0
    var all:={}
    for i in COUNTS.size():
        var n:=0
        for page in sheet.FILES.files[i].pages:
            check(not page.instruments.is_empty(),page.id+" still grants a restoration")
            for kind in page.instruments:
                check(page.saved_step(kind)>=0,page.id+" stable slot "+kind)
                all[page.id+"."+kind]=true
                n+=1
        check(n==COUNTS[i],"chapter length "+str(i+1))
        fresh+=n
    for record in OLD:
        var id: String=record[0]
        var expected: String=record[1]
        var tag:=id+"."+expected
        var memory: Dictionary=JSON.parse_string(JSON.stringify(record[2]))
        var page=sheet.FILES.page(id)
        sheet.page=page
        sheet.data.work[id]=memory
        sheet._laboratory(true)
        var model=sheet.model
        check(model.kind==expected and model.solved(),"solve retained "+tag)
        check(model.snapshot()==record[2] and (page.arranged or sheet.data.work[id]==record[2]),"unchanged ink "+tag)
        check(model.saved_slot==memory.step and model.route[model.slot]==expected,"stable reference "+tag)
        if page.instruments.has(expected):
            check(model.route==page.instruments,"no retired tasks in new work "+tag)
            all.erase(tag)
        else:
            retired+=1
            check(model.slot==0 and model.route[0]==expected,"preserve just this page "+tag)
            for later in model.route.slice(1):
                check(page.instruments.has(later) and page.saved_step(later)>memory.step,"do not repeat prior work "+tag)
            if model.route.size()>1:
                sheet.key(KEY_E)
                check(sheet.model.kind==model.route[1] and not sheet.model.solved(),"continue with a current tool "+tag)
                var next: Dictionary=sheet.data.work[id].duplicate(true)
                sheet._laboratory(true)
                check(sheet.model.route==page.instruments and sheet.model.snapshot()==next,"save again on new route "+tag)
        resumed+=1
        if resumed%8==0: await frames(2)
    check(resumed==83 and retired==32 and fresh==51 and all.is_empty(),"all legacy/active checkpoints")
    check(sheet.data.facts.is_empty() and before==Vector2i(city.state.xp,city.state.stamps),"no proof or payment on load")
    sheet._fold()
    sheet.data=journal
    await unload()
    Slot.clear(file+".city")
    await drain_audio()
    print("Notebook editions · %d current, %d legacy, %d retired, %d failures"%[fresh,resumed,retired,failures])
    quit(int(failures>0))
