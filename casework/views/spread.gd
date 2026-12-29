extends Control
## The visible sheet changed ink after it was laid down, so the next turn needs a new print of it.
signal reprint
## 지면 구성, 활자, 사진과 잉크. 입력이나 게임 규칙은 이 씬에 두지 않는다.
const Typeset = preload("res://interface/language/typeset.gd")
const Paragraph=preload("res://interface/press/paragraph.gd")
const Enclosure=preload("res://casework/views/enclosure.gd")
const Manual = preload("res://casework/manual.tres")
const Exposure = preload("res://casework/onsite/exposure.gd")
const CUTS := {"trail":"plunge","weight":"spring","rails":"airstep","cool":"rise","glass":"sail","roller":"rise","wing":"airstep"}
const ANIMATE = preload("res://growth/film/frames.tres")
const INK := Color("18394c")
const RED := Color("9a3326")
const GREEN := Color("186363")
const BROWN := Color("64452e")
@export_range(.08,.4,.01) var settle := .17
@export_range(.04,.3,.01) var selection := .11
@export_group("수사 수첩 속지")
@export var experiment_scene: PackedScene
@export var board_scene: PackedScene
@export var review_scene: PackedScene
@export var reason_scene: PackedScene
@export var revision_scene: PackedScene
@onready var index: Control = $Index
@onready var _current: Control = $Index
var lab: Control:
    get:
        if not lab:
            lab = _sheet(experiment_scene)
        return lab
var panel: Control:
    get:
        if not panel:
            panel = _sheet(board_scene)
        return panel
var revision: Control:
    get:
        if not revision:
            revision = _sheet(revision_scene)
        return revision
var reason: Control:
    get:
        if not reason:
            reason = _sheet(reason_scene)
        return reason
var review: Control:
    get:
        if not review:
            review = _sheet(review_scene)
        return review
var gauge:
    get: return lab.get_node("Gauge")
var insert:
    get: return review.get_node("Enclosure")
@onready var commands = $Commands
@onready var turn := $"../Turn"
var registry
var _tween: Tween
var _slide: Tween
var _stamp: Tween
var _clock := 0.0
var _animation := &""
var _studying := false
var _frame := 0.0


func _ready() -> void:
    turn.motion_changed.connect(_settle_motion)


func _sheet(scene: PackedScene) -> Control:
    var sheet: Control = scene.instantiate()
    sheet.hide()
    add_child(sheet)
    move_child(sheet, $Band.get_index())
    return sheet


func reset_gauge() -> void:
    if has_node("Experiment"):
        gauge.reset()


func _settle_motion() -> void:
    if not turn.reduced:
        return
    if has_node("Review"):
        insert.settle()
        $Review/Card/ProofPrint.settle()
    for tween in [_tween, _slide, _stamp]:
        if tween and tween.is_running():
            tween.custom_step(1.0)


func show_page(node: Control) -> void:
    # The index photograph and the argument card share the selection tween.
    # Finish the outgoing one before the next page can replace it mid-fade.
    if _slide and _slide.is_valid():
        _slide.custom_step(selection + 0.01)
    _slide = null
    if has_node("Review") and insert.visible:
        insert.shut()
    if _current != node:
        _current.hide()
        _current = node
        _current.show()
    if node.name != &"Experiment":
        reset_gauge()
    _studying = false
    _animation = &""
    _clock = 0.0
    set_process(node == index or node.name == &"Review")


func appear() -> void:
    if _tween:
        _tween.kill()
    position = Vector2(-18,43)
    rotation = -0.019
    modulate.a = 0.0
    scale = Vector2.ONE*.952
    _tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    _tween.tween_property(self,"position",Vector2.ZERO,settle)
    _tween.tween_property(self,"rotation",0.0,settle)
    _tween.tween_property(self,"modulate:a",1.0,settle*.65)
    _tween.tween_property(self,"scale",Vector2.ONE,settle)
    _tween.finished.connect(reprint.emit)
    _settle_motion()


func _process(delta: float) -> void:
    _clock += delta
    if _studying:
        var k := int(_clock*18.0)%67
        var current := k if k<28 else 0
        $Index/Exhibit/Reading.frame = ANIMATE.sample(&"look",current,28,registry.state.motion_stage())
    elif _animation:
        var movie: AnimatedSprite2D = $Review/Card/Motion
        var bank := movie.sprite_frames
        var total := bank.get_frame_count(_animation)
        var loop := bank.get_animation_loop(_animation)
        var rate := bank.get_animation_speed(_animation)
        _frame = fposmod(_frame+delta*minf(25.0,rate),total if loop else total+8)
        movie.frame = ANIMATE.sample(_animation,mini(total-1,int(_frame)),total,registry.state.motion_stage())


func commands_for(words: String) -> void:
    commands.display(words,21,1360)


func _tag(node: Label, message: String, color: Color) -> void:
    if node.autowrap_mode != TextServer.AUTOWRAP_OFF:
        node.text = Paragraph.balance(node,message,0,node == get_node_or_null("Board/Help"))
    else:
        node.text = message
    node.add_theme_color_override("font_color",color)


func _names(page: Resource) -> String:
    var names := PackedStringArray()
    for id in page.instruments:
        var title: String=Manual.names[Manual.ids.find(id)]
        for sample in page.samples:
            if sample.fits(id):
                title=sample.title
        names.append(title)
    return "   ·   ".join(names)


# The evidence sheet, notebook, and station mechanism show the same hands.
# Cover the dial in the catalogue until the player actually picks it up.
func _exhibit(slot: TextureRect, art: Texture2D, id: String, catalogue := false) -> void:
    var clock: bool = art == preload("res://art/city/watch.tres") and registry.FILES.district(id) == 1
    slot.texture = null if clock else art
    var wax := slot.get_node_or_null("CensorMark")
    if wax: wax.visible = art == preload("res://interface/keepsake/seal.svg")
    var dial := slot.get_node_or_null("Watch")
    if dial:
        dial.visible = clock and (not catalogue or registry.exists("watch"))
        if clock and not dial.visible:
            slot.texture = preload("res://art/inquiry/lens.tres")


