extends RefCounted
## 증거가 하나면 두 경로 중 하나만 필요하다. 수첩에서 다른 경로를 재조사해도 보상은 두 번 주지 않는다.
const CHAPTERS:=[1,2,3,4,6]
const SLUGS:=["watches","sparks","awning","byline","rain"]
const PREREQUISITES:=[[1,1,0,0,0],[2,1,1,0,0],[3,2,1,1,1],[3,3,2,2,2],[4,4,3,3,4]]
const OLD:=2
var pages:={}


func needed(ch:int) -> bool:
    return ch in CHAPTERS and route(ch)<0


func route(ch:int) -> int:
    return int(pages.get(str(ch),{}).get("route",-1))


func won(ch:int,path:int) -> bool:
    return bool(int(pages.get(str(ch),{}).get("both",0)) & (1<<path))


func restored(ch:int,path:int) -> bool:
    return route(ch)==OLD or won(ch,path)


func ready(ch:int,negatives) -> bool:
    if not ch in CHAPTERS:return false
    var ranks:Array=PREREQUISITES[CHAPTERS.find(ch)]
    for i in ranks.size():
        if negatives.rank(i)<ranks[i]:return false
    return true


func inherit(ch:int) -> void:
    if needed(ch):
        pages[str(ch)]={"route":OLD,"both":0,"progress":{}}


func progress(ch:int) -> Dictionary:
    return pages.get(str(ch),{}).get("progress",{}).duplicate(true)


func remember(ch:int,work:Dictionary) -> void:
    if not ch in CHAPTERS:return
    var row:Dictionary=pages.get(str(ch),{"both":0})
    row.progress=work.duplicate(true)
    pages[str(ch)]=row


func file(ch:int,path:int) -> void:
    if not ch in CHAPTERS or not path in [0,1]:return
    var row:Dictionary=pages.get(str(ch),{"both":0})
    if int(row.get("route",-1))==OLD:row.both=3
    row.route=path
    row.both=int(row.both)|(1<<path)
    row.progress={}
    pages[str(ch)]=row


func _number(value:Variant,upper:int) -> bool:
    return typeof(value) in [TYPE_INT,TYPE_FLOAT] and is_finite(value) and value==int(value) and value>=0 and value<=upper


func restore(data:Variant,sealed:int,negatives) -> bool:
    if not data is Dictionary:return false
    var clean:={}
    for key in data:
        if not key is String or not key in ["1","2","3","4","6"]:return false
        var row=data[key]
        if not row is Dictionary or not row.get("progress") is Dictionary or not _number(row.get("both"),3):
            return false
        var history:=int(row.both)
        var copy:={"both":history,"progress":{}}
        if row.has("route"):
            if not _number(row.route,OLD):return false
            var done:=int(row.route)
            if (done<OLD and not (history&(1<<done))) or (done==OLD and history>0):return false
            copy.route=done
        elif history!=0:return false
        for k in row.progress:
            var value=row.progress[k]
            if k in ["a","b"]:
                if not value is Array or value.size()>20:return false
                var valid:=[]
                for n in value:
                    if not _number(n,32767):return false
                    valid.append(int(n))
                copy.progress[k]=valid
            elif k in ["x","side","pin"] and _number(value,16384):
                copy.progress[k]=int(value)
            else:return false
        if not copy.progress.is_empty():
            if int(copy.progress.get("side",2))>2 or int(copy.progress.get("pin",0))>2:return false
            for side in 2:
                var path:String="ab"[side]
                if not copy.progress.has(path):continue
                var proof:=preload("res://reconstruction/crossings/proof.gd").new()
                # An older layout is brought up to date. Only an impossible value rejects the save.
                proof.open(CHAPTERS.find(int(key)),side)
                if not proof._restore(copy.progress[path]):return false
                copy.progress[path]=proof.snapshot()
        if copy.get("route",-1)!=OLD and not ready(int(key),negatives):return false
        clean[key]=copy
    for ch in CHAPTERS:
        if (sealed & (1<<ch)) and not clean.get(str(ch),{}).has("route"):return false
    pages=clean
    return true
