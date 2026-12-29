extends SceneTree
## 게임 안에서 실제로 읽는 장면과 리소스로 대사 검수용 목록을 만든다.
## -- --json 을 주면 한 줄 JSON으로도 내보낸다. 저장 파일에는 접근하지 않는다.
const FILES=preload("res://casework/files.tres")
const UPPER:=["post","station","foundry","garden","press","canal","tower"]
const CATALOG = preload("res://growth/catalog.tres")
const ERRANDS := ["post","station","foundry","garden","press","canal"]
const LETTERS = preload("res://growth/redaction/archive.tres")
const PRESS = preload("res://growth/press/editions.tres")
const NAMES := ["탐정","부엉이","토비","마르코","그레타","클라라","레오","베르너"]
const MACHINE := ["question","compare","clue","doubt","correction","result","replies","reveal"]
const REPLIES := ["ask_question","station_question","repeat_question"]
var records: Array[Dictionary] = []
var chapters := {"First":0}
var ids := {}
var actors := {}
var beats := 0
var errors := 0
var tag := RegEx.new()


func _error(label: String) -> void:
    push_error(label)
    errors += 1


func _add(key: String, actor: String, line: String) -> void:
    if ids.has(key) or line.strip_edges().is_empty() or "|" in line or "\n" in line:
        _error("Invalid line at " + key)
        return
    var group := key.get_slice(".",0)
    var chapter: int = chapters.get(group,-1)
    if group.begins_with("Roof"):
        # 지붕이 있는 거리와 그 물증으로 입증하는 사건은 다를 수 있다.
        chapter = FILES.district(key.get_slice(".",1))
        if chapter < 0:
            _error("Unknown rooftop record "+key)
    ids[key] = chapter
    records.append({"id":key,"speaker":actor,"line":line,"chapter":chapter})


func _dialogue(key: String, words: String) -> void:
    var lines := words.split("\n")
    for i in lines.size():
        var token := lines[i].split("|",true,1)
        var at := key + "." + str(i)
        if token.size() != 2:
            _error("Missing speaker at " + at)
            continue
        var who := token[0].trim_prefix("!")
        var name := who.get_slice("@",0)
        if name not in NAMES or ("@" in who and not tag.search(who)):
            _error("Unknown speaker or expression at " + at)
        if ">" in who:
            beats += 1
        actors[name] = actors.get(name,0) + 1
        _add(at,token[0],token[1])


func _read(key: String, value: Variant, label := "") -> void:
    if value is PackedStringArray:
        for i in value.size():
            _read(key + "." + str(i),value[i],label)
    elif value is String and not value.is_empty():
        if not label.is_empty():
            _add(key,label,value)
        elif "|" in value:
            _dialogue(key,value)


func _scene(scene: PackedScene, group: String) -> void:
    var s := scene.get_state()
    for i in s.get_node_count():
        var node := String(s.get_node_name(i))
        if group=="Story" and i>0:
            chapters[node] = i-1
        for j in s.get_node_property_count(i):
            var prop := String(s.get_node_property_name(i,j))
            var value: Variant = s.get_node_property_value(i,j)
            var key := (node if group == "Story" else group) + "." + prop
            if group == "Machine":
                if prop in MACHINE:
                    _read("Machine." + node + "." + prop,value,"장치")
            elif group.begins_with("Roof"):
                if prop=="dialogue":
                    _read(group+"."+node,value)
            elif group == "City":
                if prop in REPLIES:
                    _read(key,value,"탐정 질문")
                elif prop in ["recall_ask","recall_first"]:
                    _read(key,value,"조작 안내")
                elif prop == "complete_lines":
                    _read(key,value)
            elif group == "First" and prop == "hints":
                _read(key,value,"조작 안내")
            elif group=="Story" and (prop in ["notes","stronger_name","stronger_note","interview_label","interview_return_label","challenge_label","challenge_notes","after_link"] or (prop=="link" and node!="Post")):
                # 우체국의 연결 문구는 첫 가설의 정정 단계에 따라 findings에서 가져온다.
                _read(key,value,"수첩 기록")
            elif group == "Story" and prop in ["proof_prompt","proof_question","hypothesis","findings"]:
                _read(key,value,"탐정 질문" if prop == "proof_prompt" else "수첩과 증거 대조")
            else:
                _read(key,value)


func _resource(prefix: String, source: Resource) -> void:
    for field in source.get_property_list():
        if field.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
            _read(prefix + "." + field.name,source.get(field.name))


