extends RefCounted
## 이동과 확인을 분리한다. 영상을 멈추거나 소리를 꺼도 같은 기록을 읽을 수 있다.
## 노트에 남는 것은 입력과 실측값뿐이다. 검증 결과는 현장에서만 확정한다.
# Keep bookmarks 1 and 2 on the same hints in earlier saves.
const INK_ORDER := [0,3,1,2]

var slot := 0
var cursor := 0
var values := []
var samples := []
var pins := []
var notes := []
var phase := 0
var mark := 0
var selected := -1
var hint := 0
var message := ""
var fault := false
var solved := false
var changed := false
var pulse := 0
var sound := ""
var manual: Resource
var _before_reset: Dictionary = {}


func open(index: int, data: Resource, prior: Dictionary={}) -> void:
    slot=index
    manual=data
    reset()
    # 인덱스는 아래의 각 기구가 실제로 사용할 범위를 다시 검사한다.
    if prior.is_empty() or int(prior.get("page",-1)) != slot:
        return
    var v: Array=prior.get("values",[])
    if v.size()!=values.size():
        return
    values=v.duplicate()
    phase=int(prior.get("round",0))
    mark=int(prior.get("visited",0))
    selected=int(prior.get("focus",0))-1
    samples=prior.get("samples",[]).duplicate()
    pins=prior.get("pins",[]).duplicate()
    notes=prior.get("notes",[]).duplicate()
    hint=maxi(0,INK_ORDER.find(int(prior.get("ink",0))))
    if not valid():
        reset()
    cursor=clampi(int(prior.get("cursor",0)),0,rows().size()-1)


func snapshot() -> Dictionary:
    return {"page":slot,"cursor":cursor,"round":phase,"values":values.duplicate(),"ink":INK_ORDER[hint],
        "visited":mark,"samples":samples.duplicate(),"pins":pins.duplicate(),"notes":notes.duplicate(),"focus":selected+1}


func reset() -> void:
    _before_reset = {}
    phase=0
    mark=0
    selected=-1
    cursor=0
    hint=0
    pulse=0
    fault=false
    solved=false
    message=""
    sound=""
    samples=[]
    pins=[]
    notes=[]
    changed=false
    values=initial().duplicate()


func within(numbers:Array, cap:int) -> bool:
    for n in numbers:
        if n<0 or n>cap:
            return false
    return true


func permutation(count:int) -> bool:
    var a:=values.duplicate()
    a.sort()
    return a==range(count)


func indices(count:int) -> bool:
    return selected>=-1 and selected<count


func toggle(index:int, bit:=1) -> void:
    values[index]=int(values[index])^bit


func cycle(index:int, delta:int, size:int) -> void:
    values[index]=posmod(int(values[index])+delta,size)


func exchange(index:int, delta:int) -> void:
    var other:=posmod(index+delta,values.size())
    var value: int=values[index]
    values[index]=values[other]
    values[other]=value
    cursor=other


func bit_count(bits:int) -> int:
    var count:=0
    while bits>0:
        bits &= bits-1
        count+=1
    return count


func flag_test(i:int, limit:int) -> bool:
    if not (mark & (1<<i)) and bit_count(mark)>=limit:
        return reject("다른 핀을 먼저 뽑아 자리를 만든다.")
    mark ^= 1<<i
    return true


func reject(why:String) -> bool:
    message=why
    fault=true
    return false


func note(line:String, cue:="") -> bool:
    message=line
    sound=cue
    return false


func can_restore() -> bool:
    return not _before_reset.is_empty()


func _reset_or_restore() -> void:
    # Keep the measurements for this open instrument until another edit.
    # Save files still contain only the player's current readings.
    if can_restore():
        open(slot, manual, _before_reset)
        note("초기화 전 측정값을 복구했다.")
    else:
        var before := snapshot()
        reset()
        if before != snapshot():
            _before_reset = before
        note("이 장치의 측정값을 처음으로 돌렸다.")
    changed = true


func input(code:int) -> bool:
    if solved:
        return false
    if code not in [KEY_W,KEY_UP,KEY_S,KEY_DOWN,KEY_A,KEY_LEFT,KEY_D,KEY_RIGHT,
            KEY_E,KEY_KP_ENTER,KEY_ENTER,KEY_SPACE,KEY_H,KEY_R]:
        changed=false
        return false
    changed=true
    sound=""
    message=""
    fault=false
    match code:
        KEY_W,KEY_UP,KEY_S,KEY_DOWN:
            cursor=posmod(cursor+(1 if code in [KEY_DOWN,KEY_S] else -1),rows().size())
        KEY_A,KEY_LEFT,KEY_D,KEY_RIGHT:
            _before_reset.clear()
            turn(1 if code in [KEY_RIGHT,KEY_D] else -1)
        KEY_E,KEY_KP_ENTER,KEY_ENTER,KEY_SPACE:
            _before_reset.clear()
            pulse+=1
            solved=verify()
        KEY_H:
            hint=(hint+1)%INK_ORDER.size()
        KEY_R:
            _reset_or_restore()
    return solved


func initial() -> Array:
    return []


func valid() -> bool:
    return false


func rows() -> Array:
    return []


func chart() -> Dictionary:
    return {}


func turn(_n:int) -> void:
    pass


func verify() -> bool:
    return false


func verb() -> String:
    return "검증"


func adjustment() -> String:
    return "조절"


func instruction() -> String:
    return manual.instructions[slot]


func indication() -> String:
    return message


func clue() -> String:
    if hint==1:
        return manual.landmarks[slot]
    return manual.hints[slot*2+hint-2] if hint>1 else ""
