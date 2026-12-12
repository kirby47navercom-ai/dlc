extends Resource
## 인쇄 탑, 앨범과 배달 쪽지의 대본 및 수치를 인스펙터에서 함께 편집한다.
@export_group("복원 앨범")
@export_multiline var finish: String
@export_multiline var caught: String
@export_multiline var miss: String
@export var album_flight := 1.45
@export var album_window := 0.36
@export_group("의회 탑 · 연쇄 역전")
@export_multiline var relay: String
@export_multiline var win: String
@export var card_names: PackedStringArray
@export var icons: Array[Texture2D]
@export var remarks: PackedStringArray
@export var flights: PackedFloat32Array
@export var gaps: PackedFloat32Array
@export var windows: PackedFloat32Array
@export var counts: PackedInt32Array
@export_range(1,5) var miss_limit := 3
@export var early_lock := 0.35
@export var spare := 1
@export var widen := 0.07
@export_range(0.5, 0.99) var express := 0.85
@export var express_stamps := 2
@export var type_xp := 20
@export var base := Vector2i(4,40)
@export var flawless := Vector2i(1,15)
@export var cooldown := 90.0
@export_group("의뢰와 배달")
@export_multiline var combo: String
@export_multiline var chain: String
@export_multiline var first_order: String
@export_multiline var perfect: String
@export_multiline var normal: String


func effect(id: int) -> String:
    match id:
        0: return "실수 %d회를 기록에 남기지 않는다." % spare
        1: return "금빛 판정 시간이 %.2f초 늘어난다." % widen
        2: return "도장이 %.0f%% 일찍 닿는다.\n성공하면 우표 %d장을 더 받는다." % [(1.0-express)*100,express_stamps]
        _: return "성공하면 %d XP를 더 받는다." % type_xp


func extra(cards: PackedInt32Array) -> Vector2i:
    return Vector2i(express_stamps * cards.count(2), type_xp * cards.count(3))


func short_line(speech: String) -> String:
    return speech.get_slice("|",0).get_slice("@",0) + "    " + speech.get_slice("|",1)