func _thumbnail(item: Control, page: Resource, which: bool) -> void:
    var face: TextureRect = item.get_node("Draw")
    _exhibit(face, page.art, page.id, true)
    var done: bool = registry.data.proved(page.id)
    var enabled: bool = registry.can_open(page)
    face.modulate.a = 1.0 if which or done or enabled else 0.59
    var nameplate: Label = item.get_node("Name")
    _tag(nameplate,page.title,INK if which or enabled else BROWN)
    var caption := "입증" if done else "검증 가능" if enabled else "현장 조사"
    if not done and not enabled:
        if registry.prerequisite(page):
            caption = "단서 필요"
        elif registry.unmet(page):
            caption = "복원 필요"
        elif page.rooftop>=0 and not registry.exists(page.id):
            caption = "고지대"
    if done:
        var notes:=Enclosure.attachments(registry.state,page.id)
        if not notes.is_empty():
            caption="친전 첨부" if "주홍 친전" in notes else "제보 첨부"
    elif enabled and registry.data.work.has(page.id):
        caption = "진행 중"
    item.get_node("State").write(caption)
    item.get_node("State").add_theme_color_override("font_color",GREEN if done else RED if which or enabled else BROWN)
    item.get_node("Wash").modulate = Color("f3bf67b5") if which else Color("fff4d943")


func contents(ch: int, selected: int, move := false) -> void:
    var folder: Resource = registry.FILES.files[ch]
    var complete: bool = registry.data.closed(ch)
    var n: int = registry.data.count(ch)
    $Index/District.text = folder.region
    $Index/Serial.text = "%02d    /    07" % (ch+1)
    $Index/Title.text = folder.heading(registry.data)
    for i in 6:
        _thumbnail($Index/List.get_child(i),folder.pages[i],i==selected)
    $Index/Tape.modulate = RED if selected==6 else INK
    $Index/String.text = "가설과 반증" if not complete else "확정한 기록"
    $Index/Total.text = "물증   %d / 6" % n
    var note := ""
    var hint := ""
    var status := ""
    var verb := "확인"
    var extra := ""
    var page: Resource = folder.pages[mini(5,selected)]
    var photo: TextureRect = $Index/Exhibit/Evidence
    var animate: bool = registry.state.has("ANI_01") or registry.state.prior_film
    $Index/Exhibit/Sketch.visible = not animate
    $Index/Exhibit/Reading.visible = animate
    _studying = animate
    if move and not turn.reduced:
        if _slide:
            _slide.kill()
        photo.pivot_offset = photo.size*0.5
        photo.rotation = -.095
        photo.modulate.a = .48
        _slide = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        _slide.tween_property(photo,"rotation",.0,selection)
        _slide.tween_property(photo,"modulate:a",1.0,selection)
    if selected==6:
        photo.get_node("Watch").hide()
        photo.texture = preload("res://art/slices/stamp.tres")
        $Index/Sub.text = "사건 정리"
        $Index/Question.text = folder.hypotheses[folder.supported] if complete else "여섯 가지 사실을 모두 설명하는 가설은?"
        $Index/Subhead.text = "확정한 사실" if complete else "가설 대조" if n==6 else "남은 물증  %d점" % (6-n)
        note = folder.restored if complete else "주장마다 반박할 물증을 연결하고 가설을 하나 고른다." if n==6 else "물증을 모두 검증하고 돌아온다."
        status = "사건 기록" if complete else "확인한 사실은 다음 사건의 수사 도구가 된다."
        verb = "가설 보기" if complete else "실 연결" if n==6 else "남은 물증"
    else:
        _exhibit(photo, page.art, page.id, true)
        if registry.data.proved(page.id):
            $Index/Sub.text = "확인한 사실  %02d" % (selected+1)
            $Index/Question.text = page.brief if page.brief else page.finding
            $Index/Subhead.text = "복원   ·   " + page.restoration
            note = page.ability
            hint = page.shortcut
            verb = "상세 기록"
        else:
            var secured: bool=page.rooftop>=0 and registry.data.records.has(page.id)
            $Index/Sub.text = tr("확보한 물증  %02d") % (selected+1) if secured else "조사 기록  %02d" % (selected+1)
            $Index/Question.text = "다락의 계산서가 가리키는 찻상은 어디에 있을까?" if page.id=="cups" and registry.room_locked(page) else page.question
            note = registry.advice(page)
            var prior: Resource = registry.prerequisite(page)
            var part: String = registry.unmet(page)
            var available: bool = registry.can_open(page)
            $Index/Subhead.text = "이어서 검증" if available and registry.data.work.has(page.id) else "검증 준비" if available else "앞선 물증" if prior else "도구 복원" if part else "물증의 행방"
            if prior:
                verb = "앞선 물증"
            elif part:
                verb = "작업대 안내"
                if registry.zone>=0 and registry.game and registry.game.growth.supply_for(part):
                    verb = "균열 안내"
                elif registry.state.has("ECO_CALL") or (registry.game and registry.game.growth.near_offer()):
                    verb = "작업대"
            elif registry.room_locked(page) and registry.exists(page.id):
                hint = registry.room_tip(page)
                verb = "거리로"
            elif available:
                verb = "검증 시작"
            else:
                note = registry.location(page)
                hint = registry.route_tip(page)
                verb = "추적 해제" if registry.tracking==page.id else "현장 추적"
            status = _names(page)
            if not prior and not hint and page.promise:
                hint = page.promise
    if selected==6 and n==6 and registry.zone>=0 and ch in registry.data.crossings.CHAPTERS:
        var lens=registry.data.crossings
        var account:Resource=load("res://reconstruction/crossings/%s.tres"%lens.SLUGS[lens.CHAPTERS.find(ch)])
        var path:int=lens.route(ch)
        if path<0:
            photo.texture=preload("res://art/inquiry/lens.tres")
            $Index/String.text="거리 수사"
            $Index/Subhead.text="거리 수사    ·    "+account.title
            $Index/Question.text=account.caption[0]+"\n"+account.caption[1]
            note="되찾은 감각을 거리에서 쓴다. 두 곳 가운데 한 곳을 확인하면 가설을 검증할 수 있다."
            status=account.markings[0]+"    /    "+account.markings[1]
            if registry.return_for_survey(ch):
                hint=registry.site_tip(ch)
                note="주조소의 저울 뒤 선반을 살핀다." if ch==2 else "공중 인쇄소에서 필름 세 장을 영사한다."
            verb="거리로"
        else:
            if path<2:
                status=account.recalls[path]
                hint=account.benefits[path].trim_suffix(" 복원")+" 복원"
            extra="    L  재수사"
    elif ch>0 and registry.data.proved("tape"):
        extra = "    V  증언"
    if selected<6 and registry.film(page.id):
        extra += "    L  필름 다시 보기"
    if ch == registry.zone and ch > 0 and registry.game and registry.game.has_method("challenge_open") and registry.game.challenge_open():
        var witness = registry.game.chapter
        $Index/Sub.text = tr("%s  ·  증언 반박 가능") % tr(witness.speaker)
        if selected < 6 and page.id == witness.challenge_until and registry.can_open(page):
            status = "이 물증을 입증하면 반박 기회가 끝난다."
    $Index/Note.text = Paragraph.balance($Index/Note,note)
    $Index/Question.text = Paragraph.balance($Index/Question,$Index/Question.text,0,true)
    $Index/Steps.text = Paragraph.balance($Index/Steps,status,0,true)
    var key_width: float = $Index/Hint.display(hint,21,540)
    $Index/Alternative.visible = key_width<=0 and (hint or not registry.data.facts.is_empty())
    $Index/Alternative.text = hint if hint else ("수사 규칙   %d / 42" % registry.data.facts.size())
    var paging := "A / D  사건    " if registry.chapter()>0 else ""
    commands_for(paging+"W / S  물증    E  "+verb+extra+"    Esc  덮기")


