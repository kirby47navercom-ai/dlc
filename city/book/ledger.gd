extends Control
## 수첩의 두 번째 펼침면. 구매 수, 실제 지출, 현장 조건은 현재 저장에서 읽는다.
const Archive = preload("res://growth/redaction/archive.tres")
const Data = preload("res://growth/press/editions.tres")
@export_range(0.1,0.4) var turn_time := 0.2
var _turn: Tween


func _fit(label: Label, line: String, limit: float, start_size: int) -> void:
    var font := label.get_theme_font("font")
    var width := font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,start_size).x
    label.add_theme_font_size_override("font_size",clampi(floori(start_size*limit/maxf(width,1.0)),18,start_size))
    label.text = line


func summary(state, slip: Node) -> void:
    var i: int = state.pending_case()
    var next: Label = slip.get_node("Next")
    if i != -1:
        var where: String = Archive.files[i].region if state.case_ready(i) else Archive.location(state,i)
        next.text = Archive.files[i].title + "   /   " + where
    elif state.relay_open():
        var visits := int(state.runs.get("relay_wins",0))
        next.text = "의회 탑    G   연쇄 역전"
        if visits > 0:
            next.text += "   ·   성공 %d회" % visits
    else:
        next.text = "주홍 균열 세 사건 해결   ·   결전 보호 +1"
    _fit(next,next.text,396,22)
    var jobs: String = state.commission_line()
    _fit(slip.get_node("Jobs"),jobs if jobs else "심문을 복원하면 우체국 의뢰가 열린다.",395,21)


func _files(state) -> void:
    var solved := 0
    for i in Archive.files.size():
        var slot := get_node("File%d" % i)
        var id := "ACH_COUNTER%d" % (i+1)
        var complete: bool = state.has(id)
        var available: bool = state.case_ready(i)
        solved += int(complete)
        var tag: String = "해결" if complete else ("수사 가능" if available else "미개방")
        slot.get_node("Status").text = tag
        slot.get_node("Name").text = Archive.files[i].title
        slot.get_node("Note").text = Archive.location(state,i)
        slot.get_node("Icon").modulate = Color.WHITE if complete or available else Color("c9b394")
        var prize: Vector2i = state.CATALOG.breach_reward[i]
        var reward := "우표 %d장  ·  %d XP  ·  %s" % [prize.x+2+int(state.has("ANI_06")),prize.y+15,state.entry(id).title]
        if complete:
            match i:
                0: reward = "추가 우표 %d장까지 균열 %d회" % [state.CATALOG.red_stamps,state.CATALOG.red_interval-int(state.runs.get("red",0))]
                1: reward = "반복 활동 경험치 +%.0f%%" % (100.0*state.CATALOG.report_xp_boost)
                2: reward = "결전 보호 +1회   ·   수리 후 의회 탑에서 G"
        _fit(slot.get_node("Bonus"),reward,467,20)
    $Count.text = "해결   %d / %d" % [solved,Archive.files.size()]
    var order: String = state.commission_line()
    $Job.text = "심문을 복원하면 우체국 의뢰를 받는다." if order.is_empty() else "우체국 의뢰\n"+order


func _investments(state) -> void:
    var amounts: Dictionary = state.invested()
    var i := 0
    var paid := 0
    var threes := 0
    var fours := 0
    for branch in Archive.BRANCHES:
        var count: int = state.count_branch(branch)
        var total := 0
        for entry in state.upgrades:
            total += int(entry.id.begins_with(branch+"_"))
        var row := get_node("Family%d" % i)
        row.get_node("Name").text = Archive.BRANCHES[branch]
        row.get_node("Bought").text = "%d / %d" % [count,total]
        row.get_node("Cost").text = "%d장" % amounts[branch]
        paid += int(amounts[branch])
        threes += int(count >= 3)
        fours += int(count >= 4)
        i += 1
    var tier: int = state.resonance()
    $Total.text = "우표  %d장 투자" % paid
    $Step0/Rule.text = "세 계열에 세 개씩    ·    %d / 3계열" % mini(3,threes)
    $Step1/Rule.text = "다섯 계열에 네 개씩    ·    %d / 5계열" % mini(5,fours)
    $Step2/Rule.text = "모든 기본 기능    ·    %d / %d개" % [state.count_branch(""),state.upgrades.size()]
    for n in 3:
        var done := get_node("Step%d/Done" % n)
        done.visible = tier > n
    var lines: String = Data.first_order if tier == 0 else (Data.combo if tier == 1 else Data.chain)
    if tier == 3 and state.runs.get("album",0) >= state.Album.CENTER:
        var sealed: String = Data.caught if state.runs.get("album",0) == state.Album.CENTER else Data.miss
        lines = sealed.get_slice("\n",0) + "\n" + sealed.get_slice("\n",2)
    _fit($First, Data.short_line(lines.get_slice("\n",0)),551,28)
    _fit($Second, Data.short_line(lines.get_slice("\n",1)),551,28)


func display(state) -> void:
    if _turn: _turn.kill()
    _files(state)
    _investments(state)
    show()
    position.x = 0.0
    modulate.a = 1.0
    if state.has("UI_GUIDE"):
        _turn = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
        _turn.tween_property(self,"position:x",0,turn_time).from(33.0)
        _turn.tween_property(self,"modulate:a",1,turn_time).from(0.27)
