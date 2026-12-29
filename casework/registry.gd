extends RefCounted
## 한 장의 수첩을 현장 안내, 작업대 추천, 실험, 사건 보고가 함께 읽는다.
const FILES = preload("res://casework/files.tres")
const SOURCE := {"PLATE":1,"STRAP":2,"INVOICE":4,"TRACK":8,"READ":16}
const ENTRIES := {"PLATE":"나무 상자의 쇠판","STRAP":"모자의 턱끈","INVOICE":"차양의 송장","TRACK":"배수구에 남은 발자국","READ":"단서 가방의 송장 판독"}
const PLACES := {"PLATE":"Crate","STRAP":"Hat","INVOICE":"Awning","TRACK":"Drain","READ":"Awning"}
const STEPS := {"time":"weight","pause":"rails","mold":"rails","ticket":"cool","cart":"cool","wall":"glass","cups":"glass","draft":"glass","punch":"roller","edit":"roller","boots":"roller","diary":"bridge","sun":"bridge","consent":"bridge","spare":"wing"}
const DEVICE_PROOFS := {
    "board":"!","rail":"iron", "scale":"!", "prism0":"wall", "prism1":"wall", "prism2":"wall", "Vault":"!",
    "type2":"!", "Archive":"!",
    "lens0":"order","lens1":"order","lens2":"double","reverse":"!"
}
var game
var state
var zone := -1
var data
var tracking: String:
    get: return data.tracking if data else ""
    set(value):
        if data:
            data.tracking = value
var review_origin := ""
var _last_point: Node2D
var _last_from := Vector2.INF


func bind(host, model, district: int) -> void:
    _last_point=null
    _last_from=Vector2.INF
    review_origin = ""
    game = host
    state = model
    data = state.research
    zone = district
    if tracking:
        var page := FILES.page(tracking)
        if not page or not accessible() or FILES.district(tracking) > chapter() or data.proved(tracking) \
                or exists(tracking) or prerequisite(page) or not unmet(page).is_empty():
            tracking = ""


func film(id: String) -> Resource:
    if zone < 0 or not data.proved(id):
        return null
    var n: int = data.negatives.PAGES.find(id)
    if n<0 or not data.negatives.closed(n):
        return null
    return preload("res://reconstruction/devices/kit.gd").file(n)


func related(id: String) -> String:
    if review_origin:
        return review_origin
    var roll := film(id)
    if not roll or not roll.related or not data.proved(roll.related):
        return ""
    return roll.related


func chapter() -> int:
    if zone < 0:
        return 0
    # 첫 사건의 마지막 기록과 메모는 중앙역에서 끝낸다. 그 뒤에 역의 기록을 편다.
    if game.record.level == 1 and not data.closed(0):
        return 0
    return district()


func district() -> int:
    return mini(6,game.record.level)


func accessible() -> bool:
    if not data:
        return false
    if zone>=0:
        return true
    return game.book.stage >= game.Stage.CENSORED and game.book.found(3)


func needs_board() -> bool:
    if zone < 0:
        return accessible() and not data.alley_ready()
    return accessible() and not data.closed(chapter()) and game.record.level<7


func exists(id: String) -> bool:
    var proof := FILES.page(id)
    if proof == null:
        return false
    var c := FILES.district(id)
    if proof.rooftop>=0:
        return data.records.has(id)
    if proof.source.is_empty() or data.proved(id):
        return true
    if c==0:
        if id=="ink" and zone<0 and game.book.stage<game.Stage.DETAIL:
            return false
        return zone>=0 or game.book.found(SOURCE[proof.source])
    return zone>=0 and _missing_source(proof,c).is_empty()


## 수첩의 개방 조건과 안내 문구, 현장 화살표가 같은 물증을 가리켜야 한다.
func _missing_source(page: Resource, ch: int) -> String:
    if ch<=0 or zone<0:
        return page.source
    if page.source and not game.record.has("%d:%s" % [ch,page.source]):
        return page.source
    if page.corroboration and not game.record.has("%d:%s" % [ch,page.corroboration]):
        return page.corroboration
    return ""