var _district := 0


func experiment(model, tips: int) -> void:
    var page: Resource = model.page
    var index_kind := Manual.ids.find(model.kind)
    _district = registry.FILES.district(page.id)
    lab.get_node("Title").text = page.title
    Typeset.line($Experiment/Title)
    $Experiment/District.text = registry.FILES.files[registry.FILES.district(page.id)].region
    $Experiment/Serial.text = "검증    %02d  /  %02d" % [model.slot+1,model.route.size()]
    $Experiment/Question.text = Paragraph.balance($Experiment/Question,page.question)
    _exhibit($Experiment/Frame/First, page.art, page.id)
    var probe: bool = model.study!=null and model.study.sample.kind=="magnet"
    var mono: bool = probe and not registry.state.has("GFX_01")
    var cut: Material = preload("res://casework/observations/silver.tres") if mono else preload("res://art/city/ink.tres")
    $Experiment/Frame/First.material=cut
    $Experiment/Frame/Second.material=cut
    $Experiment/Frame/Compare.visible=not probe
    _exhibit($Experiment/Frame/Second,preload("res://casework/observations/lodestone.svg") if probe else page.other,page.id)
    $Experiment/Frame/Second/Rubbing.visible = page.id == "glass"
    if page.id == "glass":
        $Experiment/Frame/Second.texture = null
    $Experiment/Heading.text = Manual.names[index_kind]
    Typeset.line($Experiment/Heading)
    $Experiment/Rule.text = Paragraph.balance($Experiment/Rule,Manual.rules[index_kind])
    gauge.display(model,registry.data.facts)
    if probe: gauge.get_node("Tray").insert.emulsion(cut)
    update_device(model,tips)
    if model.study:
        return
    var keys: String = Manual.keys[index_kind]
    if model.kind=="film" and model.paused:
        keys = keys.replace("정지","재생")
    commands_for(keys+"    E  검증    X  실행 취소    H  도움    Esc  뒤로")


