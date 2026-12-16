extends Control
## 기존 수첩의 검토 쪽에서만 여는 제보지와 주홍 친전.
const Paragraph=preload("res://interface/press/paragraph.gd")
const Archive=preload("res://growth/redaction/archive.tres")
const RIGHT:=["Result","Name","Effect","Keys","Divider","Next","NextKeys","Hint","Count"]
@export_range(.1,.4,.01,"suffix:s") var unfold:=.21
var _pages:=PackedStringArray()
var _index:=-1
var _desk
var _item
var _quote:=PackedStringArray()
var _letter: Resource
var _before: Array[bool]=[]
var _motion: Tween
@onready var _arrival:=position


static func attachments(state, id: String) -> PackedStringArray:
    var list:=PackedStringArray()
    if not state.research.proved(id):
        return list
    if state.has_report(state.CATALOG.report_pages.find(id)):
        list.append("제보지")
    for i in Archive.files.size():
        if state.has("ACH_COUNTER%d"%(i+1)) and Archive.files[i].related_page==id:
            list.append("주홍 친전")
    return list


func arrange(state, item: Resource) -> void:
    _desk=get_parent().get_parent()
    _item=item
    _pages=attachments(state,item.id)
    _quote.clear()
    _letter=null
    if "제보지" in _pages:
        _quote=state.CATALOG.reports[state.CATALOG.report_pages.find(item.id)].split("|")
    if "주홍 친전" in _pages:
        for file in Archive.files:
            if file.related_page==item.id:
                _letter=file
    _before.clear()
    for path in RIGHT:
        _before.append(get_parent().get_node(path).visible)
    shut()


func settle() -> void:
    if _motion and _motion.is_valid():
        _motion.custom_step(unfold * 2.0)


func shut() -> void:
    if _motion:
        _motion.kill()
    hide()
    _index=-1
    for i in _before.size():
        get_parent().get_node(RIGHT[i]).visible=_before[i]
    if _desk:
        var extra: String="" if _pages.is_empty() else "    F  "+_pages[0]
        if _desk.registry.film(_item.id):
            extra += "    L  필름 다시 보기"
        if _desk.registry.related(_item.id):
            extra += "    R  돌아가기" if _desk.registry.review_origin else "    R  앞선 물증"
        _desk.commands_for("E  물증 목록    V  조사 대화"+extra+"    Esc  현장으로")


func dialogue() -> String:
    return _letter.margin if visible and _pages[_index]=="주홍 친전" else ""


func turn() -> bool:
    if _pages.is_empty():
        return false
    _index+=1
    if _index>=_pages.size():
        shut()
        return true
    for path in RIGHT:
        get_parent().get_node(path).hide()
    var witness:=_pages[_index]=="제보지"
    $File.text=_pages[_index]+("    %d / %d"%[_index+1,_pages.size()] if _pages.size()>1 else "")
    $Title.text=_desk.registry.FILES.files[_desk.registry.FILES.district(_item.id)].region if witness else _letter.title
    $Quote.text=Paragraph.balance($Quote,"“"+_quote[0]+"”" if witness else _letter.keepsake)
    $Source.text=_quote[1] if witness else _letter.region
    $Detail.text=Paragraph.balance($Detail,_quote[6] if witness else _letter.margin.get_slice("\n",0).get_slice("|",1))
    $Tag.text="노라 린덴"
    var more: String="    F  "+_pages[_index+1] if _index+1<_pages.size() else ""
    _desk.commands_for("E  접기"+more+("" if witness else "    V  오토와 대화")+"    N  현장으로")
    if _motion:
        _motion.kill()
    show()
    _motion=create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    _motion.tween_property(self,"position",_arrival,unfold).from(_arrival+Vector2(19,-25))
    _motion.tween_property(self,"rotation",.009,unfold).from(.071)
    _motion.tween_property(self,"modulate:a",1.0,unfold*.7).from(.0)
    _motion.tween_property($Strike,"scale:x",1.0,unfold).from(.0).set_delay(unfold*.67)
    if _desk.turn.reduced:
        settle()
    return true
