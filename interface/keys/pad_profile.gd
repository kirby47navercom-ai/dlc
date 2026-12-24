extends RefCounted
## The device reports physical positions. A manual choice only changes ink.
enum Family { AUTO, XBOX, PS, SWITCH }
const LABELS := ["자동","Xbox","PlayStation","Switch"]
const SONY := {"A":"×","B":"○","X":"□","Y":"△","LB":"L1","RB":"R1","LT":"L2","RT":"R2",
        "View":"Share","Start":"Opt."}
const NINTENDO := {"A":"B","B":"A","X":"Y","Y":"X","LB":"L","RB":"R","LT":"ZL","RT":"ZR",
        "View":"−","Start":"+"}
# A slot is named after its stock command. Movement, View, the system
# shortcuts and the cancel button are always available. A one-tap action
# must never become a quick save/load by swapping it with a chord.
const FIELD := [KEY_SPACE,KEY_SHIFT,KEY_E,KEY_L,KEY_F,KEY_T,KEY_Q,KEY_R,KEY_X,KEY_P,
        KEY_H,KEY_V,KEY_G,KEY_N,KEY_M,KEY_C,KEY_B,KEY_F1,KEY_F2]
const RECORD := [KEY_F5,KEY_F9]
var assigned := {}
var _actions := {}
var choice := Family.AUTO
var device := Family.XBOX


static func detect(name: String, vendor := 0) -> Family:
    var label := name.to_lower()
    if vendor == 0x054c:
        return Family.PS
    if vendor == 0x057e:
        return Family.SWITCH
    for marker in ["dualsense","dualshock","dual shock","playstation","ps3","ps4","ps5","sony interactive"]:
        if marker in label: return Family.PS
    for marker in ["nintendo","switch pro","joy-con","joycon","switch controller"]:
        if marker in label: return Family.SWITCH
    # Generic Bluetooth and virtual XInput devices do not identify the shell.
    return Family.XBOX


func identify(id: int) -> bool:
    var was := device
    if id >= 0 and id in Input.get_connected_joypads():
        var info := Input.get_joy_info(id)
        device = detect(Input.get_joy_name(id),int(info.get("vendor_id",0)))
    else:
        device = Family.XBOX
    return was!=device and choice == Family.AUTO


func glyph(position: String) -> String:
    var family := choice if choice != Family.AUTO else device
    if family == Family.XBOX: return position
    if family == Family.SWITCH and position == "LB+Start": return "L+Plus"
    var names := SONY if family == Family.PS else NINTENDO
    var keys := position.split("+")
    for i in keys.size():
        keys[i] = names.get(keys[i],keys[i])
    return "+".join(keys)


static func editable(command: int) -> bool:
    return command in FIELD or command in RECORD


static func compatible(command: int, slot: int) -> bool:
    if command in RECORD: return slot in RECORD
    return command in FIELD and slot in FIELD


func position(command: int) -> int:
    return assigned.get(command,command)


func action(slot: int) -> int:
    return _actions.get(slot,slot)


func apply(mapping: Dictionary) -> void:
    assigned = mapping.duplicate()
    _actions.clear()
    for command in assigned:
        _actions[assigned[command]] = command


func swap(command: int, slot: int) -> bool:
    if not compatible(command,slot): return false
    var current := position(command)
    if current == slot: return true
    var displaced := action(slot)
    var remap := assigned.duplicate()
    remap[command] = slot
    remap[displaced] = current
    for entry in [command,displaced]:
        if remap[entry] == entry: remap.erase(entry)
    apply(remap)
    return true


static func decode(raw: Variant) -> Variant:
    if not raw is Dictionary or raw.size() > FIELD.size()+RECORD.size():
        return null
    var result := {}
    var used := {}
    for command in FIELD+RECORD:
        var slot: Variant = raw.get(str(command),command)
        if typeof(slot) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(slot) or int(slot)!=slot:
            return null
        var button := int(slot)
        if not compatible(command,button) or used.has(button): return null
        used[button] = true
        if button!=command:
            result[command] = button
    return result if result.size()==raw.size() else null