func _inspect(study, tips: int, warning: String) -> void:
    var sample: Resource=study.sample
    if study.focus < sample.specimens.size():
        _exhibit($Experiment/Frame/Second,sample.specimens[study.focus],gauge.model.page.id)
    if sample.device:
        _write_inspection(study,tips,warning,study.readout())
        return
    var labels: String
    var count: String
    var comment: String
    match sample.kind:
        "magnet":
            labels="A / D  부위    F  자석 대기"
            count="자석 접촉" if study.parts[0] else "접근 전"
            comment="모자 천과 장식, 챙을 각각 눌러도 자석을 댈 수 있다."
            if study.parts[0]:
                comment="챙이 들리고 모자가 기울었다. 이 자리를 검증한다." if study.solved() else study.feedback()
        "lamps":
            labels="W / S  등불    A / D  빛 이동"
            count=sample.labels[study.focus]
            comment="빛이 하나로 모였다. 도장 밑에 세 줄이 보인다." if study.solved() else "양쪽 눈금의 밝은 고리는 빛이 닿은 자리다."
        "address":
            labels="W / S  줄 선택    F  확대"
            count="확대   %d / 3" % study.pins()
            comment="이 줄이 행선지인지 판단한다. 다른 줄도 확대해 볼 수 있다." if study.parts[0] else "선택한 줄에 돋보기를 대면 번진 인쇄 획이 또렷해진다."
        "joints":
            labels="A / D  밸브    F  열기·잠그기"
            count="본관 차단" if study.parts[1] else "압력 안정" if study.solved() else "압력 저하"
            comment="김이 멎었다. 바늘이 압력계의 빗금 구간을 가리킨다." if study.solved() else "핸들을 돌리면 김과 바늘의 움직임이 달라진다."
        "pulse":
            labels="F  캡슐 투입    A / D  접점"
            count="신호 도착" if study.parts[0] else "투입 전"
            comment="두 접점에 남은 흔적을 대조한다. 캡슐을 다시 넣어도 된다." if study.parts[0] else "캡슐을 누르면 배선을 따라 신호가 퍼진다."
        "watch":
            labels="W / S  항목    A / D  선택    F  앞뒤 보기"
            count="시계 뒷면" if study.parts[2]==1 else "시계 앞면"
            comment=["회중시계를 누르거나 F로 뒤집어 태엽을 확인한다.","태엽이 촘촘히 감겨 있다. 앞면의 바늘 주위를 살핀다.","두 면을 모두 살폈다. 시각과 원인을 함께 기록한다."][study.parts[2]]
        "stamp":
            labels="A / D  표본    W / S  조명    F  선택·해제"
            count="채취   %d / %d" % [study.pins(),study.pins(true)]
            comment=["왼쪽 빛은 홈을, 오른쪽 빛은 밑글자를 비춘다.","오른쪽에서 비추면 밑글자가 드러난다.","왼쪽에서 비추면 홈의 모양이 드러난다.","핀을 뽑으려면 같은 자리에 다시 꽂는다."][study.parts[2]]
        "stencil":
            labels="A / D  구멍판    W / S  줄 맞춤    F  날인"
            count="구멍판    Ⅰ" if study.parts[0]==0 else "구멍판    Ⅱ"
            comment="구멍판을 바꾸거나 줄을 옮긴 뒤에는 다시 찍는다."
            if study.parts[2]: comment="장부의 겹테와 시쇄에 찍힌 자리를 대조한다."
        "sextant":
            labels="A / D  관측창    W / S  거울 팔    F  각도 고정"
            if study.parts[2]&(1<<study.focus): labels="A / D  관측창    W / S  거울 팔    F  각도 풀기"
            count="고정 각도   %d / 2" % (int((study.parts[2]&1)!=0)+int((study.parts[2]&2)!=0))
            comment="눈금을 눌러 팔을 돌린다. 각도를 고정하면 나사에 흰 테가 생긴다." if study.parts[2]!=3 else "돔에 겹친 실선과 점선을 대조한다. 거울 팔을 돌리면 고정이 풀린다."
        "spectrum":
            labels="W / S  광원    A / D  이동    F  뒤집기"
            count="위 판" if study.focus==0 else "아래 판"
            comment=["두 빛이 겹치면 켜진다. 홈 밖의 빛은 ×로 남는다.","한쪽 빛만 켜진다. 겹치는 곳은 어두워진다.","아래 판의 빛이 닿으면 위쪽 빛이 사라진다."][sample.rule[0]]
        "clock":
            labels="W / S  조각    A / D  자리 이동    F  뒤집기"
            count="조각   %d / 4" % (study.focus+1)
            comment="시작 홈부터 같은 모양끼리 잇는다. 조각을 뒤집으면 양끝이 바뀐다."
        "film":
            labels="A / D  한 장씩    W / S  띠    F  핀    R  "+("정지" if study.running else "재생")
            count="고정   %d / 2" % (int(study.parts[0]!=6)+int(study.parts[1]!=6))
            comment="두 줄의 같은 칸은 같은 순간이다. 멈춘 채 한 장씩 넘길 수 있다."
            if study.paired_film():
                var pinned:bool=study.parts[0]!=6 or study.parts[1]!=6
                var verb:="고정 해제" if pinned else "이음새 고정" if sample.face=="cut" else "동시 고정"
                labels="A / D  한 장씩    F  "+verb+"    R  "+("정지" if study.running else "역재생" if sample.face=="cut" else "재생")
                count="고정 완료" if pinned else "고정 전"
                comment="윗줄 손짓과 바로 다음 말을 대조한다." if sample.face=="cut" else "같은 순간의 빛과 압력판을 함께 찍는다."
        "balance":
            labels="W / S  시료    A / D  접시    F  내리기"
            count="시료   %d / %d" % [study.parts.size()-study.parts.count(0),sample.rule[1]]
            comment="기울어진 쪽의 값이 더 크다. 한 접시에는 시료 하나만 올린다."
            if sample.rule[1]==1:
                labels="W / S  부품    D  올리기    F  내리기"
                comment="왼쪽의 납덩이는 움직이지 않는다.\n양쪽 무게가 같으면 저울이 수평이 된다."
            elif sample.face=="circuit":
                labels="A / D  플러그    W / S  오토·분배관    F  연결 전환"
                count="연결    %d / 3" % (study.parts.size()-study.parts.count(0))
                comment="플러그를 고르고 위쪽 계기를 눌러 연결한다."
                if study.solved(): comment="두 계기의 바늘이 일치한다. 양쪽에 사본 한 부씩을 남길 수 있다."
                elif not study.parts.has(0): comment="두 계기의 눈금을 맞춘다. 연결을 바꿔도 두 사본은 그대로 남는다."
    if sample.face=="punch":
        count="겹친 여백    %d / 3" % study.pins()
        comment="양쪽 빛을 번갈아 비춰 시험지와 대조한다." if study.parts[2]!=3 else "같은 여백을 한 번 더 누르면 빼낼 수 있다."
        if study.pins()>3: comment="세 장을 넘겼다. 다시 눌러 빼낸다."
    elif sample.face=="drum":
        labels="A / D  한 장씩    W / S  속도    F  시쇄    R  "+("정지" if study.running else "재생")
        count="시쇄    —"
        comment="종이가 들어오면 제동쇠로 시쇄를 찍는다. 멈춘 채 한 칸씩 돌려도 된다."
        if study.parts[0]!=6 and study.parts[0]==study.parts[1]:
            count="시쇄    %02d"%(study.parts[0]+1)
            comment="종이에 남은 세 줄과 테두리를 대조한다. 새로 찍으면 앞의 시쇄를 바꾼다."
    elif sample.face=="handoff":
        labels="A / D  장면 선택    W / S  줄 이동    F  핀    R  "+("정지" if study.running else "재생")
        count="고정   %d / 2" % (int(study.parts[1]!=6)+int(study.slip()>=0))
        comment="장면을 눌러 시각을 읽고, 전표에서 해당하는 줄을 고른다."
        if study.parts[1]!=6 and study.slip()>=0:
            comment="필름과 전표를 다시 누르면 핀을 뺄 수 있다."
    elif sample.face=="side_light":
        labels="A / D  줄 선택    W / S  조명    F  선택·해제"
        comment="옆빛과 정면 빛을 모두 비춰 감춰진 획을 살핀다."
        if study.parts[2]==3: comment="인주를 걷은 줄을 다시 누르면 도장이 돌아온다."
    elif sample.face=="notches":
        comment="왼쪽 빛은 반원을, 오른쪽 빛은 쐐기를 드러낸다."
    elif sample.face=="perforations":
        comment="왼쪽 빛은 구멍을, 오른쪽 빛은 글씨를 드러낸다."
    elif sample.face=="timetable":
        comment="빈칸의 양끝에서 시작해 조각 옆의 표시를 맞춘다."
    elif sample.face=="signal":
        comment="두 조각의 시간은 이어지지 않는다. 한쪽씩 멈춰 봐도 된다."
    _write_inspection(study,tips,warning,PackedStringArray([labels,count,comment]))