func _initialize() -> void:
    tag.compile("^(탐정@[1-9](>[1-9]/[1-9][0-9]{1,3})?|(마르코|그레타|클라라|레오|토비|베르너)@[1-3](>[1-3]/[1-9][0-9]{1,3})?)$")
    _scene(preload("res://case/dialogue.tscn"),"First")
    _scene(preload("res://city/story/Story.tscn"),"Story")
    _scene(preload("res://city/campaign.tscn"),"City")
    _scene(preload("res://city/machines/Machines.tscn"),"Machine")
    _scene(preload("res://city/machines/Reverse.tscn"),"Counter")
    _scene(preload("res://growth/asides/Aside.tscn"),"Aside")
    var delivery = preload("res://growth/Growth.tscn").instantiate()
    _read("Mail.thanks","\n".join(delivery.mail_reply))
    _read("Case.advance",delivery.get_node("Dossier").advance_line)
    delivery.free()
    for i in FILES.files.size():
        var folder: Resource=FILES.files[i]
        chapters["Case%d"%i] = i
        var prefix:="Case%d."%i
        _scene(load("res://city/streets/upper/"+UPPER[i]+".tscn"),"Roof"+str(i))
        for page in folder.pages:
            for field in ["opening","result","field_result","on_restore","hint"]:
                _read(prefix+page.id+"."+field,page.get(field))
            if page.follow_up:
                _read(prefix+page.id+".follow_up",page.follow_up.hint)
        _read(prefix+"close",folder.conclusion)
    const LogBook = preload("res://reconstruction/log.gd")
    var scenes := LogBook.PAGES
    for i in scenes.size():
        var account: Resource = load("res://reconstruction/files/%s.tres"%scenes[i])
        chapters["Investigation%d"%i] = LogBook.DISTRICTS[i]
        var prefix := "Investigation%d."%i
        _resource(prefix.trim_suffix("."),account)
        for field in ["question","claims","why","asks","cards","tips","findings","options","remarks","voices","original","edited"]:
            _read(prefix+field,account.get(field),"현장 추론")
        for turn in account.further.size():
            _resource(prefix+"excuse%d"%(turn+1),account.further[turn])
            for field in ["options","remarks"]:
                _read(prefix+"excuse%d."%(turn+1)+field,account.further[turn].get(field),"현장 추론")
    const Ledger = preload("res://reconstruction/crossings/ledger.gd")
    var crossings:=Ledger.SLUGS
    for i in crossings.size():
        var scene:Resource=load("res://reconstruction/crossings/%s.tres"%crossings[i])
        var prefix:="Crossing%d"%i
        chapters[prefix] = Ledger.CHAPTERS[i]
        _resource(prefix,scene)
        for field in ["recalls","controls","assistance","caption"]:
            _read(prefix+"."+field,scene.get(field),"거리 수사")
    _scene(preload("res://city/story/negative/LastProof.tscn"), "Backup")
    for scene in ["doorstep", "wharf", "lockgate"]:
        var layer: Resource = load("res://city/story/negative/" + scene + ".tres")
        for field in ["question", "wrong", "solved", "names", "observations", "hints", "verbs", "latent", "obscured", "separated"]:
            _read("Backup." + scene + "." + field, layer.get(field),
                    "탐정" if field in ["question", "wrong", "solved"] else "복원 안내")
    for i in ERRANDS.size():
        var favor: Resource = load("res://city/errands/%s.tres" % ERRANDS[i])
        chapters["Errand%d"%i] = i
        for field in ["request","found","replies","solved","thanks","after"]:
            _read("Errand%d.%s"%[i,field],favor.get(field))
        for field in ["notes","places"]:
            _read("Errand%d.%s"%[i,field],favor.get(field),"단서 메모")
        _read("Errand%d.hints"%i,favor.hints,"부엉이 힌트")
    _read("Errand.unseen",preload("res://city/errands/board.gd").UNSEEN)
    for i in LETTERS.files.size():
        _resource("Letter" + str(i+1),LETTERS.files[i])
    _resource("Print",PRESS)
    _read("Street",CATALOG.chatter,"행인")
    _read("AfterStreet",CATALOG.after_chatter,"행인")
    _read("Memo",CATALOG.comments,"설계자 메모")
    for entry in CATALOG.upgrades:
        if not entry.response.is_empty():
            _read(entry.id,entry.response,"부엉이")
    for i in CATALOG.reports.size():
        var parts: PackedStringArray = CATALOG.reports[i].split("|")
        if parts.size() != 7:
            _error("Invalid report " + str(i))
            continue
        var prefix := "Report" + str(i+1) + "."
        _add(prefix+"quote","제보자",parts[0])
        _add(prefix+"hint","힌트",parts[5])
        _add(prefix+"reason","추리",parts[6])
    for name in ["Aside.crate.0","Aside.drop.0","Aside.garden.0","Aside.wire.0","Aside.rail.0",
            "Crossing0.start.0","Crossing4.finish.0","Investigation0.start.0","Investigation8.finish.0","Case0.hat.opening.0","Case6.close.0","Letter3.margin.0","Roof1.time.0",
            "Post.notes.0","Press.notes.0","Tower.link","Story.delivery_signal.0","Post.bonus_returned.0",
            "Post.diary_known.0","Foundry.diary_known.0","Greenhouse.diary_known.0",
            "Station.echo_pair.0","Foundry.echo_pair.0","Station.journal_known.0","Foundry.journal_known.0",
            "Foundry.journal_detail.0","Press.journal_detail.0","Canal.journal_detail.0","Canal.journal_known.0"]:
        if not ids.has(name):
            _error("Missing dialogue group "+name)
    for id in ["Press.notes.0","Press.clues.0.0","Roof0.punch.0","Case4.punch.result.0","Investigation4.start.0","Crossing3.finish.0"]:
        if ids.get(id,-1)!=4:
            _error("Missing press context "+id)
    if records.is_empty() or actors.get("탐정",0) <= actors.get("부엉이",0):
        _error("Check the detective role")
    if "--json" in OS.get_cmdline_user_args():
        if "--english" in OS.get_cmdline_user_args():
            var catalog := preload("res://interface/language/story.tres")
            for row in records:
                var pair: PackedStringArray = catalog.lines.get(row.id, PackedStringArray())
                if pair.size() != 2 or pair[0] != row.line or pair[1].strip_edges().is_empty():
                    _error("Check English source at " + row.id)
                    continue
                row.english = pair[1]
            if catalog.lines.size() != records.size():
                _error("English catalogue and playable inventory differ")
        print("DIALOGUE_JSON=",JSON.stringify(records))
        _done()
    else:
        _layout.call_deferred()


