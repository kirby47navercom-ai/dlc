@tool
extends Resource
## 주민의 부탁 하나. 물건을 제자리에 놓는 규칙과 대사를 함께 적는다.
## 규칙은 메모와 순서가 같다. 물건과 자리는 0부터 센다.
##   in|0,2|0,1    두 물건은 두 자리 안에 있다        any|0,1|3   넷째 자리는 두 물건 중 하나다
##   step|0,4|3    뒤 물건이 세 칸 오른쪽에 있다      gap|0,1|2   두 물건이 두 칸 떨어져 있다
##   sum|0,3|1,2   두 쌍의 값이 같다                 diff|0,1|1  앞 물건의 값이 1 크다
##   fall          자국이 큰 물건부터 놓인다           own|1,2,3   물건마다 놓일 수 없는 자리
@export var title: String
## 목표에 붙는 짧은 이름.
@export var notice: String
@export var icon: Texture2D
@export_group("물증 감식")
## 물건 사진 위에 놓을 세부 그림. 행마다 5개, 물건 순서대로 놓는다.
@export_enum("카드","상자","장화","화분","서랍","편지") var specimen_row: int
@export_enum("잔상","열감","도트") var instrument: int
## 여기 적은 메모를 모두 확보한 뒤에만 보조 감식이 열린다.
@export var reference_notes: PackedInt32Array
@export var instrument_title: String
@export_group("")
@export var slots: PackedStringArray
@export var items: PackedStringArray
@export var traits: PackedStringArray
## 자리마다 정해진 값과 물건마다 남은 자국의 크기.
@export var values: PackedInt32Array
@export var marks: PackedInt32Array
## 처음 펼쳤을 때 각 자리에 놓인 물건.
@export var opening: PackedInt32Array
@export_group("메모")
@export var notes: PackedStringArray
## 아직 찾지 못한 메모 대신 적는 장소.
@export var places: PackedStringArray
## 메모를 주는 단서의 번호. 부탁할 때 들은 말은 -1.
@export var spots: PackedInt32Array
@export var rules: PackedStringArray
@export var replies: PackedStringArray
## 메모 가운데 거짓인 것의 수.
@export var lies := 0
@export var hints: PackedStringArray
@export_group("대사")
@export_multiline var request: String
@export var found: PackedStringArray
@export_multiline var solved: String
@export_multiline var thanks: String
@export_multiline var after: String


func _numbers(text: String) -> PackedInt32Array:
    var out := PackedInt32Array()
    for part in text.split(","):
        out.append(int(part))
    return out


## order의 순서는 자리다. 한 규칙이 지금 배열과 맞는지 본다.
func holds(rule: String, order: PackedInt32Array) -> bool:
    if rule.is_empty():
        return true
    var part := rule.split("|")
    var a := _numbers(part[1]) if part.size() > 1 else PackedInt32Array()
    var b := _numbers(part[2]) if part.size() > 2 else PackedInt32Array()
    match part[0]:
        "in":
            for item in a:
                if order.find(item) not in b:
                    return false
            return true
        "any":
            return order[b[0]] in a
        "step":
            return order.find(a[1]) - order.find(a[0]) == b[0]
        "gap":
            return absi(order.find(a[1]) - order.find(a[0])) == b[0]
        "sum":
            return values[order.find(a[0])] + values[order.find(a[1])] == values[order.find(b[0])] + values[order.find(b[1])]
        "diff":
            return values[order.find(a[0])] - values[order.find(a[1])] == b[0]
        "fall":
            for i in range(1, order.size()):
                if marks[order[i]] > marks[order[i - 1]]:
                    return false
            return true
        "own":
            for item in a.size():
                if order.find(item) == a[item]:
                    return false
            return true
    push_error("Unknown errand rule " + rule)
    return false


func broken(order: PackedInt32Array) -> PackedInt32Array:
    var out := PackedInt32Array()
    for i in rules.size():
        if not holds(rules[i], order):
            out.append(i)
    return out


func fits(order: PackedInt32Array) -> bool:
    return broken(order).size() == lies