func _write_inspection(study, tips: int, warning: String, readout: PackedStringArray) -> void:
    var sample: Resource=study.sample
    var labels := readout[0]
    var count := readout[1]
    var comment := readout[2]
    if sample.source.is_empty():
        $Experiment/Frame/Caption.text="의뢰장   ·   잘린 턱끈" if sample.kind=="overlay" else "배달 모자   ·   자석"
    else:
        var source: Resource=registry.FILES.page(sample.source)
        var origin: int=registry.FILES.district(source.id)
        $Experiment/Frame/Caption.text="앞서 밝힌 것   ·   %s" % source.title if origin==_district \
                else "%d화에서 밝힌 것   ·   %s" % [origin+1,source.title]
    $Experiment/Heading.text=sample.title
    Typeset.line($Experiment/Heading)
    $Experiment/Rule.text=Paragraph.balance($Experiment/Rule,sample.task)
    $Experiment/Count.write(count)
    $Experiment/Pen.text="조사 요령   %d / 2" % tips if tips else "노라의 메모"
    var late: bool=not sample.late_tip.is_empty() and study.parts[1]==1
    var tip: String=sample.late_tip if late else sample.tip
    var hint: String=sample.late_hint if late else sample.hint
    var note: String=sample.memo if not tips else tip if tips==1 else hint
    $Experiment/Memo.text=Paragraph.balance($Experiment/Memo,note)
    _tag($Experiment/Comment,warning if warning else comment,RED if warning else INK)
    var verb: String=readout[3] if readout.size()>3 else "검증"
    var back_to_site := "    Tab  현장" if Exposure.supports(gauge.model,registry) else ""
    commands_for(labels+"    E  "+verb+"    X  실행 취소    H  도움"+back_to_site+"    Esc  뒤로")
    _fit_experiment()


func _fit_experiment() -> void:
    Typeset.line($Experiment/Frame/Caption)
    Typeset.line($Experiment/Pen)
    gauge.queue_redraw()


func update_device(model, tips: int, warning := "") -> void:
    gauge.help_level = tips
    if model.study:
        _inspect(model.study,tips,warning)
        return
    var kind: String = model.kind
    var page: Resource = model.page
    var j := Manual.ids.find(kind)
    var hint := ""
    var base: String = page.exhibit
    var comment: String = Manual.tips[j]
    var matched := 0
    var tally := ""
    var caption: String = page.captions[0]+"   ·   "+page.captions[3]
    if model.network:
        tally = "경유   %d / 3" % model.network.lit
    elif kind=="order":
        tally = "선택 칸   %d / 4" % (model.focus+1)
        caption = page.captions[model.values[model.focus]]
        base = page.relationship
        if not page.observations.is_empty():
            comment = page.observations[model.values[model.focus]]
    elif kind=="overlay":
        tally = "대조   %d / %d" % [model.plate+1,model.values.size()/3]
        if page.id=="punch":
            caption = "의뢰장   ·   "+("턱끈" if model.plate==0 else "초고")
            $Experiment/Frame/First.texture = preload("res://case/post/punch_slip.svg")
            _exhibit($Experiment/Frame/Second, page.other if model.plate==0 else preload("res://art/city/paper.tres"), page.id)
    else:
        for i in 4:
            matched+=int(model.reading(i)==model.reading(i,true))
        tally = "%d / 4  일치" % matched
        if kind=="film":
            tally = "정지   %d / 4" % matched if model.paused else "재생 중"
        if kind=="balance" and page.difficulty>2:
            comment = "첫 접시는 추 1·2·3의 합, 나머지는 각각 1·2, 2·3, 3·4의 합을 잰다."
    if not base:
        base = "    ·    ".join(page.captions)
    if model.solved():
        comment = "모든 기록이 맞물렸다. 검증을 마친다."
    elif kind=="overlay" and model.layer_ready():
        comment = "첫 번째 자국이 맞았다. 다음 원본을 포갠다."
    if kind=="film" and not model.paused and model.solved():
        comment = "두 필름이 맞았다. 정지한 뒤 검증한다."
    if tips:
        if model.solved() or (kind=="overlay" and model.layer_ready()):
            hint = base
        else:
            match tips:
                1: hint = Manual.landmarks[j]
                2: hint = _observe(model)
                3: hint = _nudge(model)
    $Experiment/Count.write(tally)
    $Experiment/Frame/Caption.text = caption
    $Experiment/Pen.text = "조사 요령   %d / 3" % tips if tips and hint!=base else "관찰 기록" if kind=="order" else "노라의 메모"
    $Experiment/Memo.text = Paragraph.balance($Experiment/Memo,hint if hint else base)
    _tag($Experiment/Comment,warning if warning else comment,RED if warning else INK)
    _fit_experiment()
    reprint.emit()


