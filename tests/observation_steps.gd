extends RefCounted
## 시각 자료를 보고 정한 조작 순서. 구현의 정답 배열과 별도로 둔다.
const STEPS: Dictionary = {
    "bridge_pipe": "SFDFDDF",
    "bridge_mirror": "FDFE",
    "strap_overlay": "DSF",
    "trail_order": "AFAFWFDF",
    "weight_balance": "WFDSFDSF",
    "weight_pipe": "FDF",
    "hat_stamp": "DDF",
    "ink_spectrum": "DDSAA",
    "ink_stamp": "SF",
    "tube_pipe": "FDDF",
    "tube_stamp": "FD",
    "iron_stamp": "WSDFDF",
    "rails_pipe": "AFFDF",
    "tape_order": "DDFDDFAFDDF",
    "pause_film": "DDFSDDDF",
    "tape_film": "DDDFSAF",
    "watch_spectrum": "FDFDSA",
    "time_clock": "DFSDDWF",
    "time_stamp": "WSDDDF",
    "lead_stamp": "WSFDDF",
    "mold_spectrum": "DFDF",
    "cool_clock": "FDFFDDFFAF",
    "ticket_stamp": "WSFDFDDFDF",
    "replace_balance": "DSF",
    "cart_film": "DDDFSDF",
    "key_stamp": "WSFDDFDDDF",
    "type_stamp": "WSDFDDFDF",
    "punch_stamp": "WSFDDDFDDF",
    "toby_stamp": "WSDFDDDF",
    "ledger_stamp": "WSFDDDFDF",
    "loop_film": "AAAF",
    "draft_film": "DDFSDF",
    "roller_film": "DDF",
    "boots_film": "DDDDFSF",
    "wing_film": "DDDFSF",
    "reverse_film": "DDDDF",
    "key_spectrum": "DDSAAA",
    "glass_spectrum": "DDFSAA",
    "edit_spectrum": "DDFSAF",
    "ledger_spectrum": "DSF",
    "sun_spectrum": "SFDWWF",
    "consent_spectrum": "DDDFSAAF",
    "double_clock": "SSAASSSAAFSS",
    "cups_balance": "AWD",
    "double_balance": "SSD",
    "spare_balance": "SDWDS",
}


static func keys(lab) -> Array[Key]:
    var codes: Array[Key]=[]
    for letter in STEPS[lab.page.id+"_"+lab.kind]:
        codes.append(letter.unicode_at(0) as Key)
    return codes


static func press(lab,code:Key) -> void:
    match code:
        KEY_W: lab.adjust(0,-1)
        KEY_S: lab.adjust(0,1)
        KEY_A: lab.adjust(-1,0)
        KEY_D: lab.adjust(1,0)
        KEY_F: lab.action()
        KEY_E: lab.study.send()