func prerequisite(page: Resource) -> Resource:
    for id in page.prior:
        if not data.proved(id):
            return FILES.page(id)
    return null


func unmet(page: Resource) -> String:
    for gear in page.tools:
        var id: String = gear
        if state.has(id):
            continue
        # A restored old notebook can have Marco's film already on the desk.
        if id=="GFX_03" and page.id=="pause" and (data.work.has(page.id) or data.negatives.entries.has(page.id)):
            continue
        while true:
            var item: Resource = state.entry(id)
            if not item.need.is_empty() and not state.has(item.need):
                id = item.need
            elif not item.also_need.is_empty() and not state.has(item.also_need):
                id = item.also_need
            else:
                return id
    return ""


## Collecting a document on another street does not move the room there.
## Earlier saves can always finish the observation they already began.
func room_locked(page: Resource) -> bool:
    if zone<0 or data.proved(page.id) or data.work.has(page.id) or data.negatives.entries.has(page.id):
        return false
    match page.id:
        "cups": return not game.record.has("3:room") and not data.closed(3)
        "replace","punch","paper","consent":
            var ch:=FILES.district(page.id)
            return zone!=ch and not data.closed(ch)
    return false


func site_tip(ch:int) -> String:
    var region: String=FILES.files[ch].region
    return "M   노선도에서 " + region + " 선택" if state.has("UI_MAP") else "다음 목적지    ·    " + region


func room_tip(page:Resource) -> String:
    if page.id=="cups" and zone==3:
        return game.terrace_tip()
    return site_tip(FILES.district(page.id))


func return_for_survey(ch:int) -> bool:
    return ch in [2,4] and zone>=0 and ch!=zone and data.crossings.needed(ch) \
            and not data.crossings.pages.has(str(ch))


func can_open(page: Resource) -> bool:
    return not data.proved(page.id) and exists(page.id) and not prerequisite(page) and unmet(page).is_empty() and not room_locked(page)


func _lead() -> String:
    return game.main_tool() if game and game.has_method("main_tool") else ""


func next_tool() -> String:
    if not needs_board():
        return ""
    var first := _lead()
    if first:
        return first
    var index := recommend()
    if index<6:
        var wanted := unmet(FILES.files[chapter()].pages[index])
        if wanted:
            return wanted
    var fallback := ""
    for page in FILES.files[chapter()].pages:
        if data.proved(page.id):
            continue
        var gear := unmet(page)
        if not gear.is_empty():
            if exists(page.id) and not prerequisite(page):
                return gear
            if fallback.is_empty():
                fallback = gear
    return fallback


## Only an explicit visit from the experiments book can redirect the bench.
## Never override the story's own shopping, rescue or final-repair checks.
func requested() -> Resource:
    if not data or not data.project or not accessible() or data.proved(data.project):
        return null
    var page := FILES.page(data.project)
    if not page or page.tools.is_empty() or data.chapter(page.id) != chapter() or prerequisite(page):
        return null
    return page


func lead_for(id: String) -> Resource:
    if not accessible() or id.is_empty():
        return null
    var wanted := requested()
    if wanted and (id in wanted.tools or unmet(wanted)==id):
        return wanted
    for entry: Resource in FILES.files[chapter()].pages:
        if id in entry.tools and not data.proved(entry.id) and not prerequisite(entry):
            return entry
    return null