## After locating the relevant markings, describe the current discrepancy.
## The third hint offers a single edit. Both update after each turn and undo.
func _observe(model) -> String:
    if model.network:
        var flow = model.network
        if flow.arrived:
            return "출구에 먼저 닿았다. 아직 켜지지 않은 %d번까지 길을 되짚는다." % (flow.lit+1)
        if flow.exit_side>=0:
            return "흔적이 판 밖으로 샌다. 흰 모서리 안에서 어느 쪽으로 나가는지 살핀다."
        if flow.optical:
            return "빛이 같은 거울로 돌아온다. 흰 모서리 안의 거울을 살핀다."
        return "흰 모서리 안에서 흐름이 끊겼다. 압력이 들어오는 쪽에 관이 열려 있는지 본다."
    if model.kind=="overlay":
        var k: int = model.plate*3
        if model.values[k+2]:
            return "청록색 사본의 빗금이 금빛 원본과 다른 귀퉁이에 있다. 아직 밀지 않아도 된다."
        if model.values[k]!=model.reference[k]:
            return "각도는 맞다. 위아래 높이는 그대로 두고 두 장의 세로변부터 겹친다."
        return "세로변이 한 줄로 만났다. 이제 두 장의 위쪽 테두리를 살핀다."
    if model.kind=="order":
        for i in range(1,4):
            if model.values[i-1]>model.values[i]:
                return "지금 %d번째와 %d번째 장면은 앞뒤가 맞지 않는다. 각 장면의 기록을 비교한다." % [i,i+1]
    for i in 4:
        if model.values[i]==model.reference[i]: continue
        var row: String = model.page.captions[i]
        match model.kind:
            "stamp":
                var diff: int = model.impression(i,model.values[i]) ^ model.impression(i,model.reference[i])
                var dots := PackedInt32Array()
                for j in 13:
                    if diff & (1<<j): dots.append(j+1)
                return "‘%s’에서 왼쪽부터 %d번째와 %d번째 점이 다르다. 위아래를 짝지어 본다." % [row,dots[0],dots[1]]
            "balance":
                if i==0 and model.page.difficulty>2:
                    return "첫 저울과 셋째 저울에 함께 올라간 추를 뺀다. 남는 추는 하나다."
                return "‘%s’의 왼쪽 접시가 더 무겁다. 이 줄의 추를 덜어 낸다." % row if model.reading(i)>model.reading(i,true) else "‘%s’의 왼쪽 접시가 더 가볍다. 이 줄에 무게를 더한다." % row
            "spectrum":
                return "‘%s’에서 삼각형 아래의 띠를 찾는다. 사각 테두리가 그 띠에서 벗어나 있다." % row
            "clock":
                if i==0: return "맨 위 시계만 시각을 그대로 쓴다. 두 번째 시계부터는 간격이다."
                return "‘%s’의 바늘을 앞줄과 비교한다. 음수는 앞줄보다 이른 시각이다." % row
            "film":
                if not model.paused: return "영사 중에도 좌우 필름 사이의 간격은 같다. 정지하면 두 장을 나란히 볼 수 있다."
                return "‘%s’에서 필름 아래쪽의 눈금을 대조한다. 원본은 오른쪽이다." % row
    return ""


func _nudge(model) -> String:
    if model.solved():
        return ""
    if model.network:
        var joint: Vector2i = model.network.next_joint()
        if joint.x>=0:
            var at: Vector2i = model.network.cell(joint.x)
            return "한 가지 길은 %d행 %d열에서 %s 향한다. 여기에 닿는 각도를 살핀다." % [at.y+1,at.x+1,["오른쪽으로","아래로","왼쪽으로","위로"][joint.y]]
    elif model.kind=="overlay":
        var index: int = model.plate*3
        if model.values[index+2]!=0:
            return "사본의 접힌 귀가 오른쪽 위로 가도록 %d번 돌린다." % (4-model.values[index+2])
        for axis in 2:
            var diff: int = 4-model.values[index+axis]
            if diff:
                var where := ("오른쪽으로" if diff>0 else "왼쪽으로") if axis==0 else ("아래로" if diff>0 else "위로")
                return "사본을 %s %d칸 민다." % [where,absi(diff)]
    elif model.kind=="order":
        for i in 4:
            if model.values[i]!=i:
                return "%d번째 칸에는 ‘%s’ 장면을 놓는다. 그 뒤 나머지 관계도 확인한다." % [i+1,model.page.captions[i]]
    else:
        for i in 4:
            if model.values[i]!=model.reference[i]:
                var delta := posmod(model.reference[i]-model.values[i],model.period)
                if delta*2>model.period:
                    return "‘%s’에서 왼쪽으로 %d칸 돌린다." % [model.page.captions[i],model.period-delta]
                return "한 줄만 먼저 맞추려면 ‘%s’에서 오른쪽으로 %d칸 돌린다." % [model.page.captions[i],delta]
    return ""


func correct_memo(board, archived: bool) -> void:
    commands_for(revision.display(board.revision,archived))


func pull_thread(at := Vector2.INF) -> void:
    var active = $Board/Thread.board
    if active and active.inking:
        var ink: TextureRect = $Board/Findings.get_child(active.target).get_node("Ink")
        ink.modulate = Color("e9cd9742") if at.is_finite() else Color("aadfceba")
    $Board/Thread.pull(at)