# 같은 해법을 마우스로 조작한다. 핀, 조각, 접시를 건드릴 때마다 실제 입력 경로를 거친다.
static func point(lab, tray, moves: Array[Key], click: Callable) -> void:
    var row:=0
    var frame:=0
    for code in moves:
        var dx:=int(code==KEY_D)-int(code==KEY_A)
        var dy:=int(code==KEY_S)-int(code==KEY_W)
        if lab.page.id=="bridge":
            if code==KEY_E:
                await click.call(tray.insert.center("Terminal1"))
            elif code==KEY_F:
                await click.call(tray.insert.center(("Choice%d" if lab.study.routing else "Site%d")%row))
            elif dy:
                await click.call(tray.insert.center("InkLayer" if dy>0 else "Pixels"))
            else:
                row=posmod(row+dx,lab.study.rows())
            continue
        if lab.page.id=="strap":
            var arrow: String={KEY_D:"Right",KEY_A:"Left",KEY_W:"Up",KEY_S:"Down",KEY_F:"Flip"}[code]
            await click.call(tray.insert.center(arrow))
            continue
        if lab.page.id=="weight":
            if lab.kind=="balance":
                row=posmod(row+dx,3)
                if dy: await click.call(tray.insert.slip(row,int(dy>0)).get_center())
                if code==KEY_F: await click.call(tray.insert.center("Station%d"%row))
            else:
                await click.call(tray.insert.center("Swap" if dx else "Push"))
            continue
        if lab.page.id=="mold":
            if dx:
                var group: String="Probe" if not lab.study.parts[1] else "Stop"
                await click.call(tray.insert.center(group+str(posmod(lab.study.focus+dx,3))))
            if code==KEY_F: await click.call(tray.insert.center("Print"))
            continue
        if lab.page.id=="cool":
            row=posmod(row+dx,4)
            if code==KEY_F: await click.call(tray.insert.center("Strip%d"%row))
            continue
        if lab.page.id=="replace":
            if dx: await click.call(tray.insert.center("Choice%d"%posmod(lab.study.parts[0]+dx,3)))
            row=posmod(row+dy,3)
            if code==KEY_F: await click.call(tray.insert.center("Word%d"%row))
            continue
        match lab.study.sample.kind:
            "pipe":
                if dx and not lab.study.parts[1]:
                    await click.call(tray.insert.center("Exit%d"%posmod(lab.study.focus+dx,3)))
                if code==KEY_F:
                    if not lab.study.parts[1]:
                        await click.call(tray.insert.center("Lever"))
                    else:
                        await click.call(tray.insert.column(row).get_center())
                if dx and lab.study.parts[1]: row=posmod(row+dx,3)
            "order":
                if dy: row=row^2
                row=posmod(row+dx,4)
                if code==KEY_F: await click.call(tray.insert.center("Piece%d"%row))
            "magnet":
                row=posmod(row+dx,3)
                if code==KEY_F: await click.call(tray.insert.center("Spot%d"%row))
            "lamps":
                row=posmod(row+dy,2)
                if dx: await click.call(tray.insert.stop(row,lab.study.parts[row]+dx))
            "address":
                row=posmod(row+dy,3)
                if code==KEY_F: await click.call(tray.insert.center("Record%d"%row))
            "joints":
                row=posmod(row+dx,3)
                if code==KEY_F: await click.call(tray.insert.center("Joint%d"%row))
            "pulse":
                if code==KEY_F: await click.call(tray.insert.center("Capsule"))
                if dx: await click.call(tray.insert.center("Terminal%d"%int(dx>0)))
            "watch":
                row=posmod(row+dy,2)
                var face=tray.get_node("Pocket")
                if code==KEY_F:
                    await click.call(face.get_node("Case").position)
                elif dx:
                    var card: Control=face.get_node("Time" if row==0 else "Cause")
                    await click.call(card.get_rect().get_center()+Vector2(dx*95,0))
            "stamp":
                if dy:
                    await click.call(Vector2(295+dy*167,38))
                row=posmod(row+dx,6)
                if code==KEY_F:
                    if tray.insert:
                        await click.call(tray.insert.rect(tray.insert.item(row)).get_center())
                    else:
                        await click.call(tray._sample_center(row))
            "clock":
                row=posmod(row+dy,4)
                if not dy:
                    await click.call(tray._joint_row(row)+Vector2(97*dx,0))
                    row=posmod(row+dx,4)
            "stencil":
                if dx: await click.call(tray.insert.center("Second" if dx>0 else "First"))
                if dy: await click.call(tray.insert.center("Down" if dy>0 else "Up"))
                if code==KEY_F: await click.call(tray.insert.center("Handle"))
            "sextant":
                if dx:
                    row=0 if dx<0 else 1
                    await click.call(tray.insert.center("Title%d"%row))
                if dy: await click.call(tray.insert.center(("TurnLeft%d" if dy<0 else "TurnRight%d")%row))
                if code==KEY_F: await click.call(tray.insert.center("Lock%d"%row))
            "spectrum":
                row=posmod(row+dy,2)
                if not dy:
                    var y:float=tray.gate_origin.y+(-103 if row==0 else 103)
                    var center:float=tray._gate(lab.study.parts[row]).x+(8-lab.study.travel(row))*.5*tray.gate_spacing
                    await click.call(Vector2(center+dx*55,y))
            "film":
                row=posmod(row+dy,2)
                frame=posmod(frame+dx,6)
                if lab.study.sample.face in ["signal","patrol","treads"]:
                    if code==KEY_F: await click.call(tray.insert.column(row,frame).get_center())
                elif lab.study.sample.face=="handoff":
                    if dx: await click.call(tray.insert.center("Right" if dx>0 else "Left"))
                    if code==KEY_F:
                        if row==0: await click.call(tray.insert.center("Shot%d"%frame))
                        else: await click.call(tray.insert.line(0).get_center())
                elif tray.insert:
                    if dx: await click.call(tray.insert.moment(frame))
                    if code==KEY_F: await click.call(tray.insert.center("Clamp"))
                else:
                    if dx: await click.call(tray.frame_origin+Vector2(frame*tray.frame_spacing,0))
                    if code==KEY_F: await click.call(tray._film_at(row,frame))
            "balance":
                if lab.study.sample.face=="circuit":
                    if dx:
                        row=posmod(row+dx,lab.study.rows())
                        await click.call(tray.insert.center("Plug%d"%row))
                    if dy: await click.call(tray.insert.center("Rail1" if dy<0 else "Rail2"))
                    if code==KEY_F: await click.call(tray.insert.center("Plug%d"%row))
                    continue
                row=posmod(row+dy,lab.study.rows())
                if not dy:
                    await click.call(tray._rack(row))
                    await click.call(tray.fulcrum+Vector2(dx*tray.beam,109))