func recommend() -> int:
    var folder: Resource = FILES.files[chapter()]
    # The alley reads the strap, then the waybill, so the cap stays for the eaves.
    if chapter() == 0:
        for i in [1, 2]:
            if not data.proved(folder.pages[i].id) and can_open(folder.pages[i]):
                return i
    var best := 6
    var score := -1
    for i in folder.pages.size():
        var page: Resource = folder.pages[i]
        if data.proved(page.id):
            continue
        var rank := 1
        if not prerequisite(page):
            if can_open(page):
                rank = 7 if data.work.has(page.id) or data.negatives.entries.has(page.id) else 6
            elif page.rooftop==zone and not exists(page.id) and unmet(page).is_empty():
                rank = 5
            elif exists(page.id):
                rank = 4
            elif page.rooftop>=0:
                rank = 3
            else:
                rank = 2
        if rank>score:
            best=i
            score=rank
    return best


## The rooftop evidence still waiting in another street, so a trip is not sent back midway.
func errand() -> Resource:
    if not needs_board() or recommend() == 6:
        return null
    # 지금 있는 거리에서 풀 기록이 남았더라도, 대사가 보낸 다른 거리의 물증을 놓치지 않는다.
    var pages: Array = FILES.files[chapter()].pages
    # 의회 탑에서는 노라가 먼저 말한 인쇄소 활자판이 편집기 부품보다 앞선다.
    var first: Array = [] if chapter() == 6 else [pages[recommend()]]
    for page: Resource in first + pages:
        if page.rooftop >= 0 and not data.proved(page.id) and not exists(page.id) and not prerequisite(page) and unmet(page).is_empty():
            return page
    return null


func location(page: Resource) -> String:
    if page.rooftop>=0:
        return FILES.files[page.rooftop].region + "  ·  " + page.approach
    var ch := FILES.district(page.id)
    if ch==0:
        return ENTRIES.get(page.source,"하역 골목")
    if zone>=0:
        var episode: Node = game.story.get_child(ch)
        var source := _missing_source(page,ch)
        if source=="asked":
            return "%s의 증언" % episode.speaker
        if source in ["a","b"]:
            return episode.clue_names[int(source=="b")]
    return FILES.files[ch].region


func advice(page: Resource) -> String:
    if data.proved(page.id):
        return page.finding
    var before := prerequisite(page)
    if before:
        return "먼저 〈%s〉의 의문을 푼다." % before.title
    var gear := unmet(page)
    if gear:
        var entry: Resource = state.entry(gear)
        var price := "%s  ·  Lv. %d  ·  우표 %d장" % [entry.title,entry.level,entry.cost]
        var reason: String = state.reason(gear)
        return price + "\n" + (reason if reason else "작업대에서 이 기능을 복원한다.")
    if not exists(page.id):
        var action := route_tip(page)
        return "현장  ·  " + location(page) + ("\n"+action if action else "")
    if room_locked(page):
        match page.id:
            "cups": return "계산서는 찾았다. 문 너머 찻상과 맞춰 봐야 한다."
            "punch": return "우체국에서 챙긴 시험지를 인쇄소 보관실의 원본과 대조한다."
            "paper": return "윤전기 위층에서 정정 기사가 바뀐 자리를 찾는다."
            "replace": return "주조소 냉각실에서 받침에 남은 자국을 확인한다."
            "consent": return "시민 청원 활자판을 의회 탑 무대 뒤에서 대조한다."
    if zone>=0 and data.negatives.pending(page.id):
        var logbook=data.negatives
        var n:int=logbook.PAGES.find(page.id)
        var item:Resource=load("res://reconstruction/files/"+page.id+".tres")
        var k:int=logbook.next_slot(n)
        var action:String="관측 기능을 고른다." if logbook.path(n)<0 else ("근거를 대조한다." if k==3 else "현장 기록을 확인한다.")
        if k in [0,1,2]:action=item.stations[k]+"    ·    관측 이어가기"
        return item.place+"\n"+action
    if data.work.has(page.id):
        return "%d단계부터 조사를 이어간다." % (page.visible_step(int(data.work[page.id].step))+1)
    return "수첩에 원본을 대고 직접 검증한다."