func _rubbing(id: String) -> String:
    if not registry or not registry.data: return ""
    var source: String = {"boots":"rails","replace":"cool","paper":"draft"}.get(id,id)
    return source if registry.data.imprints(source)==3 else ""


func theory(board, message := "", archived := false) -> void:
    var folder: Resource = board.book
    $Board/Version.text = Paragraph.balance($Board/Version,folder.hypotheses[board.versions[board.theory]])
    $Board/Theory.text = "가설    %d / 3" % (board.theory+1)
    $Board/Linked.text = "연결    %d / 6" % board.linked()
    $Board/Name.text = folder.title
    $Board/Status.add_theme_color_override("font_color",INK)
    $Board/Request.text = "주장마다 반박할 물증을 한 점씩 댄다."
    for i in 6:
        var left := $Board/Claims.get_child(i)
        var right := $Board/Findings.get_child(i)
        var claim: Resource = folder.pages[board.claims[i]]
        var fact: Resource = folder.pages[board.findings[i]]
        var traced: bool = board.inking and i==board.target
        var picked: bool = i==board.row
        var linked: bool = board.wire(i)>=0
        left.get_node("Ink").modulate = Color("ffca78ba") if picked else Color("e9cd9742")
        right.get_node("Ink").modulate = Color("aadfceba") if traced or (not board.inking and i==board.wire(board.row)) else Color("e9cd9742")
        _tag(left.get_node("Words"),claim.disputed,INK if not board.reviewed else GREEN if board.correct(i) else RED)
        var photo := _rubbing(fact.id)
        var printout := right.get_node("Rubbing")
        var text: Label = right.get_node("Words")
        printout.visible=not photo.is_empty()
        if printout.visible:
            printout.present(photo,1,true,true)
        text.offset_right=489 if printout.visible else 557
        _tag(text,fact.finding,INK if traced else Color("382919"))
        left.get_node("Pin").modulate.a = 1.0 if picked or linked else .45
        right.get_node("Pin").modulate.a = 1.0 if traced or board.pins.has(board.findings[i]+1) else .45
    var notes: Dictionary = registry.state.PENCIL.marked(registry.state.runs,board) if not archived and registry and registry.state else {}
    $Board/Thread.show_links(board,notes)
    if archived:
        $Board/Status.text = "여섯 기록과 물증이 맞물렸다."
        _tag($Board/Help,"바로잡은 메모를 다시 읽을 수 있다.",GREEN)
        commands_for("F  메모 다시 읽기    E  목록    Esc  보관")
        return
    $Board/Status.text = "주장 %d   ·   물증 %d" % [board.row+1,board.target+1] if board.inking else "주장을 골라 실을 뽑는다."
    var hint := "가설과 여섯 줄이 함께 맞아야 한다."
    var marked: int = board.last_tied if board.last_tied >= 0 else board.row
    var action := "잇기" if board.inking else "선택"
    if board.occupied():
        var swap: bool = board.wire(board.row)>=0
        action = ("교환" if swap else "옮기기") if board.replacing else "확인"
        hint = "이미 다른 실이 걸려 있다."
        if board.replacing:
            hint = "한 번 더 누르면 두 실을 맞바꾼다." if swap else "한 번 더 누르면 기존 실을 풀고 잇는다."
    if message:
        _tag($Board/Help,message,RED)
    elif board.clue_step:
        if board.occupied():
            _tag($Board/Status,hint,RED)
        var claim = folder.pages[board.claims[board.row]]
        var note := tr("검토할 물증    ·    오른쪽 %d번째 카드") % (board.findings.find(board.claims[board.row])+1) if board.clue_step==3 else tr(claim.thread_clues[board.clue_step-1])
        _tag($Board/Help,tr("단서 %d/3  ·  %s") % [board.clue_step,note],GREEN)
    elif not board.inking and notes.has(marked):
        $Board/Status.text = tr("연필 메모   ·   주장 %d ↔ 물증 %d") % [marked+1,board.wire(marked)+1]
        _tag($Board/Help,notes[marked],INK)
    else:
        _tag($Board/Help,hint,RED if board.occupied() else BROWN)
    var undo := "    X  실행 취소" if board.inking or not board.history.is_empty() else ""
    commands_for("A / D  가설    W / S  "+("물증" if board.inking else "주장")+"    E  "+action+"    F  입증"+undo+"    H  단서    Esc  보관")