func _label(node: Label, row: Dictionary, text: String) -> void:
    var area := node.size
    node.text = text
    var font := node.get_theme_font("font")
    var size := node.get_theme_font_size("font_size")
    if node.autowrap_mode == TextServer.AUTOWRAP_OFF and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x > area.x:
        _error(row.id+" label width")
    var count := node.get_line_count()
    var h := node.get_line_height()*count + (count-1)*node.get_theme_constant("line_spacing")
    if h > area.y+1:
        _error(row.id+" label height "+str(h)+" > "+str(area.y))


func _layout() -> void:
    var hud = preload("res://interface/hud.tscn").instantiate()
    var machines = preload("res://city/machines/Machines.tscn").instantiate()
    var report = preload("res://growth/challenges/Report.tscn").instantiate()
    for test in [hud,machines,report]:
        root.add_child(test)
    var body: RichTextLabel = hud.get_node("Screen/Talk/Body")
    var displays := 0
    for state in [null,preload("res://growth/state.gd").new()]:
        hud.apply_growth(state)
        for row in records:
            var actor: String = row.speaker.trim_prefix("!").get_slice("@",0)
            if actor in NAMES:
                hud.say(row.speaker+"|"+row.line)
                if body.get_content_height()>body.size.y or body.get_line_count()>2:
                    _error(row.id+" dialogue overflow")
                if body.get_parsed_text().replace("\n"," ") != row.line:
                    _error(row.id+" printed text differs")
                displays += 1
            elif state == null and row.id.begins_with("Machine."):
                var tag := "Question" if row.id.ends_with(".question") or row.id.ends_with(".compare") else "Feedback"
                _label(machines.get_node("Console/"+tag),row,row.line)
            elif state == null and row.id.begins_with("Report"):
                match row.speaker:
                    "제보자": _label(report.get_node("Letter/Quote"),row,report._transcribe(row.line))
                    "힌트", "추리":
                        var paper: Label = report.get_node("Hint" if row.speaker == "힌트" else "Explanation/Reason")
                        _label(paper,row,report.Paragraph.balance(paper,row.line))
    hud.clear()
    for test in [hud,machines,report]:
        test.queue_free()
    await process_frame
    await process_frame
    print("Layout: ",displays," speech renderings, 11 machines and 18 reports")
    _done()


func _done() -> void:
    print("Dialogue: %d lines, %d detective, %d owl, %d reactions, %d failures" % [
        records.size(),actors.get("탐정",0),actors.get("부엉이",0),beats,errors])
    quit(1 if errors else 0)
