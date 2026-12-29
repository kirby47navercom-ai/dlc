extends RefCounted
## 답을 고르는 것과 근거를 대는 것은 다른 판단이다. 번호 대신 원래 카드의 식별자를 저장한다.
var account: Resource
var claims: Array
var cards: Array
var picks: Array[int] = [-1,-1,-1]
var cursor := 0
var question := 0
var error := -1
var checks := 0
var round := 0 # 0 before the objection, then the excuse on the table
var cross: bool:
    get: return round>0
var responses: Array:
    get: return _orders[maxi(0,round-1)]
var _orders: Array = []
var message := ""


func _order(n: int, rng: RandomNumberGenerator) -> Array:
    var out:=range(n)
    for i in range(n-1,0,-1):
        var p:=rng.randi_range(0,i)
        var x=out[p]
        out[p]=out[i]
        out[i]=x
    return out


func open(source: Resource, episode: int, snapshot: Dictionary = {}) -> void:
    account=source
    picks.assign([-1,-1,-1])
    error=-1
    checks=0
    message=""
    var rng:=RandomNumberGenerator.new()
    rng.seed=991+episode*17
    claims=_order(3,rng)
    cards=_order(5,rng)
    _orders=[_order(3,rng)]
    for excuse in account.further: _orders.append(_order(3,rng))
    round=0
    var saved=snapshot.get("pins",[])
    if saved.size()==3:
        for i in 3:
            var choice:=int(saved[i])-1
            if choice>=0 and choice<(3 if i==0 else 5) and (i<2 or choice!=picks[1]):
                picks[i]=choice
    question=clampi(int(snapshot.get("page",0)),0,3)
    for i in question:
        if picks[i]<0:
            question=i
            break
    if account.deep and question==3 and picks==[0,0,1]:
        round=clampi(int(snapshot.get("round",0)),0,_orders.size())
    cursor=clampi(int(snapshot.get("cursor",0)),0,choices().size()-1)


func snapshot() -> Dictionary:
    return {"round":round,"pins":[picks[0]+1,picks[1]+1,picks[2]+1],"page":question,"cursor":cursor}


func choices() -> Array:
    return responses if cross else (claims if question==0 else cards)


func current_text(i: int) -> String:
    if picks[i]<0:
        return ""
    return account.claims[picks[i]] if i==0 else account.cards[picks[i]]


func select(n: int) -> void:
    round=0
    question=clampi(n,0,3)
    cursor=0
    if question<3 and picks[question]>=0:
        cursor=choices().find(picks[question])
    message=""
    error=-1


func move(direction: int) -> void:
    if question<3 or cross:
        cursor=posmod(cursor+direction,choices().size())
    message=""


func back() -> void:
    select(question if cross else maxi(0,question-1))


func excuse() -> Resource:
    return account.further[round-2] if round>1 else account


## Move on to the next excuse. False once every one has been answered.
func challenge() -> bool:
    if not account.deep or question!=3 or picks!=[0,0,1] or round>=_orders.size():
        return false
    round+=1
    cursor=0
    message=""
    return true


## What is said on the way to the current excuse.
func objection() -> String:
    if round<2: return account.challenge
    var answered: Resource=account.further[round-3] if round>2 else account
    return answered.reply+"\n"+excuse().challenge


func submit() -> bool:
    if cross:
        var reply:int=responses[cursor]
        if reply==0:
            return true
        message=excuse().remarks[reply-1]
        checks+=1
        return false
    if question<3:
        var picked: int=choices()[cursor]
        if question==2 and picked==picks[1]:
            message="한 기록만으로 두 의문을 모두 설명할 수 없다."
            return false
        picks[question]=picked
        if question==1 and picked==picks[2]:
            picks[2]=-1
        select(question+1)
        return false
    checks+=1
    if picks[0]!=0:
        var id:=picks[0]
        select(0)
        message=account.why[id-1]
    elif picks[1]!=0 or picks[2]!=1:
        var where:=1 if picks[1]!=0 else 2
        select(where)
        message=account.tips[where-1]
    else:
        return true
    error=question
    return false
