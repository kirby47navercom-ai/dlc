extends RefCounted
## 이 스크립트는 내보내지 않는다. 이동, 선택, 확인만으로 조작하는 회귀 경로다.
const KEYS := {"w":KEY_W,"a":KEY_A,"s":KEY_S,"d":KEY_D,"e":KEY_E,"h":KEY_H,"r":KEY_R}
const ROUTES := [
    ["essde","sasssaae","dsdsde"],  # 폐쇄 승강장
    ["eseeseewwesesewweseeseewwe","aaaaasddsdde","ssaassassae"],  # 지하 냉각실
    ["sdsdssde","sssdsde","dddsaae"],  # 거울 뒤 응접실
    ["dddsdddddsdde","dsdsdddsde","dddddsddsddddsddde"],  # 온실 채광 회랑
    ["dddsdsdddde","dddsddewdddddde","ddsasdde"],  # 원본 보관실
    ["asdssasae","sdsdsssde","edessde"],  # 윤전기 상부
    ["aasddsde","ddddsdddsde","ddsdsde"],  # 침수 격실
    ["dddsdsde","aasaae","ssaassssaaasssae"],  # 물에 잠긴 골목
    ["dsdsde","sssaaasssaae","ddsasde"],  # 의회 탑 무대 뒤
]


static func route(index:int,slot:int) -> Array[int]:
    var keys:Array[int]=[]
    for ch in ROUTES[index][slot]:
        keys.append(KEYS[ch])
    return keys
