extends RefCounted
## The device reports physical positions. A manual choice only changes ink.
enum Family { AUTO, XBOX, PS, SWITCH }
const LABELS := ["자동","Xbox","PlayStation","Switch"]
const SONY := {"A":"×","B":"○","X":"□","Y":"△","LB":"L1","RB":"R1","LT":"L2","RT":"R2",
        "View":"Share","Start":"Opt."}
const NINTENDO := {"A":"B","B":"A","X":"Y","Y":"X","LB":"L","RB":"R","LT":"ZL","RT":"ZR",
        "View":"−","Start":"+"}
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