func interpret(argument, animated := false, submitted := false) -> void:
    var page: Resource=argument.page
    var reading: Resource=argument.reading
    var comparing: bool=not argument.proofs.is_empty()
    $Reason/Title.text=page.title
    if page.follow_up:
        $Reason/Title.text = page.title + ("   2 / 2" if reading!=page else "   1 / 2")
    $Reason/Observed.text = Paragraph.balance($Reason/Observed,reading.observation)
    _exhibit($Reason/Sample, page.art, page.id)
    var signing: bool = page.id == "order" and reading == page.follow_up
    $Reason/Authority.visible = signing
    $Reason/Directive.visible = signing
    var print_id := _rubbing(page.id)
    $Reason/Rubbings.visible = not print_id.is_empty()
    if print_id:
        $Reason/Rubbings/Left.present(print_id,0,true,true)
        $Reason/Rubbings/Right.present(print_id,1,true,true)
    $Reason/Sample.visible = not signing and not print_id
    if signing:
        for i in 3:
            $Reason/Directive.get_node("Order%d"%i).write(page.captions[i])
    $Reason/Question.text = Paragraph.balance($Reason/Question,reading.question)
    var tabs: Control = $Reason/References
    tabs.visible = comparing and registry.data.proved("strap")
    $Reason/Serial.visible = comparing and not tabs.visible
    if tabs.visible:
        for i in tabs.get_child_count():
            var slot: Control = tabs.get_child(i)
            slot.visible = i < argument.proofs.size()
            if not slot.visible:
                continue
            var ref: String = argument.proofs[i]
            var selected: bool = i == argument.selected
            slot.get_node("Art").texture = registry.FILES.page(ref).art
            slot.get_node("Art").modulate.a = 1.0 if selected else .72
            slot.get_node("Selected").visible = selected
            slot.get_node("Mark").note(ref in argument.set_aside, submitted and selected and not turn.reduced)
    $Reason/Index.text="수첩에서 찾은 근거" if comparing else "함께 확인한 물증"
    var evidence: Resource=registry.FILES.page(argument.proofs[argument.selected]) if comparing else page
    $Reason/Serial.text="%02d   /   %02d" % [argument.selected+1,argument.proofs.size()]
    _exhibit($Reason/Source/Exhibit, evidence.art if comparing else page.other, evidence.id)
    $Reason/Source/Title.text=evidence.title if comparing else page.captions[3]
    $Reason/Source/Fact.text = Paragraph.balance($Reason/Source/Fact,evidence.finding if comparing else page.exhibit if page.exhibit else "   ·   ".join(page.captions))
    # The second tower question reuses the station and canal slip.
    # Compare seals before identifying the signer in the review.
    var slip: bool = comparing and evidence.id == "rails"
    $Reason/Source/Transfer.visible = slip
    $Reason/Source/Exhibit.visible = not slip
    $Reason/Source/Title.visible = not slip
    $Reason/Source/Fact.visible = not slip
    var source: Control=$Reason/Source
    if animated and not turn.reduced:
        if _slide:
            _slide.kill()
        _slide=create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        _slide.tween_property(source,"modulate:a",1.0,selection).from(.42)
        _slide.tween_property(source,"rotation",0.0,selection).from(.024)
    var underline: bool = reading.contrasts.size() == 2 and registry.state.PENCIL.learned(registry.state.runs,"press")
    var lines := []
    for i in 2:
        var claim: Control=reason.get_node("Claim%d" % i)
        var highlight: bool=argument.row==i
        claim.get_node("Pin").modulate.a=1.0 if highlight else .18
        claim.get_node("Ink").modulate=Color("ffc980ca") if highlight else Color("ecd2ac33")
        _tag(claim.get_node("Words"),reading.consistent if argument.correct==i else reading.alternative,INK if highlight else BROWN)
        claim.get_node("Mark").note(argument.rejected_claim and argument.correct != i, submitted and highlight and not turn.reduced)
        var words := claim.get_node("Words")
        lines.append(words)
        if not words.compare(tr(reading.contrasts[int(argument.correct!=i)]) if underline else ""):
            underline = false
    if not underline:
        for words in lines:
            words.compare("")
    var caption := "노라의 메모"
    if argument.warning:
        caption = "다시 짚을 부분" if argument.row < 0 else "맞지 않는 설명" if argument.row != argument.correct else "이 근거로는 부족하다"
    $Reason/Caution.text = caption
    var message := "이 설명을 뒷받침할 기록을 꺼내 함께 제시한다." if comparing else "확인한 사실을 더 잘 설명하는 쪽을 고른다."
    if comparing and reading.evidence_prompt:
        message=reading.evidence_prompt
    _tag($Reason/Remark,argument.warning if argument.warning else message,RED if argument.warning else INK)
    commands_for(("A / D  근거    " if comparing else "")+"W / S  해석    E  제시    H  오토에게 묻기    Esc  보관")


func reward(page: Resource, recent: bool) -> void:
    $Review/Topic.text = "실증 기록   ·   "+registry.FILES.files[registry.FILES.district(page.id)].region
    $Review/Title.text = page.title
    _exhibit($Review/Card/Art, page.art, page.id)
    $Review/Finding.text = Paragraph.balance($Review/Finding,page.joint if page.joint else page.finding)
    $Review/Result.text = "게임 기능 복원" if recent else "되찾은 규칙"
    $Review/Name.text = page.restoration
    $Review/Effect.text = Paragraph.balance($Review/Effect,page.ability)
    $Review/Keys.display(page.shortcut,21,537)
    $Review/Count.text = "복원한 규칙   %d / 42" % registry.data.facts.size()
    var goal: String = registry.goal() if registry.needs_board() else "기록을 보관했다."
    var other: String = registry.related(page.id)
    if other and not recent:
        var source: Resource = registry.film(registry.review_origin if registry.review_origin else page.id)
        goal = source.comparison
    $Review/Hint.text = Paragraph.balance($Review/Hint,goal)
    $Review/Hint.visible = $Review/NextKeys.display(goal,21,553)<=0
    $Review/Next.text = "다음에 확인할 일" if registry.needs_board() else "수사 수첩"
    if other and not recent:
        $Review/Next.text = ("원래 기록   ·   " if registry.review_origin else "앞선 물증   ·   ") + registry.FILES.page(other).title
    _animation = StringName(CUTS.get(page.id,""))
    _frame = 0.0
    $Review/Card/Motion.visible = not _animation.is_empty()
    var signed_order: bool = page.id == "order"
    $Review/Card/Transfer.visible = signed_order
    $Review/Card/Signed.visible = signed_order
    $Review/Card/Rubbing.visible = page.id == "key"
    $Review/Card/Art.visible = _animation.is_empty() and not signed_order and page.id != "key"
    if _animation:
        $Review/Card/Motion.animation = _animation
        $Review/Card/Motion.pause()
    if _stamp:
        _stamp.kill()
    var stamp: Label = $Review/Result
    stamp.pivot_offset = Vector2(96,30)
    stamp.rotation = -.095
    stamp.scale = Vector2.ONE*1.28
    stamp.modulate.a = .0
    _stamp = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    _stamp.tween_property(stamp,"scale",Vector2.ONE,.24)
    _stamp.tween_property(stamp,"rotation",-.023,.23)
    _stamp.tween_property(stamp,"modulate:a",1.0,.12)
    _settle_motion()
    insert.arrange(registry.state,page)
    $Review/Card/ProofPrint.expose(page,registry.state,recent,turn.reduced)