## The submerged launch point only becomes a waypoint once the bridge rises.
## A detective already on the upper deck never needs to return to the bank.
func _sluice_access(page: Resource) -> String:
    if zone != 5 or page.id != "boots" or game.bridge_visible():
        return ""
    if game.roofs.toward(page.id, game.hero) != game.roofs.route(page.id):
        return ""
    if state.can_switch_layers(zone):
        return "remote"
    if not game.has("npc") or not game.has("asked"):
        return "NPC"
    for source in ["a", "b"]:
        if not game.has(source):
            return source
    return "switch0"


func _away(street: int, rooftop: bool) -> bool:
    return zone >= 0 and street != zone and (rooftop or street > 0)


## Keep the approach in the notebook. In the field it only helps on arrival.
func field_route(page: Resource) -> String:
    var street: int = page.rooftop if page.rooftop >= 0 else FILES.district(page.id)
    var tip := route_tip(page)
    if _away(street, page.rooftop >= 0):
        return tip
    return location(page) + "    ·    " + tip


func route_tip(page: Resource) -> String:
    var ch := FILES.district(page.id)
    var street: int = page.rooftop if page.rooftop>=0 else ch
    if _away(street,page.rooftop>=0):
        var region: String = FILES.files[street].region
        return "M   노선도에서 " + region + " 선택" if state.has("UI_MAP") else "다음 목적지    ·    " + region
    if page.rooftop>=0:
        match _sluice_access(page):
            "NPC": return "E   주민에게 한 번 더 묻기" if game.has("npc") else "E   토비에게 말 걸기"
            "a": return "E   찢긴 배달 가방 조사"
            "b": return "E   기억 회로 조사"
            "switch0": return "E   기억 단말기 1로 다리를 연다."
            "remote": return "T   도트로 바꿔 다리를 연다."
        if page.id=="draft":
            return "F   와이어 고리로 상승    Space   활공"
        if game and game.get("roofs"):
            var vent: Node2D = game.roofs.shortcut(page.id,game.hero)
            if vent:
                return vent.hint()
        var law := FILES.page(STEPS[page.id])
        return law.shortcut
    if page.source=="TRACK":
        return "S   몸을 낮추고    E   조사"
    if page.id=="ink" and zone<0 and game.book.found(4) and not game.book.found(8):
        return "S   몸을 낮추고 배수구에서 발자국 조사"
    if page.source=="READ":
        return "Tab   단서 가방    E   송장 판독"
    var source := _missing_source(page,ch)
    if source=="asked":
        return "E   주민에게 한 번 더 묻기"
    if ch==zone and source in ["a","b"]:
        var sense: String = game._needs(source)
        if sense:
            return sense + "    E   조사"
    return "E   조사"


func target(page: Resource) -> Node2D:
    if page.rooftop>=0:
        if zone!=page.rooftop:
            return null
        var access := _sluice_access(page)
        if access == "remote":
            return game.roofs.get_node("Starts/CanalBank")
        if access:
            return game.points.get_node(access)
        return game.roofs.toward(page.id,game.hero)
    if zone<0:
        if page.id=="ink" and game.book.found(4) and not game.book.found(8):
            return game.world.get_node("Spots/Drain")
        if page.source in PLACES:
            return game.world.get_node("Spots/"+PLACES[page.source])
    elif FILES.district(page.id)==zone:
        var source := _missing_source(page,zone)
        if source=="asked":
            return game.points.get_node("NPC")
        if source in ["a","b"]:
            return game.points.get_node(source)
    return null


func focus(page: Resource) -> void:
    if page.rooftop<0 and zone>=0 and FILES.district(page.id)==0:
        return
    tracking = page.id
    _last_point=null
    point_out()


func tracked_district() -> int:
    if not tracking or exists(tracking):
        return -1
    var item:=FILES.page(tracking)
    return item.rooftop if item.rooftop>=0 else FILES.district(item.id)


