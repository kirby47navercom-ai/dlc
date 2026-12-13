extends RefCounted
## 시각 자료를 보고 정한 조작 순서. 구현의 정답 배열과 별도로 둔다.
const STEPS: Dictionary = {
    "key_stamp": "WSFDDFDDDF",
    "type_stamp": "WSDFDDFDF",
    "punch_stamp": "WSFDDDFDDF",
    "toby_stamp": "WSDFDDDF",
    "boots_stamp": "WSDDFDDF",
    "ledger_stamp": "WSFDDDFDF",
    "consent_stamp": "WSDFDDDDF",
    "loop_film": "DDDFSDF",
    "flower_film": "DFSDDDDF",
    "draft_film": "DDFSDF",
    "roller_film": "DDFSF",
    "boots_film": "DDFSDDF",
    "wing_film": "DDDFSF",
    "reverse_film": "DDDDFSF",
    "key_spectrum": "DDSAAA",
    "glass_spectrum": "DDFSAA",
    "type_spectrum": "DDFSAAA",
    "edit_spectrum": "DDFSAF",
    "ledger_spectrum": "DFS",
    "sun_spectrum": "DDFSF",
    "consent_spectrum": "DDDFSAAF",
    "loop_clock": "SSAASSSAAFSS",
    "cups_clock": "SAFSSSAASSF",
    "roller_clock": "SSSAAAFSSAFSFS",
    "paper_clock": "SAFSSSAASSAFSF",
    "double_clock": "SSAASSSAAFSS",
    "reverse_clock": "SAFSSSAAFSFSF",
    "cups_balance": "AWD",
    "double_balance": "SSD",
    "spare_balance": "DSASD",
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