## A rooftop record of the current case that can be reached on this street right now.
func waiting_here() -> Resource:
    if zone<0:
        return null
    for page: Resource in FILES.files[chapter()].pages:
        if page.rooftop==zone and not data.proved(page.id) and not exists(page.id) and not prerequisite(page) and unmet(page).is_empty():
            return page
    return null


func untrack() -> void:
    tracking=""
    _last_point=null
    if zone>=0:
        game.growth.get_node("Guide").cancel()


func trace_field() -> void:
    if zone<0 or not tracking or not game.hero.is_on_floor():
        return
    if exists(tracking):
        untrack()
        return
    if not state.has("UI_GUIDE"):
        return
    var point:=target(FILES.page(tracking))
    if not point:
        return
    # 잠깐의 제자리 대기에서는 종이가 계속 날아가지 않는다.
    if point!=_last_point or _last_from.distance_to(game.hero.position)>=1150.0:
        point_out()


func point_out() -> void:
    if tracking.is_empty():
        return
    if exists(tracking) or data.proved(tracking):
        tracking = ""
        return
    var page := FILES.page(tracking)
    var node := target(page)
    if node:
        if zone<0:
            game.world.point_to(node)
        else:
            _last_from=game.hero.position
            _last_point=node
            game.growth._guide_to(node.global_position - Vector2(0,96))
            if node is StaticBody2D and node.get_parent()==game.roofs.get_node("Decks") and not node.available and data.proved("bridge"):
                # 층이 갈린 발판 위에서 바로 바꾸면 딛고 선 곳이 사라진다.
                var line := "T   공중에서 %s로 바꿔 다음 발판을 연다." if not state.echo_decks() and game.roofs.layered_floor(game.hero) else "T   %s로 바꿔 다음 발판을 연다."
                game.hud.hint(line % ("도트" if node.layer==1 else "선화"),2.2)


func blocked_device(id: String) -> bool:
    if not needs_board() or zone!=district() or not DEVICE_PROOFS.has(id):
        return false
    var target_id := device_proof(id)
    return target_id=="!" or not data.proved(target_id)


func device_proof(id: String) -> String:
    # In earlier saves the slip might already be solved. Whichever machine
    # is last must still wait for the station hypothesis before awarding the case.
    if id=="rail" and game.record.has("1:board"):
        return "!"
    return DEVICE_PROOFS[id]


func _restore_tip(id: String) -> String:
    var tool: Object = state.entry(id)
    if zone < 0 and state.stamps < tool.cost:
        return "E   균열 수거    ·    %s까지 우표 %d장" % [tool.title, tool.cost - state.stamps]
    return "작업대    ·    " + tool.title.trim_suffix(" 복원") + " 복원"


func goal() -> String:
    var first := _lead()
    if first:
        return _restore_tip(first)
    var index := recommend()
    if index==6:
        if return_for_survey(chapter()):return site_tip(chapter())
        if data.crossings.needed(chapter()):return "N   거리 수사    ·    되찾은 감각으로 현장을 다시 본다."
        return "N   여섯 물증을 대조해 가설 확정"
    var page: Resource = FILES.files[chapter()].pages[index]
    if room_locked(page) and exists(page.id) and not prerequisite(page):
        return room_tip(page)
    # 화면을 덮는 두 방 사이에 온실 바닥을 걷고, 손등의 메모를 직접 묻는다.
    if page.id == "flower" and zone == 3 and data.proved("cups") and game._new_interview():
        return game._toward("NPC") + "E   %s에게 묻기" % game.chapter.speaker
    if can_open(page):
        return "N   수사 수첩    ·    " + page.title
    if not exists(page.id) and page.rooftop>=0 and unmet(page).is_empty():
        if _sluice_access(page):
            return field_route(page)
        return "N   현장 추적    ·    " + location(page)
    var gear := unmet(page)
    if gear:
        return _restore_tip(gear)
    return "N   수사 수첩    ·    " + location(page)
